import Photos
import SwiftUI

/// 刪除前的最後檢查：點一下照片可改回保留，最後一次批次刪除。
struct ReviewDeleteView: View {
    @EnvironmentObject private var library: PhotoLibrary
    @Environment(\.dismiss) private var dismiss
    @Environment(\.displayScale) private var displayScale

    @State private var deleting = false
    @State private var errorMessage: String?

    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 2)]

    var body: some View {
        NavigationStack {
            ScrollView {
                Text("點一下照片可以改回「保留」")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.top, 8)
                LazyVGrid(columns: columns, spacing: 2) {
                    ForEach(library.toDelete, id: \.localIdentifier) { asset in
                        Button {
                            withAnimation { library.restore(asset) }
                        } label: {
                            Color.clear
                                .aspectRatio(1, contentMode: .fit)
                                .overlay {
                                    AssetImage(asset: asset, manager: library.imageManager,
                                               targetSize: CGSize(width: 100 * displayScale,
                                                                  height: 100 * displayScale),
                                               contentMode: .fill)
                                }
                                .clipped()
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .overlay {
                if library.toDelete.isEmpty {
                    ContentUnavailableView("沒有待刪除的照片", systemImage: "checkmark.circle")
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !library.toDelete.isEmpty {
                    Button(role: .destructive) {
                        Task { await deleteAll() }
                    } label: {
                        Group {
                            if deleting { ProgressView() } else {
                                Text("刪除 \(library.toDelete.count) 張照片")
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .disabled(deleting)
                    .padding()
                    .background(.bar)
                }
            }
            .navigationTitle("待刪除")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .alert("刪除失敗", isPresented: Binding(get: { errorMessage != nil },
                                                set: { if !$0 { errorMessage = nil } })) {
                Button("好") {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func deleteAll() async {
        deleting = true
        defer { deleting = false }
        do {
            if try await library.commitDeletes() > 0 { dismiss() }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
