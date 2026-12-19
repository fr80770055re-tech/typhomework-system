import Photos
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var library: PhotoLibrary
    @Environment(\.displayScale) private var displayScale
    @Environment(\.openURL) private var openURL

    @State private var offset: CGSize = .zero
    @State private var showingReview = false
    @State private var confirmReset = false

    var body: some View {
        NavigationStack {
            Group {
                if library.isAuthorized {
                    swiper
                } else {
                    permissionView
                }
            }
            .navigationTitle("照片篩選")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .sheet(isPresented: $showingReview) {
                ReviewDeleteView()
            }
            .confirmationDialog("重設進度？已保留的照片會重新出現。",
                                isPresented: $confirmReset, titleVisibility: .visible) {
                Button("重設", role: .destructive) { library.resetProgress() }
            }
        }
    }

    // MARK: - 權限

    private var permissionView: some View {
        VStack(spacing: 16) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 56))
                .foregroundStyle(.secondary)
            Text("需要存取相簿才能篩選照片")
                .font(.headline)
            if library.authorization == .notDetermined {
                Button("允許存取相簿") { Task { await library.requestAccess() } }
                    .buttonStyle(.borderedProminent)
            } else {
                Text("你之前拒絕了相簿權限，請到「設定」開啟。")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("打開設定") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
    }

    // MARK: - 滑動區

    private var swiper: some View {
        VStack(spacing: 16) {
            stats
            GeometryReader { geo in
                cardStack(size: geo.size)
                    .onAppear {
                        library.targetSize = CGSize(width: geo.size.width * displayScale,
                                                    height: geo.size.height * displayScale)
                    }
            }
            controls
        }
        .padding()
        .sensoryFeedback(.impact(weight: .light), trigger: library.index)
    }

    private var stats: some View {
        HStack {
            Label("\(library.remaining)", systemImage: "photo.stack")
            Spacer()
            Label("\(library.keptCount)", systemImage: "heart.fill").foregroundStyle(.green)
            Spacer()
            Label("\(library.toDelete.count)", systemImage: "trash.fill").foregroundStyle(.red)
        }
        .font(.subheadline.monospacedDigit())
    }

    @ViewBuilder
    private func cardStack(size: CGSize) -> some View {
        if library.current == nil {
            doneView.frame(width: size.width, height: size.height)
        } else {
            let progress = min(abs(offset.width) / (size.width * 0.3), 1)
            ZStack {
                if let next = library.next {
                    SwipeCard(asset: next, offset: .zero, size: size)
                        .scaleEffect(0.94 + 0.06 * progress)
                        .id(next.localIdentifier)
                }
                if let current = library.current {
                    SwipeCard(asset: current, offset: offset, size: size)
                        .id(current.localIdentifier)
                        .gesture(drag(width: size.width))
                }
            }
        }
    }

    private var doneView: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 56))
                .foregroundStyle(.green)
            Text("全部看完了！").font(.title2.bold())
            if !library.toDelete.isEmpty {
                Button("檢查並刪除 \(library.toDelete.count) 張") { showingReview = true }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
            }
        }
    }

    private var controls: some View {
        HStack(spacing: 28) {
            circleButton("heart.fill", color: .green, label: "保留") { fling(.keep) }
            circleButton("arrow.uturn.backward", color: .gray, label: "復原", small: true) {
                withAnimation(.spring) { library.undo() }
            }
            .disabled(!library.canUndo)
            circleButton("trash.fill", color: .red, label: "刪除") { fling(.delete) }
        }
        .disabled(library.current == nil && !library.canUndo)
    }

    private func circleButton(_ icon: String, color: Color, label: String, small: Bool = false,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(small ? .title3 : .title)
                .frame(width: small ? 52 : 68, height: small ? 52 : 68)
                .background(color.opacity(0.15), in: Circle())
                .foregroundStyle(color)
        }
        .accessibilityLabel(label)
    }

    // MARK: - 手勢：左滑保留，右滑刪除

    private func drag(width: CGFloat) -> some Gesture {
        DragGesture(coordinateSpace: .global)
            .onChanged { offset = $0.translation }
            .onEnded { value in
                let threshold = width * 0.3
                let x = value.translation.width
                let flick = value.predictedEndTranslation.width
                if x < -threshold || flick < -width {
                    fling(.keep)
                } else if x > threshold || flick > width {
                    fling(.delete)
                } else {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { offset = .zero }
                }
            }
    }

    private func fling(_ decision: PhotoLibrary.Decision) {
        guard library.current != nil else { return }
        let direction: CGFloat = decision == .keep ? -1 : 1
        withAnimation(.easeOut(duration: 0.2)) {
            offset = CGSize(width: direction * 600, height: offset.height)
        } completion: {
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) {
                library.decide(decision)
                offset = .zero
            }
        }
    }

    // MARK: - 工具列

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Menu {
                Picker("順序", selection: $library.oldestFirst) {
                    Text("從最新開始").tag(false)
                    Text("從最舊開始").tag(true)
                }
                Button("重設進度", systemImage: "arrow.counterclockwise") { confirmReset = true }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .disabled(!library.isAuthorized)
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                showingReview = true
            } label: {
                Label("待刪除 \(library.toDelete.count)", systemImage: "trash")
                    .labelStyle(.titleAndIcon)
            }
            .disabled(library.toDelete.isEmpty)
        }
    }
}

/// 一張可滑動的照片卡片，拖曳時顯示「保留」或「刪除」標記。
struct SwipeCard: View {
    @EnvironmentObject private var library: PhotoLibrary
    let asset: PHAsset
    let offset: CGSize
    let size: CGSize

    var body: some View {
        let keepAmount = min(max(-offset.width / 120, 0), 1)
        let deleteAmount = min(max(offset.width / 120, 0), 1)

        AssetImage(asset: asset, manager: library.imageManager, targetSize: library.targetSize)
            .frame(width: size.width, height: size.height)
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(alignment: .topTrailing) {
                stamp("保留", color: .green).opacity(keepAmount).rotationEffect(.degrees(12))
            }
            .overlay(alignment: .topLeading) {
                stamp("刪除", color: .red).opacity(deleteAmount).rotationEffect(.degrees(-12))
            }
            .overlay(alignment: .bottomLeading) {
                if let date = asset.creationDate {
                    Text(date, format: .dateTime.year().month().day().hour().minute())
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(.ultraThinMaterial, in: Capsule())
                        .padding(12)
                }
            }
            .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
            .offset(x: offset.width, y: offset.height * 0.2)
            .rotationEffect(.degrees(Double(offset.width / 25)))
    }

    private func stamp(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.largeTitle.weight(.heavy))
            .foregroundStyle(color)
            .padding(.horizontal, 14).padding(.vertical, 6)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(color, lineWidth: 4))
            .padding(24)
    }
}
