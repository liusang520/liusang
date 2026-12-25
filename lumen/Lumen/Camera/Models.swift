import SwiftUI
import AVFoundation

enum CaptureMode: String, CaseIterable, Identifiable {
    case photo = "照片"
    case video = "视频"
    var id: String { rawValue }
}

enum FlashSetting: String, CaseIterable, Identifiable {
    case off = "关"
    case auto = "自动"
    case on = "开"
    var id: String { rawValue }
    var next: FlashSetting {
        switch self {
        case .off: return .auto
        case .auto: return .on
        case .on: return .off
        }
    }
    var symbol: String {
        switch self {
        case .off: return "bolt.slash"
        case .auto: return "bolt.badge.a"
        case .on: return "bolt.fill"
        }
    }
    var label: String {
        switch self {
        case .off: return "闪光关"
        case .auto: return "闪光自动"
        case .on: return "闪光开"
        }
    }
}

enum QualityMode: String, CaseIterable, Identifiable {
    case fast = "极速"
    case balanced = "均衡"
    case quality = "画质"
    var id: String { rawValue }

    var next: QualityMode {
        switch self {
        case .fast: return .balanced
        case .balanced: return .quality
        case .quality: return .fast
        }
    }

    /// 直接交给系统的合成等级
    var prioritization: AVCapturePhotoOutput.QualityPrioritization {
        switch self {
        case .fast: return .speed
        case .balanced: return .balanced
        case .quality: return .quality
        }
    }

    var note: String {
        switch self {
        case .fast: return "极速：单帧直出，按下就拍"
        case .balanced: return "均衡：少量多帧，速度与画质折中"
        case .quality: return "画质：多帧合成，最细但慢一点"
        }
    }
}

enum LensKind {
    case ultraWide
    case wide
}

enum Theme {
    static let ink = Color(red: 0.05, green: 0.06, blue: 0.06)
    static let card = Color(red: 0.09, green: 0.11, blue: 0.10)
    static let mint = Color(red: 0.35, green: 0.86, blue: 0.63)
    static let mintDim = Color(red: 0.35, green: 0.86, blue: 0.63).opacity(0.35)
    static let line = Color.white.opacity(0.22)
    static let text = Color.white.opacity(0.94)
    static let sub = Color.white.opacity(0.5)
    static let warn = Color(red: 0.96, green: 0.78, blue: 0.32)
    static let live = Color(red: 0.98, green: 0.78, blue: 0.20)
}
