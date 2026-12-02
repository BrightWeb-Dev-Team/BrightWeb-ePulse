import Foundation
import CoreBluetooth
import Combine
import CoreLocation
import WeatherKit

struct NearbyDevice: Identifiable {
    let peripheral: CBPeripheral
    let name: String
    let signal: Int
    var id: UUID { peripheral.identifier }
}
final class BluetoothStore: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    @Published var devices: [NearbyDevice] = []
    @Published var message = "通过蓝牙连接你的 Quote/0"
    @Published var connectedName: String?
    @Published var isScanning = false
    @Published var isConnecting = false
    @Published var isReady = false
    @Published var isSending = false
    @Published var progress = 0.0
    @Published var didSync = false
    @Published var needsClock = false
    @Published var batteryLevel: Int?
    @Published var isWeatherSyncing = false
    private var central: CBCentralManager!
    private var device: CBPeripheral?
    private var control: CBCharacteristic?
    private var stream: CBCharacteristic?
    private var payload = Data()
    private var offset = 0
    private var pendingBytes = 0
    private var timeout: DispatchWorkItem?
    private var scanTimeout: DispatchWorkItem?
    private var poll: DispatchWorkItem?
    private var weatherTimeout: DispatchWorkItem?
    private var weatherReconnect: DispatchWorkItem?
    private var weatherReconnectAttempts = 0
    private var automaticWeatherTimer: Timer?
    private var weatherLatitude = 31.2304
    private var weatherLongitude = 121.4737
    private var commitStarted: Date?
    private var wantsScan = false
    private enum Phase { case idle, begin, chunks, commit, result, weatherCommand, weatherResult, clockCommand }
    private var phase = Phase.idle
    private let serviceID = CBUUID(string: TransferPacket.service)
    private let controlID = CBUUID(string: TransferPacket.control)
    private let streamID = CBUUID(string: TransferPacket.stream)
    override init() {
        super.init(); central = CBCentralManager(delegate: self, queue: .main)
    }
    func configureAutomaticWeather(latitude: Double, longitude: Double) {
        weatherLatitude = latitude; weatherLongitude = longitude
        startAutomaticWeatherTimer()
        if isReady { scheduleAutomaticWeather(after: 0.2) }
    }
    private func startAutomaticWeatherTimer() {
        automaticWeatherTimer?.invalidate()
        automaticWeatherTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            self?.syncAutomaticWeather()
        }
        automaticWeatherTimer?.tolerance = 5
    }
    private func scheduleAutomaticWeather(after delay: Double) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            self?.syncAutomaticWeather()
        }
    }
    private func syncAutomaticWeather() {
        syncWeather(latitude: weatherLatitude, longitude: weatherLongitude)
    }
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            if wantsScan { beginScan() } else { message = "蓝牙已开启，可以查找设备" }
        case .poweredOff: stopScan(); resetConnection(); message = "请开启 iPhone 蓝牙"
        case .unauthorized: message = "请在系统设置中允许「课表」使用蓝牙"
        case .unsupported: message = "当前环境未提供蓝牙，请在 iPhone 真机连接"
        default: message = "正在准备蓝牙…"
        }
    }
    func scan() {
        guard device == nil else { return }
        wantsScan = true
        guard central.state == .poweredOn else {
            isScanning = true
            message = "正在等待 iPhone 蓝牙就绪…"
            return
        }
        beginScan()
    }
    private func beginScan() {
        devices = []; isScanning = true; message = "正在查找 Quote/0…"
        central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
        scanTimeout?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }; self.stopScan()
            if self.devices.isEmpty { self.message = "尚未发现设备，请确认已刷入配套课表固件并通电" }
        }
        scanTimeout = work; DispatchQueue.main.asyncAfter(deadline: .now() + 15, execute: work)
    }
    func stopScan() { wantsScan = false; central.stopScan(); isScanning = false; scanTimeout?.cancel() }
    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? peripheral.name ?? "Quote/0"
        let services = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
        guard services.contains(serviceID) || name.localizedCaseInsensitiveContains("quote") else { return }
        let entry = NearbyDevice(peripheral: peripheral, name: name, signal: RSSI.intValue)
        if let i = devices.firstIndex(where: { $0.id == entry.id }) { devices[i] = entry } else { devices.append(entry) }
    }
    func connect(_ nearby: NearbyDevice) {
        guard device == nil else { return }
        stopScan(); device = nearby.peripheral; device?.delegate = self; isConnecting = true
        message = "正在连接 \(nearby.name)…"; central.connect(nearby.peripheral)
        armTimeout("连接超时，请靠近设备后重试", seconds: 30)
    }
    func disconnect() {
        guard !isSending else { return }
        if let device { central.cancelPeripheralConnection(device) }
    }
    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        weatherReconnect?.cancel()
        connectedName = peripheral.name ?? "Quote/0"; message = "正在读取设备信息…"
        peripheral.discoverServices([serviceID]); armTimeout("读取设备超时，请重新连接", seconds: 45)
    }
    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        if isWeatherSyncing {
            scheduleWeatherReconnect(peripheral)
            return
        }
        resetConnection(); message = error?.localizedDescription ?? "连接失败，请重试"
    }
    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        if isWeatherSyncing {
            timeout?.cancel(); poll?.cancel()
            device = peripheral; device?.delegate = self; control = nil; stream = nil
            isReady = false; isConnecting = true
            message = "设备正在联网更新天气，等待蓝牙恢复…"
            scheduleWeatherReconnect(peripheral)
            return
        }
        let interrupted = isSending
        let priorMessage = message
        resetConnection()
        if interrupted { message = "传输中断，请重新连接并同步；设备保留上次完整课表" }
        else if let error { message = error.localizedDescription }
        else if didSync { message = "已断开，设备继续显示已保存的课表" }
        else { message = priorMessage }
    }
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        if let error { fail(error.localizedDescription); return }
        guard let service = peripheral.services?.first(where: { $0.uuid == serviceID }) else { fail("设备未提供课表服务，请检查固件版本"); return }
        peripheral.discoverCharacteristics([controlID, streamID], for: service)
    }
    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        if let error { fail(error.localizedDescription); return }
        control = service.characteristics?.first { $0.uuid == controlID }
        stream = service.characteristics?.first { $0.uuid == streamID }
        guard let control, let stream, control.properties.contains(.write),
              control.properties.contains(.read), stream.properties.contains(.write) else {
            fail("设备课表接口不完整，请检查固件"); return
        }
        peripheral.readValue(for: control)
    }
    func sync(_ schedule: Timetable, periods: [ClassPeriod], sleepModeEnabled: Bool,
              todos: [String], wifiSSID: String, wifiPassword: String,
              latitude: Double, longitude: Double, breakImageData: Data? = nil) {
        guard isReady, !isSending, let device, let control else { return }
        do { payload = try TransferPacket.package(schedule, periods: periods,
                                                  frames: ScreenRenderer.frames(schedule, todos: todos, breakImageData: breakImageData),
                                                  sleepModeEnabled: sleepModeEnabled, wifiSSID: wifiSSID,
                                                  wifiPassword: wifiPassword, latitude: latitude, longitude: longitude) }
        catch { message = error.localizedDescription; return }
        schedule.save(); didSync = false; progress = 0; offset = 0; isSending = true; phase = .begin
        message = "正在传输课表，请保持 App 在前台"
        device.writeValue(TransferPacket.begin(payload), for: control, type: .withResponse)
        armTimeout("同步超时，请重新连接后重试")
    }
    func syncWeather(latitude: Double, longitude: Double) {
        guard isReady, !isSending, !isWeatherSyncing else { return }
        weatherReconnectAttempts = 0; isWeatherSyncing = true; phase = .weatherCommand
        message = "iPhone 正在获取当前位置天气…"
        weatherTimeout?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.finishWeatherSync("天气同步超时，请检查 iPhone 网络") }
        weatherTimeout = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 30, execute: work)
        Task { [weak self] in
            do {
                let location = CLLocation(latitude: latitude, longitude: longitude)
                let current = try await WeatherService.shared.weather(for: location, including: .current)
                await MainActor.run {
                    guard let self, self.isWeatherSyncing, self.phase == .weatherCommand,
                          let device = self.device, let control = self.control else { return }
                    self.message = "正在通过蓝牙更新天气…"
                    device.writeValue(Data([5, Self.weatherCode(for: current.symbolName)]),
                                      for: control, type: .withResponse)
                    self.armTimeout("天气蓝牙同步超时，请重新连接", seconds: 20)
                }
            } catch {
                await MainActor.run { [weak self] in
                    self?.finishWeatherSync("Apple 天气获取超时，请检查网络后重试")
                }
            }
        }
    }
    private func syncClock() {
        guard isReady, !isSending, !isWeatherSyncing, phase == .idle,
              let device, let control else { return }
        var command = Data([6])
        command.appendLE(UInt32(Date().timeIntervalSince1970))
        command.appendLE(UInt32(bitPattern: Int32(TimeZone.current.secondsFromGMT())))
        phase = .clockCommand
        device.writeValue(command, for: control, type: .withResponse)
        armTimeout("自动校时超时，请重新连接", seconds: 15)
    }
    private static func weatherCode(for symbol: String) -> UInt8 {
        let name = symbol.lowercased()
        if name.contains("thunder") { return 95 }
        if name.contains("snow") || name.contains("sleet") || name.contains("hail") { return 71 }
        if name.contains("rain") || name.contains("drizzle") { return 61 }
        if name.contains("fog") || name.contains("haze") || name.contains("smoke") { return 45 }
        if name.contains("cloud.sun") || name.contains("cloud.moon") { return 2 }
        if name.contains("cloud") { return 3 }
        return 0
    }
    private func sendNext() {
        guard let device, let stream, let control else { return }
        if offset == payload.count {
            phase = .commit; message = "传输完成，正在保存并刷新墨水屏…"
            device.writeValue(Data([2]), for: control, type: .withResponse)
        } else {
            phase = .chunks
            let capacity = min(180, device.maximumWriteValueLength(for: .withResponse) - 4)
            guard capacity > 0 else { fail("蓝牙传输长度异常，请重新连接"); return }
            pendingBytes = min(capacity, payload.count - offset)
            var chunk = Data(); chunk.appendLE(UInt32(offset)); chunk.append(payload[offset..<(offset + pendingBytes)])
            device.writeValue(chunk, for: stream, type: .withResponse)
        }
        armTimeout("设备响应超时，请重新连接后重试")
    }
    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        timeout?.cancel()
        if let error {
            if (error as NSError).code == 14 {
                fail("同步协议版本不匹配，请安装最新版 App 后重新同步")
            } else {
                fail("同步未完成：\(error.localizedDescription)")
            }
            return
        }
        switch phase {
        case .begin: sendNext()
        case .chunks:
            offset += pendingBytes; progress = Double(offset) / Double(payload.count); sendNext()
        case .commit:
            phase = .result; commitStarted = Date(); readResult()
        case .weatherCommand:
            phase = .weatherResult; commitStarted = Date(); readWeatherResult()
        case .clockCommand:
            phase = .idle; message = "已连接，时间已与 iPhone 同步"
        default: break
        }
    }
    private func readWeatherResult() {
        guard let device, let control, phase == .weatherResult else { return }
        device.readValue(for: control)
    }
    private func readResult() {
        guard let device, let control, phase == .result else { return }
        if Date().timeIntervalSince(commitStarted ?? Date()) > 60 { fail("屏幕刷新等待超时，请重新连接查看设备状态"); return }
        device.readValue(for: control); armTimeout("读取保存结果超时，请重新连接")
    }
    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard characteristic.uuid == controlID else { return }
        timeout?.cancel()
        if let error {
            if phase == .weatherResult {
                message = "设备正在更新天气，等待同步结果…"
                scheduleWeatherPoll()
                return
            }
            fail(error.localizedDescription); return
        }
        guard let data = characteristic.value, data.count >= 16, data[0] == 1 else { fail("设备协议版本不匹配"); return }
        needsClock = data[3] == 0
        batteryLevel = data[14] <= 100 ? Int(data[14]) : nil
        if phase == .weatherResult {
            guard data.count >= 18 else { isWeatherSyncing = false; phase = .idle; message = "设备固件不支持手动同步天气"; return }
            switch data[16] {
            case 2:
                finishWeatherSync("天气已更新，墨水屏已刷新。")
            case 3:
                finishWeatherSync("天气更新失败，请重新连接设备。")
            default:
                scheduleWeatherPoll()
            }
        } else if phase == .result {
            switch data[1] {
            case 3:
                guard data.uint32LE(at: 8) == UInt32(payload.count), data.uint32LE(at: 4) == UInt32(payload.count) else {
                    fail("设备回执长度不匹配，请重新同步"); return
                }
                phase = .idle; isSending = false; didSync = true; progress = 1; payload = Data()
                message = "课表已保存，墨水屏已刷新。现在可以断开蓝牙。"
            case 4: fail("设备保存失败（代码 \(data[2])），上次完整课表仍保留")
            case 5: fail("课表已保存，但屏幕刷新异常。请检查设备后重新同步")
            default:
                let work = DispatchWorkItem { [weak self] in self?.readResult() }
                poll = work; DispatchQueue.main.asyncAfter(deadline: .now() + 0.7, execute: work)
            }
        } else {
            isConnecting = false; isReady = true
            if data[1] == 5 { message = "已连接；设备报告屏幕刷新异常，请检查屏幕后同步" }
            else { message = needsClock ? "已连接，同步课表时将自动校准设备时间" : "已连接，可以同步课表" }
        }
    }
    private func armTimeout(_ text: String, seconds: Double = 20) {
        timeout?.cancel(); let work = DispatchWorkItem { [weak self] in self?.fail(text) }
        timeout = work; DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }
    private func scheduleWeatherPoll() {
        poll?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.readWeatherResult() }
        poll = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: work)
    }
    private func scheduleWeatherReconnect(_ peripheral: CBPeripheral) {
        guard isWeatherSyncing else { return }
        weatherReconnect?.cancel()
        weatherReconnectAttempts += 1
        let delay = min(Double(weatherReconnectAttempts) * 1.5, 6)
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.isWeatherSyncing, peripheral.state == .disconnected else { return }
            self.message = "天气更新中，正在重新连接设备…"
            self.central.connect(peripheral)
        }
        weatherReconnect = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }
    private func finishWeatherSync(_ text: String) {
        timeout?.cancel(); poll?.cancel(); weatherTimeout?.cancel(); weatherReconnect?.cancel()
        isWeatherSyncing = false; isConnecting = false; phase = .idle; message = text
        weatherReconnectAttempts = 0
    }
    private func fail(_ text: String) {
        timeout?.cancel(); poll?.cancel(); weatherTimeout?.cancel(); weatherReconnect?.cancel()
        message = text; isSending = false; isWeatherSyncing = false; phase = .idle; payload = Data()
        if let device { central.cancelPeripheralConnection(device) }
        isReady = false
    }
    private func resetConnection() {
        timeout?.cancel(); poll?.cancel(); weatherTimeout?.cancel(); weatherReconnect?.cancel()
        device = nil; control = nil; stream = nil
        connectedName = nil; isReady = false; isConnecting = false; isSending = false; isWeatherSyncing = false; phase = .idle; payload = Data()
        batteryLevel = nil
    }
}
