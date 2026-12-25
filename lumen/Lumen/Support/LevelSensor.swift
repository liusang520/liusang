import Foundation
import CoreMotion

final class LevelSensor: ObservableObject {
    @Published var roll: Double = 0

    private let motion = CMMotionManager()
    private var started = false

    init() {
        start()
    }

    func start() {
        guard motion.isDeviceMotionAvailable, !started else { return }
        started = true
        motion.deviceMotionUpdateInterval = 1.0 / 30.0
        motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let self = self, let d = data else { return }
            self.roll = atan2(-d.gravity.x, -d.gravity.y)
        }
    }

    deinit {
        motion.stopDeviceMotionUpdates()
    }
}
