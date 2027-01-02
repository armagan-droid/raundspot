import CoreMotion

/// The phone's deviation from upright while the camera runs (specs/12 S1).
@MainActor protocol TiltSource: AnyObject {
    /// Calls back on the main actor with degrees, 0 = upright.
    func start(_ onTilt: @escaping @MainActor (Double) -> Void)
    func stop()
}

enum Tilt {
    /// The angle between gravity and the phone's nearest edge direction: 0 standing on any edge (portrait or landscape),
    /// growing both when it leans sideways and when it leans back; 90 lying flat. Nil without a usable reading.
    static func deviation(x: Double, y: Double, z: Double) -> Double? {
        let g = (x * x + y * y + z * z).squareRoot()
        guard g > 0.3 else { return nil }
        return acos(min(1, max(Swift.abs(x), Swift.abs(y)) / g)) * 180 / .pi
    }
}

/// Gravity from `CMMotionManager`; no permission needed, nothing is stored.
@MainActor final class DeviceTilt: TiltSource {
    private let motion = CMMotionManager()

    func start(_ onTilt: @escaping @MainActor (Double) -> Void) {
        guard motion.isDeviceMotionAvailable else { return }
        motion.deviceMotionUpdateInterval = 0.1
        motion.startDeviceMotionUpdates(to: .main) { m, _ in
            guard let g = m?.gravity, let deg = Tilt.deviation(x: g.x, y: g.y, z: g.z) else { return }
            MainActor.assumeIsolated { onTilt(deg) }
        }
    }

    func stop() { motion.stopDeviceMotionUpdates() }
}
