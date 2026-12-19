import Photos
import SwiftUI

/// 從相簿非同步載入一張圖。
struct AssetImage: View {
    let asset: PHAsset
    let manager: PHCachingImageManager
    let targetSize: CGSize
    var contentMode: ContentMode = .fit

    @State private var image: UIImage?
    @State private var requestID: PHImageRequestID?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                ProgressView()
            }
        }
        .onAppear(perform: load)
        .onDisappear {
            if let requestID { manager.cancelImageRequest(requestID) }
        }
    }

    private func load() {
        guard image == nil else { return }
        let mode: PHImageContentMode = contentMode == .fill ? .aspectFill : .aspectFit
        requestID = manager.requestImage(for: asset, targetSize: targetSize, contentMode: mode,
                                         options: PhotoLibrary.imageOptions) { result, _ in
            if let result { image = result }
        }
    }
}
