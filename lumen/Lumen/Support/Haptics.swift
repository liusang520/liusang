import UIKit

enum Haptics {
    static func tap() {
        let g = UIImpactFeedbackGenerator(style: .medium)
        g.prepare()
        g.impactOccurred()
    }

    static func light() {
        let g = UIImpactFeedbackGenerator(style: .light)
        g.impactOccurred()
    }

    static func ok() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}
