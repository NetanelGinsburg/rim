import CoreGraphics
import Foundation

/// Apple's private MultitouchSupport framework, looked up at run time.
/// Everything unsupported lives in this file, so a macOS update can only break things here.
enum MultitouchLibrary {
    typealias FrameCallback = @convention(c) (UnsafeRawPointer?, UnsafeRawPointer?, Int32, Double, Int32) -> Int32

    nonisolated(unsafe) private static let handle = dlopen(
        "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW)

    private static func symbol<T>(_ name: String, as type: T.Type) -> T? {
        guard let handle, let pointer = dlsym(handle, name) else { return nil }
        return unsafeBitCast(pointer, to: type)
    }

    static func devices() -> [AnyObject] {
        guard let create = symbol("MTDeviceCreateList", as: (@convention(c) () -> Unmanaged<CFArray>?).self)
        else { return [] }
        return (create()?.takeRetainedValue() as [AnyObject]?) ?? []
    }

    static func deviceID(_ device: AnyObject) -> UInt64? {
        guard let get = symbol(
            "MTDeviceGetDeviceID",
            as: (@convention(c) (AnyObject, UnsafeMutablePointer<UInt64>) -> Int32).self) else { return nil }
        var id: UInt64 = 0
        return get(device, &id) == 0 ? id : nil
    }

    /// Surface size in millimetres.
    static func surfaceSize(_ device: AnyObject) -> CGSize? {
        guard let get = symbol(
            "MTDeviceGetSensorSurfaceDimensions",
            as: (@convention(c) (AnyObject, UnsafeMutablePointer<Int32>, UnsafeMutablePointer<Int32>) -> Int32).self)
        else { return nil }
        var width: Int32 = 0, height: Int32 = 0
        guard get(device, &width, &height) == 0, width > 0, height > 0 else { return nil }
        return CGSize(width: Double(width) / 100, height: Double(height) / 100)
    }

    static func start(_ device: AnyObject, callback: FrameCallback) -> Bool {
        guard let register = symbol(
                "MTRegisterContactFrameCallback", as: (@convention(c) (AnyObject, FrameCallback) -> Void).self),
              let start = symbol("MTDeviceStart", as: (@convention(c) (AnyObject, Int32) -> Int32).self)
        else { return false }
        register(device, callback)
        return start(device, 0) == 0
    }

    static func openActuator(deviceID: UInt64) -> CFTypeRef? {
        guard let create = symbol(
                "MTActuatorCreateFromDeviceID", as: (@convention(c) (UInt64) -> Unmanaged<CFTypeRef>?).self),
              let open = symbol("MTActuatorOpen", as: (@convention(c) (CFTypeRef, UInt32) -> Int32).self),
              let actuator = create(deviceID)?.takeRetainedValue(),
              open(actuator, 0) == 0
        else { return nil }
        return actuator
    }

    static let actuate = symbol(
        "MTActuatorActuate", as: (@convention(c) (CFTypeRef, Int32, UInt32, Float, Float) -> Int32).self)
}
