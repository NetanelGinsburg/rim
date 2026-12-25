import Foundation

/// The vibrations this trackpad accepts, by Apple's internal number.
/// 3, 4 and 6 are known from other apps as weak, medium and strong.
public enum Waveform: Int32, CaseIterable, Sendable {
    case one = 1, two, three, four, five, six
    case fifteen = 15, sixteen
}

/// How a slide should feel.
public enum Feel: String, CaseIterable, Identifiable, Sendable {
    case light, rising, heavy
    public var id: Self { self }

    public func tick(level: Double) -> Waveform {
        switch self {
        case .light: .three
        case .heavy: .six
        case .rising: level < 0.34 ? .three : level < 0.67 ? .four : .six
        }
    }
}

public enum HapticStrength: String, CaseIterable, Sendable {
    case off, light, medium, strong

    /// Weaker settings keep the rise from soft to firm as long as they can.
    func adjust(_ waveform: Waveform) -> Waveform? {
        switch self {
        case .off: nil
        case .light: .three
        case .medium: waveform == .six ? .four : .three
        case .strong: waveform
        }
    }
}

public final class Haptics: @unchecked Sendable {
    public static let shared = Haptics()

    /// Faster than this, separate ticks blur into a buzz.
    private static let minimumGap: UInt64 = 22_000_000 // nanoseconds

    public let isAvailable: Bool
    private let actuator: CFTypeRef?
    private let queue = DispatchQueue(label: "rim.haptics", qos: .userInteractive)
    private var lastTick: UInt64 = 0
    private var strength = HapticStrength.strong // only touched on the queue

    private init() {
        actuator = Trackpad.shared.deviceID.flatMap(MultitouchLibrary.openActuator)
        isAvailable = actuator != nil && MultitouchLibrary.actuate != nil
    }

    public func use(_ strength: HapticStrength) { queue.async { self.strength = strength } }

    /// A single tick. Dropped, never queued, when the last one was too recent:
    /// a late tick feels worse than a missing one.
    public func tick(_ waveform: Waveform) {
        queue.async { [self] in
            let now = DispatchTime.now().uptimeNanoseconds
            guard now - lastTick >= Self.minimumGap else { return }
            lastTick = now
            fire(waveform)
        }
    }

    /// Two strong hits close together, felt as one heavy bump.
    public func bump() {
        queue.async { [self] in
            fire(.six)
            usleep(35_000)
            fire(.six)
            lastTick = DispatchTime.now().uptimeNanoseconds
        }
    }

    private func fire(_ waveform: Waveform) {
        guard let actuator, let waveform = strength.adjust(waveform) else { return }
        _ = MultitouchLibrary.actuate?(actuator, waveform.rawValue, 0, 0, 0)
    }
}
