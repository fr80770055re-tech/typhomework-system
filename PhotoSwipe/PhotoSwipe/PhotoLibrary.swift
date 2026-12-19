import Photos
import SwiftUI

/// 管理相簿讀取、滑動決定、待刪除清單與批次刪除。
@MainActor
final class PhotoLibrary: ObservableObject {
    enum Decision { case keep, delete }

    @Published private(set) var authorization = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    @Published private(set) var queue: [PHAsset] = []
    @Published private(set) var index = 0
    @Published private(set) var toDelete: [PHAsset] = []
    @Published private(set) var keptCount = 0
    @Published var oldestFirst: Bool {
        didSet {
            UserDefaults.standard.set(oldestFirst, forKey: Keys.oldestFirst)
            load()
        }
    }

    let imageManager = PHCachingImageManager()
    /// 卡片圖片的請求尺寸（像素），由畫面設定一次，預先快取時共用。
    var targetSize = CGSize(width: 1200, height: 1600)

    private var history: [(asset: PHAsset, decision: Decision)] = []
    private var reviewed: Set<String>

    private enum Keys {
        static let reviewed = "reviewedIDs"
        static let oldestFirst = "oldestFirst"
    }

    init() {
        reviewed = Set(UserDefaults.standard.stringArray(forKey: Keys.reviewed) ?? [])
        oldestFirst = UserDefaults.standard.bool(forKey: Keys.oldestFirst)
        imageManager.allowsCachingHighQualityImages = true
        if isAuthorized { load() }
    }

    // MARK: - 狀態

    var isAuthorized: Bool { authorization == .authorized || authorization == .limited }
    var current: PHAsset? { index < queue.count ? queue[index] : nil }
    var next: PHAsset? { index + 1 < queue.count ? queue[index + 1] : nil }
    var remaining: Int { max(queue.count - index, 0) }
    var canUndo: Bool { !history.isEmpty }

    // MARK: - 權限與讀取

    func requestAccess() async {
        authorization = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        if isAuthorized { load() }
    }

    /// 讀取尚未看過的照片（已保留的會略過；標記刪除但還沒真的刪的，下次仍會出現）。
    func load() {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: oldestFirst)]
        options.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)

        let result = PHAsset.fetchAssets(with: options)
        let skip = reviewed.union(toDelete.map(\.localIdentifier))
        var assets: [PHAsset] = []
        assets.reserveCapacity(result.count)
        result.enumerateObjects { asset, _, _ in
            if !skip.contains(asset.localIdentifier) { assets.append(asset) }
        }

        imageManager.stopCachingImagesForAllAssets()
        queue = assets
        index = 0
        history.removeAll()
        prefetch()
    }

    func resetProgress() {
        reviewed.removeAll()
        UserDefaults.standard.removeObject(forKey: Keys.reviewed)
        keptCount = 0
        load()
    }

    // MARK: - 決定

    func decide(_ decision: Decision) {
        guard let asset = current else { return }
        history.append((asset, decision))
        switch decision {
        case .keep:
            keptCount += 1
            markReviewed(asset.localIdentifier, true)
        case .delete:
            toDelete.append(asset)
        }
        index += 1
        prefetch()
    }

    func undo() {
        guard let last = history.popLast() else { return }
        switch last.decision {
        case .keep:
            keptCount -= 1
            markReviewed(last.asset.localIdentifier, false)
        case .delete:
            toDelete.removeAll { $0.localIdentifier == last.asset.localIdentifier }
        }
        index -= 1
    }

    /// 在待刪除清單裡改回保留。
    func restore(_ asset: PHAsset) {
        toDelete.removeAll { $0.localIdentifier == asset.localIdentifier }
        keptCount += 1
        markReviewed(asset.localIdentifier, true)
    }

    /// 一次刪除所有標記的照片。iOS 會跳出一次系統確認；刪除的照片會進「最近刪除」。
    /// - Returns: 實際刪除的張數；使用者在系統對話框按取消時回傳 0。
    func commitDeletes() async throws -> Int {
        let ids = toDelete.map(\.localIdentifier)
        guard !ids.isEmpty else { return 0 }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                let assets = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
                PHAssetChangeRequest.deleteAssets(assets)
            }
        } catch {
            if Self.isUserCancel(error) { return 0 }
            throw error
        }
        toDelete.removeAll()
        history.removeAll()   // 已刪除的照片不能再復原到卡片上
        return ids.count
    }

    // MARK: - 私有

    private func markReviewed(_ id: String, _ value: Bool) {
        if value { reviewed.insert(id) } else { reviewed.remove(id) }
        UserDefaults.standard.set(Array(reviewed), forKey: Keys.reviewed)
    }

    private func prefetch() {
        let upcoming = Array(queue.dropFirst(index).prefix(5))
        guard !upcoming.isEmpty else { return }
        imageManager.startCachingImages(for: upcoming, targetSize: targetSize,
                                        contentMode: .aspectFit, options: Self.imageOptions)
        if index > 0 {
            let passed = Array(queue[max(0, index - 3)..<index])
            imageManager.stopCachingImages(for: passed, targetSize: targetSize,
                                           contentMode: .aspectFit, options: Self.imageOptions)
        }
    }

    static let imageOptions: PHImageRequestOptions = {
        let o = PHImageRequestOptions()
        o.deliveryMode = .opportunistic
        o.resizeMode = .fast
        o.isNetworkAccessAllowed = true   // 存在 iCloud 的原圖也能載入
        return o
    }()

    private static func isUserCancel(_ error: Error) -> Bool {
        let ns = error as NSError
        if ns.domain == NSCocoaErrorDomain && ns.code == NSUserCancelledError { return true }
        if let ph = error as? PHPhotosError, ph.code == .userCancelled { return true }
        return false
    }
}
