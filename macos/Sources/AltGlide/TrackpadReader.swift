import Foundation

/// Mirrors the binary layout of MultitouchSupport.framework's contact struct on macOS.
struct MTPoint {
    var x: Float
    var y: Float
}

struct MTVector {
    var position: MTPoint
    var velocity: MTPoint
}

struct MTTouch {
    var frame: Int32
    var timestamp: Double
    var identifier: Int32
    var state: Int32
    var fingerID: Int32
    var handID: Int32
    var normalized: MTVector
    var size: Float
    var unknown1: Int32
    var angle: Float
    var majorAxis: Float
    var minorAxis: Float
    var absolute: MTVector
    var unknown2: Int32
    var unknown3: Int32
    var density: Float
}

/// Callback state: 1 = active touch sample, 0 = lifted, -1 = cancelled/multi-touch.
typealias TouchSampleHandler = (_ state: Int, _ x: Double, _ y: Double) -> Void

private typealias MTDeviceRef = UnsafeMutableRawPointer
private typealias MTFrameCallback = @convention(c) (MTDeviceRef?, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Int32

private typealias MTDeviceCreateListFn = @convention(c) () -> Unmanaged<CFArray>?
private typealias MTRegisterContactFrameCallbackFn = @convention(c) (MTDeviceRef, MTFrameCallback) -> Void
private typealias MTUnregisterContactFrameCallbackFn = @convention(c) (MTDeviceRef, MTFrameCallback) -> Void
private typealias MTDeviceStartFn = @convention(c) (MTDeviceRef, Int32) -> Void
private typealias MTDeviceStopFn = @convention(c) (MTDeviceRef) -> Void

private final class CallbackBridge: @unchecked Sendable {
    static let shared = CallbackBridge()
    var handler: ((Int, Double, Double) -> Void)?
}

private func multitouchCallback(
    _ device: MTDeviceRef?,
    _ touchesPtr: UnsafeMutableRawPointer?,
    _ count: Int32,
    _ timestamp: Double,
    _ frame: Int32
) -> Int32 {
    guard let handler = CallbackBridge.shared.handler else { return 0 }
    guard count >= 0 else { return 0 }

    // MultitouchSupport state values:
    // 1=notTracking, 2=startInRange, 3=hoverInRange, 4=makeTouch,
    // 5=touching, 6=breakTouch, 7=lingerInRange, 8=outOfRange
    var active: [MTTouch] = []
    if let touchesPtr, count > 0 {
        let touches = touchesPtr.assumingMemoryBound(to: MTTouch.self)
        for i in 0..<Int(count) {
            let t = touches[i]
            if t.state == 4 || t.state == 5 {
                let x = Double(t.normalized.position.x)
                let y = Double(t.normalized.position.y)
                if TrackpadReader.isValidNormalized(x: x, y: y) {
                    active.append(t)
                }
            }
        }
    }

    if active.count > 1 {
        handler(-1, 0, 0)
        return 0
    }

    if let touch = active.first {
        let x = Double(touch.normalized.position.x)
        // MultitouchSupport has y=0 at bottom and y=1 at top; flip to match AltGlide's top=0 convention.
        let y = 1.0 - Double(touch.normalized.position.y)
        handler(1, x, y)
    } else {
        handler(0, 0, 0)
    }
    return 0
}

final class TrackpadReader {
    private var handle: UnsafeMutableRawPointer?
    private var devices: [MTDeviceRef] = []
    private var unregisterFn: MTUnregisterContactFrameCallbackFn?
    private var stopFn: MTDeviceStopFn?

    private(set) var status: String = "Waiting for Option + touch"

    static func isValidNormalized(x: Double, y: Double) -> Bool {
        x.isFinite && y.isFinite && x >= -0.05 && x <= 1.05 && y >= -0.05 && y <= 1.05
    }

    static func frameworkAvailable() -> Bool {
        let path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"
        guard let h = dlopen(path, RTLD_LAZY) else { return false }
        dlclose(h)
        return true
    }

    func start(onSample: @escaping TouchSampleHandler) -> Bool {
        stop()

        let path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"
        guard let lib = dlopen(path, RTLD_LAZY) else {
            status = "Multitouch framework unavailable"
            return false
        }
        handle = lib

        guard let createListSym = dlsym(lib, "MTDeviceCreateList"),
              let registerSym = dlsym(lib, "MTRegisterContactFrameCallback"),
              let startSym = dlsym(lib, "MTDeviceStart"),
              let unregisterSym = dlsym(lib, "MTUnregisterContactFrameCallback"),
              let stopSym = dlsym(lib, "MTDeviceStop") else {
            status = "Multitouch API symbols missing"
            stop()
            return false
        }

        let createList = unsafeBitCast(createListSym, to: MTDeviceCreateListFn.self)
        let register = unsafeBitCast(registerSym, to: MTRegisterContactFrameCallbackFn.self)
        let startDev = unsafeBitCast(startSym, to: MTDeviceStartFn.self)
        let unregister = unsafeBitCast(unregisterSym, to: MTUnregisterContactFrameCallbackFn.self)
        let stopDev = unsafeBitCast(stopSym, to: MTDeviceStopFn.self)

        unregisterFn = unregister
        stopFn = stopDev

        guard let cfArray = createList()?.takeRetainedValue() else {
            status = "No trackpad found"
            return false
        }

        let count = CFArrayGetCount(cfArray)
        guard count > 0 else {
            status = "No trackpad found"
            return false
        }

        CallbackBridge.shared.handler = { state, x, y in
            let clampedX = min(max(x, 0.0), 1.0)
            let clampedY = min(max(y, 0.0), 1.0)
            DispatchQueue.main.async {
                onSample(state, clampedX, clampedY)
            }
        }

        for i in 0..<count {
            if let raw = CFArrayGetValueAtIndex(cfArray, i) {
                let dev = UnsafeMutableRawPointer(mutating: raw)
                devices.append(dev)
                register(dev, multitouchCallback)
                startDev(dev, 0)
            }
        }

        status = "Waiting for Option + touch"
        return !devices.isEmpty
    }

    func stop() {
        CallbackBridge.shared.handler = nil
        if let unregisterFn, let stopFn {
            for dev in devices {
                unregisterFn(dev, multitouchCallback)
                stopFn(dev)
            }
        }
        devices.removeAll()
        unregisterFn = nil
        stopFn = nil
        if let handle {
            dlclose(handle)
            self.handle = nil
        }
    }

    deinit {
        stop()
    }
}
