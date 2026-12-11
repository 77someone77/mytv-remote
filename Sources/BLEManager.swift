import CoreBluetooth
import Foundation

extension Data {
    init?(hex: String) {
        let s = hex.replacingOccurrences(of: " ", with: "")
        guard !s.isEmpty, s.count % 2 == 0 else { return nil }
        var d = Data()
        var i = s.startIndex
        while i < s.endIndex {
            let j = s.index(i, offsetBy: 2)
            guard let b = UInt8(s[i..<j], radix: 16) else { return nil }
            d.append(b)
            i = j
        }
        self = d
    }
}

final class BLEManager: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    struct Device: Identifiable {
        let id: UUID
        var name: String
        var rssi: Int
        var adv: String
        let peripheral: CBPeripheral
    }
    struct Char: Identifiable {
        let id: String
        let service: String
        let uuid: String
        let props: String
        let writable: Bool
        let char: CBCharacteristic
    }

    @Published var stateText = "Starting Bluetooth..."
    @Published var devices: [Device] = []
    @Published var scanning = false
    @Published var connected: CBPeripheral?
    @Published var chars: [Char] = []
    @Published var log: [String] = []
    @Published var writeChar: String
    @Published var codes: [String: String]

    private var central: CBCentralManager!

    override init() {
        writeChar = UserDefaults.standard.string(forKey: "wc") ?? ""
        codes = (UserDefaults.standard.dictionary(forKey: "codes") as? [String: String]) ?? [:]
        super.init()
        central = CBCentralManager(delegate: self, queue: nil)
    }

    func save() {
        UserDefaults.standard.set(writeChar, forKey: "wc")
        UserDefaults.standard.set(codes, forKey: "codes")
    }

    func addLog(_ s: String) {
        let f = DateFormatter(); f.dateFormat = "HH:mm:ss"
        log.insert("\(f.string(from: Date()))  \(s)", at: 0)
        if log.count > 200 { log.removeLast() }
    }

    func start() {
        guard central.state == .poweredOn else { addLog("Cannot scan: \(stateText)"); return }
        devices.removeAll()
        central.scanForPeripherals(withServices: nil, options: nil)
        scanning = true
        addLog("Scan started")
    }

    func stop() {
        central.stopScan()
        scanning = false
        addLog("Scan stopped")
    }

    func connect(_ p: CBPeripheral) {
        stop()
        p.delegate = self
        chars.removeAll()
        addLog("Connecting to \(p.name ?? p.identifier.uuidString)...")
        central.connect(p, options: nil)
    }

    func disconnect() {
        if let p = connected { central.cancelPeripheralConnection(p) }
    }

    /// Sends the user-configured bytes for a button. Returns a status message.
    func send(_ key: String) -> String {
        guard let p = connected else { return "Not connected" }
        guard let c = chars.first(where: { $0.id == writeChar }) else { return "No write characteristic chosen (Settings)" }
        guard let hex = codes[key], let data = Data(hex: hex) else { return "No command bytes set for \(key)" }
        let type: CBCharacteristicWriteType = c.char.properties.contains(.write) ? .withResponse : .withoutResponse
        p.writeValue(data, for: c.char, type: type)
        addLog("Wrote \(hex) to \(c.uuid) (\(key))")
        return "Sent \(key)"
    }

    // MARK: CBCentralManagerDelegate
    func centralManagerDidUpdateState(_ c: CBCentralManager) {
        switch c.state {
        case .poweredOn: stateText = "Bluetooth is on"
        case .poweredOff: stateText = "Bluetooth is off. Turn it on in Control Center."
        case .unauthorized: stateText = "Bluetooth permission denied. Allow it in Settings > MyTV+ Remote."
        case .unsupported: stateText = "Bluetooth LE is not supported"
        default: stateText = "Bluetooth state unknown"
        }
    }

    func centralManager(_ c: CBCentralManager, didDiscover p: CBPeripheral, advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let name = p.name ?? (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? "Unnamed"
        var adv: [String] = []
        if let s = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] {
            adv.append("services: " + s.map { $0.uuidString }.joined(separator: ", "))
        }
        if let m = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data {
            adv.append("mfr data: " + m.map { String(format: "%02X", $0) }.joined())
        }
        if let conn = advertisementData[CBAdvertisementDataIsConnectable] as? NSNumber {
            adv.append(conn.boolValue ? "connectable" : "not connectable")
        }
        let d = Device(id: p.identifier, name: name, rssi: RSSI.intValue, adv: adv.joined(separator: " | "), peripheral: p)
        if let i = devices.firstIndex(where: { $0.id == d.id }) { devices[i] = d } else { devices.append(d) }
    }

    func centralManager(_ c: CBCentralManager, didConnect p: CBPeripheral) {
        connected = p
        addLog("Connected to \(p.name ?? p.identifier.uuidString). Discovering services...")
        p.discoverServices(nil)
    }

    func centralManager(_ c: CBCentralManager, didFailToConnect p: CBPeripheral, error: Error?) {
        addLog("Connection failed: \(error?.localizedDescription ?? "unknown error")")
    }

    func centralManager(_ c: CBCentralManager, didDisconnectPeripheral p: CBPeripheral, error: Error?) {
        if connected?.identifier == p.identifier { connected = nil }
        addLog("Disconnected" + (error.map { ": \($0.localizedDescription)" } ?? ""))
    }

    // MARK: CBPeripheralDelegate
    func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
        if let e = error { addLog("Service discovery error: \(e.localizedDescription)"); return }
        let svcs = p.services ?? []
        addLog("Found \(svcs.count) service(s)")
        for s in svcs { p.discoverCharacteristics(nil, for: s) }
    }

    func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor s: CBService, error: Error?) {
        if let e = error { addLog("Characteristic error: \(e.localizedDescription)"); return }
        for c in s.characteristics ?? [] {
            var pr: [String] = []
            let f = c.properties
            if f.contains(.read) { pr.append("read") }
            if f.contains(.write) { pr.append("write") }
            if f.contains(.writeWithoutResponse) { pr.append("writeNoResp") }
            if f.contains(.notify) { pr.append("notify") }
            if f.contains(.indicate) { pr.append("indicate") }
            let w = f.contains(.write) || f.contains(.writeWithoutResponse)
            chars.append(Char(id: "\(s.uuid.uuidString)/\(c.uuid.uuidString)", service: s.uuid.uuidString,
                              uuid: c.uuid.uuidString, props: pr.joined(separator: ", "), writable: w, char: c))
        }
    }

    func peripheral(_ p: CBPeripheral, didWriteValueFor c: CBCharacteristic, error: Error?) {
        addLog(error == nil ? "Write acknowledged" : "Write error: \(error!.localizedDescription)")
    }
}
