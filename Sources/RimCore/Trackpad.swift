import CoreGraphics
import Foundation

/// One finger on the trackpad. Position is 0–1, with the origin at the bottom left.
public struct Touch: Equatable, Sendable {
    public var id: Int32
    public var x: Double
    public var y: Double

    public init(id: Int32, x: Double, y: Double) {
        self.id = id
        self.x = x
        self.y = y
    }
}

/// Streams finger positions. The handler runs on the trackpad's own thread, not the main
/// thread, so vibrations can answer a movement without waiting for the screen.
public final class Trackpad: @unchecked Sendable {
    public typealias Handler = @Sendable ([Touch]) -> Void

    public static let shared = Trackpad()

    public let surface: CGSize // millimetres
    public let isAvailable: Bool
    let deviceID: UInt64?

    private let device: AnyObject?
    private let lock = NSLock()
    private var handler: Handler?

    private init() {
        device = MultitouchLibrary.devices().first
        deviceID = device.flatMap(MultitouchLibrary.deviceID)
        surface = device.flatMap(MultitouchLibrary.surfaceSize) ?? CGSize(width: 122, height: 74)
        isAvailable = device != nil
    }

    @discardableResult
    public func start(_ handler: @escaping Handler) -> Bool {
        lock.withLock { self.handler = handler }
        guard let device else { return false }
        return MultitouchLibrary.start(device) { _, contacts, count, _, _ in
            Trackpad.shared.receive(contacts, count: Int(count))
            return 0
        }
    }

    private func receive(_ contacts: UnsafeRawPointer?, count: Int) {
        var touches: [Touch] = []
        if let contacts {
            for index in 0..<count {
                let contact = contacts + index * ContactLayout.stride
                let state = contact.load(fromByteOffset: ContactLayout.state, as: Int32.self)
                // 3 = just landed, 4 = resting. The rest are hovering or lifting.
                guard state == 3 || state == 4 else { continue }
                touches.append(Touch(
                    id: contact.load(fromByteOffset: ContactLayout.id, as: Int32.self),
                    x: Double(contact.load(fromByteOffset: ContactLayout.x, as: Float.self)),
                    y: Double(contact.load(fromByteOffset: ContactLayout.y, as: Float.self))))
            }
        }
        lock.withLock { handler }?(touches)
    }
}

/// Byte offsets inside the framework's contact record (checked on an M5 MacBook, macOS 27.0).
private enum ContactLayout {
    static let stride = 96
    static let id = 16
    static let state = 20
    static let x = 32
    static let y = 36
}
