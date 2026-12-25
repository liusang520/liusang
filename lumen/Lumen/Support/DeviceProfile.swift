import UIKit
import AVFoundation

/// 机型适配参数：iPhone 按 1.0，iPad 把控件整体放大、内容不铺满整块屏。
enum DeviceProfile {

    /// 用屏幕短边判断更稳：iPad Pro 12.9 / 10.5 / iPhone 都区分得开
    static var shortSide: CGFloat {
        let b = UIScreen.main.bounds
        return min(b.width, b.height)
    }

    static var isPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }

    /// iPad 上控件统一放大，手指够得着，也不至于在 12.9 寸上像邮票
    static var scale: CGFloat {
        guard isPad else { return 1 }
        return min(1.45, max(1.18, shortSide / 640))
    }

    /// 顶栏/底栏的最大宽度，iPad 上居中排成一条，不横拉满屏
    static var contentWidth: CGFloat {
        isPad ? 720 : .greatestFiniteMagnitude
    }

    /// 机身横过来了没有（iPad 支持四向，iPhone 只走竖屏）
    static var isLandscape: Bool {
        let b = UIScreen.main.bounds
        return b.width > b.height
    }

    /// 预览层与拍照连接要跟着界面方向走，否则横拍出来是躺着的
    static var videoOrientation: AVCaptureVideoOrientation {
        guard let scene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.activationState == .foregroundActive })
        else { return .portrait }

        switch scene.interfaceOrientation {
        case .landscapeLeft: return .landscapeRight
        case .landscapeRight: return .landscapeLeft
        case .portraitUpsideDown: return .portraitUpsideDown
        default: return .portrait
        }
    }
}
