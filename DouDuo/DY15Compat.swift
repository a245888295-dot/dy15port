// iOS 15 兼容层：把 DouDuo 用到的 iOS 16/17/18 与 Surface Duo（iOS 27）专属 API
// 换成等价或空实现，避免逐个调用点改写。只影响能力缺失的部分，不改业务逻辑。
import SwiftUI
import UIKit

// MARK: - Surface Duo 双屏「保留区域」
// DouDuo 为微软 Duo 的铰链做了避让布局。iPhone 单屏没有这个区域，返回空数组即可，
// 所有绕开铰链的分支自然走 else。

enum DYReservedRegionKind {
    case division
    case occlusion
    case fixed
}

enum DYReservedRegionLayoutDirection {
    case fixed
    case matchingLayoutDirection
}

struct DYReservedRegion {
    var frame: CGRect = .zero
    var isActive: Bool = false
}

extension GeometryProxy {
    func reservedRegions(kind: DYReservedRegionKind,
                         layoutDirectionBehavior: DYReservedRegionLayoutDirection = .fixed) -> [DYReservedRegion] {
        []
    }
}

// MARK: - onGeometryChange

/// iOS 15 没有 onGeometryChange，用 GeometryReader + PreferenceKey 还原同样语义。
private struct DYGeometryValueKey<T: Equatable>: PreferenceKey {
    static var defaultValue: T? { nil }
    static func reduce(value: inout T?, nextValue: () -> T?) {
        if let next = nextValue() { value = next }
    }
}

extension View {
    func onGeometryChange<T: Equatable>(for type: T.Type,
                                        of transform: @escaping (GeometryProxy) -> T,
                                        action: @escaping (T) -> Void) -> some View {
        background(
            GeometryReader { proxy in
                Color.clear.preference(key: DYGeometryValueKey<T>.self, value: transform(proxy))
            }
        )
        .onPreferenceChange(DYGeometryValueKey<T>.self) { value in
            if let value { action(value) }
        }
    }
}

// MARK: - 滚动阶段

enum DYScrollPhase {
    case idle
    case tracking
    case interacting
    case decelerating
    case animating
}

extension View {
    /// iOS 18 的 onScrollPhaseChange：iOS 15 上退化成空实现，
    /// 依赖它的「滚动中暂停预加载」等优化失效，但不影响播放本身。
    func onScrollPhaseChangeCompat(_ action: @escaping (DYScrollPhase, DYScrollPhase) -> Void) -> some View {
        self
    }
}

// MARK: - 工具栏（iOS 26）

extension View {
    /// iOS 26 的 toolbarVerticalBehavior：老系统上无所作为。
    func toolbarVerticalBehaviorCompat<T>(_ value: T) -> some View { self }
}

// MARK: - iOS 26 工具栏环境值
extension EnvironmentValues {
    /// 竖排工具栏在屏幕哪一侧。iPhone 竖屏只有 .trailing，直接给常量。
    var toolbarVerticalEdge: HorizontalEdge {
        get { .trailing }
        set {}
    }
}

// MARK: - 不等圆角矩形（iOS 16 的 UnevenRoundedRectangle）

struct DYUnevenRoundedRectangle: Shape {
    var topLeadingRadius: CGFloat = 0
    var bottomLeadingRadius: CGFloat = 0
    var bottomTrailingRadius: CGFloat = 0
    var topTrailingRadius: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let tl = min(topLeadingRadius, min(rect.width, rect.height) / 2)
        let bl = min(bottomLeadingRadius, min(rect.width, rect.height) / 2)
        let br = min(bottomTrailingRadius, min(rect.width, rect.height) / 2)
        let tr = min(topTrailingRadius, min(rect.width, rect.height) / 2)
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + tl, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - tr, y: rect.minY))
        if tr > 0 { p.addArc(center: CGPoint(x: rect.maxX - tr, y: rect.minY + tr), radius: tr, startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false) }
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - br))
        if br > 0 { p.addArc(center: CGPoint(x: rect.maxX - br, y: rect.maxY - br), radius: br, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false) }
        p.addLine(to: CGPoint(x: rect.minX + bl, y: rect.maxY))
        if bl > 0 { p.addArc(center: CGPoint(x: rect.minX + bl, y: rect.maxY - bl), radius: bl, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false) }
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + tl))
        if tl > 0 { p.addArc(center: CGPoint(x: rect.minX + tl, y: rect.minY + tl), radius: tl, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false) }
        p.closeSubpath()
        return p
    }
}

// MARK: - 带旧值的 onChange（iOS 15 的 onChange 只给新值）

extension View {
    /// 等价于 iOS 17 的 `.onChange(of:) { old, new in }`。
    /// 用 @State 自己记住上一次的值，语义一致（组件首次出现时 old == new）。
    func onChangeOfPrevious<T: Equatable>(_ value: T,
                                          perform action: @escaping (T, T) -> Void) -> some View {
        modifier(DYPreviousChange<T>(value: value, action: action))
    }
}

struct DYPreviousChange<T: Equatable>: ViewModifier {
    let value: T
    let action: (T, T) -> Void
    @State private var previous: T?
    @State private var seeded = false

    func body(content: Content) -> some View {
        content
            .onAppear {
                if !seeded { previous = value; seeded = true }
            }
            .onChange(of: value) { newValue in
                let old = previous ?? newValue
                previous = newValue
                action(old, newValue)
            }
    }
}

// MARK: - 空状态（iOS 17 的 ContentUnavailableView）

struct DYContentUnavailableView: View {
    let title: String
    let systemImage: String
    let detail: String?

    init(_ title: String, systemImage: String, description: String? = nil) {
        self.title = title
        self.systemImage = systemImage
        self.detail = description
    }

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 42, weight: .light))
                .foregroundColor(.secondary)
            Text(title)
                .font(.headline)
            if let detail {
                Text(detail)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - 流式标签布局（iOS 16 的 Layout 协议在 iOS 15 没有）

/// 原实现基于 `Layout` 协议（iOS 16）。这里退化为自适应网格：
/// 标签会按列等宽排布，视觉上比真正流式略规整，但不影响点击与命中。
struct FlowLayout<Content: View>: View {
    var spacing: CGFloat = 8
    var minItemWidth: CGFloat = 64
    let content: Content

    init(spacing: CGFloat = 8, minItemWidth: CGFloat = 64, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.minItemWidth = minItemWidth
        self.content = content()
    }

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: minItemWidth), spacing: spacing, alignment: .leading)],
                  alignment: .leading,
                  spacing: spacing) {
            content
        }
    }
}

// MARK: - 相册选图（iOS 16 的 PhotosPicker）

struct DYPhotoPicker<Label: View>: View {
    let onPick: (UIImage) -> Void
    let label: Label
    @State private var showing = false

    init(onPick: @escaping (UIImage) -> Void, @ViewBuilder label: () -> Label) {
        self.onPick = onPick
        self.label = label()
    }

    var body: some View {
        Button { showing = true } label: { label }
            .sheet(isPresented: $showing) {
                DYImagePickerSheet(onPick: onPick, isPresented: $showing)
            }
    }
}

private struct DYImagePickerSheet: UIViewControllerRepresentable {
    let onPick: (UIImage) -> Void
    @Binding var isPresented: Bool

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: DYImagePickerSheet
        init(_ parent: DYImagePickerSheet) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onPick(image) }
            parent.isPresented = false
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.isPresented = false
        }
    }
}

// MARK: - 带系统图标的文字按钮（iOS 17 的 Button(_:systemImage:action:)）

struct DYSystemImageButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
        }
    }
}

// MARK: - 左标题右数值（iOS 16 的 LabeledContent）

struct DYLabeledValue: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
            Spacer(minLength: 12)
            Text(value)
                .foregroundColor(.secondary)
        }
    }
}

// MARK: - 系统分享面板（iOS 16 的 ShareLink）

struct DYShareButton<Label: View>: View {
    let items: [Any]
    let label: Label
    @State private var showing = false

    init(items: [Any], @ViewBuilder label: () -> Label) {
        self.items = items
        self.label = label()
    }

    var body: some View {
        Button { showing = true } label: { label }
            .sheet(isPresented: $showing) {
                DYActivitySheet(items: items)
            }
    }
}

private struct DYActivitySheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - 颜色工具（iOS 16 的 Color.gradient / iOS 18 的 Color.mix）

extension Color {
    /// 等价 iOS 16 的 `color.gradient`：竖向同色渐变，用来做胶囊/图标的立体感
    var dyGradient: LinearGradient {
        LinearGradient(colors: [self, self], startPoint: .top, endPoint: .bottom)
    }

    /// 等价 iOS 18 的 `mix(with:by:)`
    func dyMix(with other: Color, by t: CGFloat) -> Color {
        let c1 = UIColor(self), c2 = UIColor(other)
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        c1.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        c2.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        return Color(red: Double(r1 + (r2 - r1) * t),
                     green: Double(g1 + (g2 - g1) * t),
                     blue: Double(b1 + (b2 - b1) * t),
                     opacity: Double(a1 + (a2 - a1) * t))
    }
}
