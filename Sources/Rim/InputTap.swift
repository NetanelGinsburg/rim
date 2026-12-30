import AppKit
import RimCore

/// Watches the key that wakes Rim and keeps the pointer still while a finger is on an edge.
/// It never listens to typing: only modifier keys and mouse events reach it.
@MainActor
final class InputTap {
    /// Tap to click sends its click a moment after the finger has left.
    private static let clickGrace = 0.25

    var holdKey: HoldKey
    private let onHold: (Bool) -> Void
    private let ownsFinger: () -> Bool
    private let onClick: () -> Void
    private var tap: CFMachPort?
    private var heldPointer: CGPoint?
    private var lastOwned = -Double.infinity
    private var swallowedButtonDown = false

    init(holdKey: HoldKey, ownsFinger: @escaping () -> Bool, onClick: @escaping () -> Void, onHold: @escaping (Bool) -> Void) {
        self.holdKey = holdKey
        self.ownsFinger = ownsFinger
        self.onClick = onClick
        self.onHold = onHold
    }

    /// Fails until the user has allowed Rim in System Settings.
    func start() -> Bool {
        guard tap == nil else { return true }
        let types: [CGEventType] = [
            .flagsChanged, .mouseMoved, .leftMouseDown, .leftMouseUp, .leftMouseDragged,
            .rightMouseDown, .rightMouseUp,
        ]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
            callback: { _, type, event, context in
                let owner = Unmanaged<InputTap>.fromOpaque(context!).takeUnretainedValue()
                // The tap runs on the main run loop.
                let keep = MainActor.assumeIsolated { owner.handle(type, event) }
                return keep ? Unmanaged.passUnretained(event) : nil
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let tap else { return false }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
        return true
    }

    func ownershipChanged() {
        let owns = ownsFinger()
        if owns, heldPointer == nil {
            heldPointer = CGEvent(source: nil)?.location
            CGAssociateMouseAndMouseCursorPosition(0)
        } else if !owns {
            releasePointer()
        }
    }

    func releasePointer() {
        guard heldPointer != nil else { return }
        heldPointer = nil
        lastOwned = ProcessInfo.processInfo.systemUptime
        CGAssociateMouseAndMouseCursorPosition(1)
    }

    /// Returns false to swallow the event.
    private func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            onHold(false)
            return true
        case .flagsChanged:
            onHold(holdKey.isHeld(in: event.flags.rawValue))
            return true
        case .mouseMoved, .leftMouseDragged:
            guard let heldPointer else { return true }
            if hypot(event.location.x - heldPointer.x, event.location.y - heldPointer.y) > 0.5 {
                CGWarpMouseCursorPosition(heldPointer)
            }
            return false
        case .leftMouseDown, .rightMouseDown:
            let recent = ProcessInfo.processInfo.systemUptime - lastOwned < Self.clickGrace
            swallowedButtonDown = heldPointer != nil || ownsFinger() || recent
            if !swallowedButtonDown { onClick() }
            return !swallowedButtonDown
        case .leftMouseUp, .rightMouseUp:
            defer { swallowedButtonDown = false }
            return !swallowedButtonDown
        default:
            return true
        }
    }
}
