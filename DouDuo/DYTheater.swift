import SwiftUI
import UIKit

/// 横屏全屏（下面的「影院模式」）。
///
/// DouDuo 从头到尾锁竖屏（Info.plist 只有 Portrait）。竖屏信息流里遇到横屏素材（16:9 的
/// 比赛、影视片段），右侧那个 ⛶ 其实是「铺满宽度」，按 DYVideoFit 的设计对异向素材不生效，
/// 于是点下去像按了空按钮。官方抖音在这里是把画面转成横屏全屏——这里补的就是这一步：
/// 只有播放页能进，退出立刻锁回竖屏，其他页面永远不会莫名其妙横过来。
final class DYTheaterState: ObservableObject {
    static let shared = DYTheaterState()

    @Published private(set) var on = false
    /// 谁打开的：只有发起者能关，避免别的页面（比如切走的那一页）顺手关掉
    private(set) var owner: String?

    func enter(_ owner: String) {
        guard !on else { return }
        self.owner = owner
        on = true
        DouDuoAppDelegate.landscapeAllowed = true
        Self.rotate(landscape: true)
    }

    func exit(_ owner: String) {
        guard on, self.owner == owner else { return }
        forceExit()
    }

    func forceExit() {
        guard on else { return }
        on = false
        owner = nil
        DouDuoAppDelegate.landscapeAllowed = false
        Self.rotate(landscape: false)
    }

    private static func rotate(landscape: Bool) {
        if #available(iOS 16.0, *) {
            let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
            scene?.requestGeometryUpdate(.iOS(interfaceOrientations: landscape ? .landscapeRight : .portrait))
        } else {
            UIDevice.current.setValue(landscape ? UIInterfaceOrientation.landscapeRight.rawValue
                                                : UIInterfaceOrientation.portrait.rawValue,
                                      forKey: "orientation")
        }
        UIViewController.attemptRotationToDeviceOrientation()
        // 老系统上 attemptRotation 偶尔要等一帧才认新的 mask
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            UIViewController.attemptRotationToDeviceOrientation()
        }
    }
}

/// 横屏时的退出按钮（浮在右上角）
struct DYTheaterExitButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "arrow.down.right.and.arrow.up.left")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .padding(9)
                .background(Color.black.opacity(0.42), in: Circle())
        }
        .accessibilityLabel("退出全屏")
        .accessibilityIdentifier("douyin.theater.exit")
    }
}
