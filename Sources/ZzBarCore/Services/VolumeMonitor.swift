import CoreAudio
import Foundation

/// 默认输出设备的音量/静音监听。
///
/// 全部走 CoreAudio 的属性监听（`AudioObjectAddPropertyListenerBlock`），
/// 键盘音量键、控制中心、其他 App 的改动都会即时回调，无需轮询。
public final class VolumeMonitor {

    public private(set) var state = VolumeState()
    public var onChange: ((VolumeState) -> Void)?
    /// 默认输出设备切到耳机（蓝牙 / 有线）时回调一次，用于菜单栏的 2.5 s 动画。
    public var onHeadphonesConnected: (() -> Void)?

    private struct Registration {
        let object: AudioObjectID
        var address: AudioObjectPropertyAddress
        let block: AudioObjectPropertyListenerBlock
    }

    private var device = AudioObjectID(kAudioObjectUnknown)
    private var registrations: [Registration] = []
    private let listenerQueue = DispatchQueue.main
    private let emitQueue = DispatchQueue.main
    private var isRunning = false
    private var hasBoundDevice = false

    public init() {}

    // MARK: - 生命周期

    public func start() {
        guard !isRunning else { return }
        isRunning = true
        addSystemListener()
        rebind(to: Self.defaultOutputDevice())
    }

    public func stop() {
        guard isRunning else { return }
        removeAllListeners()
        isRunning = false
    }

    public func refresh() {
        guard device != AudioObjectID(kAudioObjectUnknown) else { return }
        publish(readState())
    }

    // MARK: - 写入

    public func setLevel(_ level: Double) {
        guard device != AudioObjectID(kAudioObjectUnknown) else { return }
        let clamped = Float(max(0, min(1, level)))
        if !writeFloat(selector: kAudioDevicePropertyVolumeScalar, value: clamped) {
            // 主元素不支持时，逐个声道写。
            _ = writeFloat(selector: kAudioDevicePropertyVolumeScalar, element: 1, value: clamped)
            _ = writeFloat(selector: kAudioDevicePropertyVolumeScalar, element: 2, value: clamped)
        }
        if clamped > 0.001 {
            _ = writeMute(false)
        }
        var optimistic = state
        optimistic.level = Double(clamped)
        if clamped > 0.001 { optimistic.isMuted = false }
        publish(optimistic)
    }

    public func setMuted(_ muted: Bool) {
        guard device != AudioObjectID(kAudioObjectUnknown) else { return }
        _ = writeMute(muted)
        var optimistic = state
        optimistic.isMuted = muted
        publish(optimistic)
    }

    public func toggleMute() {
        setMuted(!state.isMuted)
    }

    // MARK: - 设备绑定

    private static func defaultOutputDevice() -> AudioObjectID {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var deviceID = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &deviceID
        )
        return status == noErr ? deviceID : AudioObjectID(kAudioObjectUnknown)
    }

    private func rebind(to newDevice: AudioObjectID) {
        for registration in registrations where registration.object != AudioObjectID(kAudioObjectSystemObject)
        {
            var address = registration.address
            AudioObjectRemovePropertyListenerBlock(
                registration.object, &address, listenerQueue, registration.block)
        }
        registrations.removeAll { $0.object != AudioObjectID(kAudioObjectSystemObject) }
        device = newDevice
        hasBoundDevice = newDevice != AudioObjectID(kAudioObjectUnknown)

        guard newDevice != AudioObjectID(kAudioObjectUnknown) else {
            publish(VolumeState(isAvailable: false))
            return
        }

        addDeviceListener(
            selector: kAudioDevicePropertyVolumeScalar, element: kAudioObjectPropertyElementMain)
        addDeviceListener(selector: kAudioDevicePropertyVolumeScalar, element: 1)
        addDeviceListener(selector: kAudioDevicePropertyVolumeScalar, element: 2)
        addDeviceListener(selector: kAudioDevicePropertyMute, element: kAudioObjectPropertyElementMain)
        addDeviceListener(selector: kAudioDevicePropertyMute, element: 1)
        addDeviceListener(selector: kAudioDevicePropertyMute, element: 2)

        publish(readState())
    }

    // MARK: - 监听注册

    private func addSystemListener() {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            guard let self else { return }
            let current = Self.defaultOutputDevice()
            guard current != self.device else { return }
            ZzLog.audio.notice("默认输出设备切换 -> \(current, privacy: .public)")
            let hadDevice = self.hasBoundDevice
            self.rebind(to: current)
            if hadDevice, self.state.isHeadphones {
                self.onHeadphonesConnected?()
            }
        }
        let status = AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject), &address, listenerQueue, block
        )
        guard status == noErr else {
            ZzLog.audio.error("注册默认设备监听失败: \(status, privacy: .public)")
            return
        }
        registrations.append(
            Registration(object: AudioObjectID(kAudioObjectSystemObject), address: address, block: block))
    }

    private func addDeviceListener(selector: AudioObjectPropertySelector, element: AudioObjectPropertyElement)
    {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: element
        )
        guard AudioObjectHasProperty(device, &address) else { return }
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            self?.refresh()
        }
        let status = AudioObjectAddPropertyListenerBlock(device, &address, listenerQueue, block)
        guard status == noErr else { return }
        registrations.append(Registration(object: device, address: address, block: block))
    }

    private func removeAllListeners() {
        for registration in registrations {
            var address = registration.address
            AudioObjectRemovePropertyListenerBlock(
                registration.object, &address, listenerQueue, registration.block)
        }
        registrations.removeAll()
        device = AudioObjectID(kAudioObjectUnknown)
    }

    // MARK: - 读取

    private func readState() -> VolumeState {
        let level = readLevel()
        let muted = readMute()
        let name = readDeviceName()
        return VolumeState(
            level: level ?? 0,
            isMuted: muted,
            deviceName: name,
            isAvailable: level != nil,
            isHeadphones: Self.looksLikeHeadphones(name: name, device: device)
        )
    }

    /// 蓝牙一律算耳机；有线看名称关键词（USB DAC、显示器音箱不会命中）。
    private static func looksLikeHeadphones(name: String, device: AudioObjectID) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyTransportType,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var transport: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        if AudioObjectGetPropertyData(device, &address, 0, nil, &size, &transport) == noErr {
            let bluetooth =
                transport == kAudioDeviceTransportTypeBluetooth
                || transport == kAudioDeviceTransportTypeBluetoothLE
            if bluetooth {
                return true
            }
        }
        let lowered = name.lowercased()
        let keywords = ["headphone", "airpods", "beats", "earbud", "headset", "buds", "耳机"]
        return keywords.contains { lowered.contains($0) }
    }

    private func readLevel() -> Double? {
        if let master: Float = readFloat(selector: kAudioDevicePropertyVolumeScalar) {
            return Double(master)
        }
        var values: [Double] = []
        if let left: Float = readFloat(selector: kAudioDevicePropertyVolumeScalar, element: 1) {
            values.append(Double(left))
        }
        if let right: Float = readFloat(selector: kAudioDevicePropertyVolumeScalar, element: 2) {
            values.append(Double(right))
        }
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }

    private func readMute() -> Bool {
        if let master: UInt32 = readUInt32(selector: kAudioDevicePropertyMute) {
            return master != 0
        }
        if let left: UInt32 = readUInt32(selector: kAudioDevicePropertyMute, element: 1) {
            return left != 0
        }
        return false
    }

    private func readDeviceName() -> String {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        // 属性值是 +1 的 CFString，用 Unmanaged 接住再 takeRetainedValue，避免桥接警告与泄漏。
        var name: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = withUnsafeMutablePointer(to: &name) { pointer in
            AudioObjectGetPropertyData(device, &address, 0, nil, &size, pointer)
        }
        guard status == noErr, size > 0, let name else { return "输出设备" }
        let text = name.takeRetainedValue() as String
        return text.isEmpty ? "输出设备" : text
    }

    private func readFloat(
        selector: AudioObjectPropertySelector,
        element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain
    ) -> Float? {
        var address = AudioObjectPropertyAddress(
            mSelector: selector, mScope: kAudioDevicePropertyScopeOutput, mElement: element)
        guard AudioObjectHasProperty(device, &address) else { return nil }
        var value: Float = 0
        var size = UInt32(MemoryLayout<Float>.size)
        let status = AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value)
        return status == noErr ? value : nil
    }

    private func readUInt32(
        selector: AudioObjectPropertySelector,
        element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain
    ) -> UInt32? {
        var address = AudioObjectPropertyAddress(
            mSelector: selector, mScope: kAudioDevicePropertyScopeOutput, mElement: element)
        guard AudioObjectHasProperty(device, &address) else { return nil }
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        let status = AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value)
        return status == noErr ? value : nil
    }

    // MARK: - 写入原语

    @discardableResult
    private func writeFloat(
        selector: AudioObjectPropertySelector,
        element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain, value: Float
    ) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: selector, mScope: kAudioDevicePropertyScopeOutput, mElement: element)
        guard AudioObjectHasProperty(device, &address) else { return false }
        var mutable = value
        let size = UInt32(MemoryLayout<Float>.size)
        return AudioObjectSetPropertyData(device, &address, 0, nil, size, &mutable) == noErr
    }

    @discardableResult
    private func writeMute(_ muted: Bool) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectHasProperty(device, &address) else { return false }
        var value: UInt32 = muted ? 1 : 0
        let size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectSetPropertyData(device, &address, 0, nil, size, &value) == noErr
    }

    private func publish(_ next: VolumeState) {
        guard next != state else { return }
        state = next
        let callback = onChange
        emitQueue.async {
            callback?(next)
        }
    }
}
