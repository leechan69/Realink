import Foundation
import CoreBluetooth
import HealthKit

class BandManager: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    @Published var isConnected = false
    @Published var isAuth = false
    @Published var statusText = "Menyiapkan Bluetooth..."
    @Published var lastBPM = 0
    @Published var lastSteps = 0
    @Published var savedCount = 0
    @Published var logText = ""
    
    private var central: CBCentralManager!
    private var band: CBPeripheral?
    private var c0AF6: CBCharacteristic?
    private var c0AF7: CBCharacteristic?
    private var c0AF1: CBCharacteristic?
    private var c0AF2: CBCharacteristic?
    private let health = HKHealthStore()
    private var lastSave: TimeInterval = 0
    
    private let sUUID = CBUUID(string: "0AF0")
    private let u0AF6 = CBUUID(string: "0AF6")
    private let u0AF7 = CBUUID(string: "0AF7")
    private let u0AF1 = CBUUID(string: "0AF1")
    private let u0AF2 = CBUUID(string: "0AF2")
    private let authHex = "04050C00A2E1F91A4829C249A81D385C"
    
    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: nil)
        requestHealth()
    }
    
    func log(_ msg: String) {
        DispatchQueue.main.async {
            self.logText = msg + "\n" + self.logText
        }
    }
    
    func requestHealth() {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        var types: Set<HKSampleType> = []
        if let hr = HKObjectType.quantityType(forIdentifier: .heartRate) {
            types.insert(hr)
        }
        if let st = HKObjectType.quantityType(forIdentifier: .stepCount) {
            types.insert(st)
        }
        health.requestAuthorization(toShare: types, read: nil) { ok, _ in
            self.log(ok ? "HealthKit: Diizinkan" : "HealthKit: Ditolak")
        }
    }
    
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state == .poweredOn {
            startScan()
        } else {
            DispatchQueue.main.async {
                self.statusText = "Bluetooth Mati"
            }
        }
    }
    
    func startScan() {
        guard central.state == .poweredOn else { return }
        if let existing = central.retrieveConnectedPeripherals(withServices: [sUUID]).first {
            connect(existing)
            return
        }
        DispatchQueue.main.async {
            self.statusText = "Memindai Realme Band..."
        }
        central.scanForPeripherals(withServices: nil)
    }
    
    func centralManager(_ central: CBCentralManager, didDiscover p: CBPeripheral, advertisementData: [String : Any], rssi RSSI: NSNumber) {
        let name = p.name ?? (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? ""
        if name.lowercased().contains("realme") {
            central.stopScan()
            connect(p)
        }
    }
    
    func connect(_ p: CBPeripheral) {
        band = p
        band?.delegate = self
        DispatchQueue.main.async {
            self.statusText = "Menghubungkan..."
        }
        central.connect(p)
    }
    
    func centralManager(_ central: CBCentralManager, didConnect p: CBPeripheral) {
        DispatchQueue.main.async {
            self.isConnected = true
            self.statusText = "Mencari layanan..."
        }
        p.discoverServices([sUUID])
    }
    
    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral p: CBPeripheral, error: Error?) {
        DispatchQueue.main.async {
            self.isConnected = false
            self.isAuth = false
            self.statusText = "Terputus"
        }
        central.connect(p)
    }
    
    func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
        p.services?.filter { $0.uuid == sUUID }.forEach {
            p.discoverCharacteristics([u0AF6, u0AF7, u0AF1, u0AF2], for: $0)
        }
    }
    
    func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor s: CBService, error: Error?) {
        s.characteristics?.forEach { c in
            if c.uuid == u0AF7 {
                c0AF7 = c
                p.setNotifyValue(true, for: c)
            } else if c.uuid == u0AF2 {
                c0AF2 = c
                p.setNotifyValue(true, for: c)
            } else if c.uuid == u0AF6 {
                c0AF6 = c
            } else if c.uuid == u0AF1 {
                c0AF1 = c
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            self.log("TX Auth...")
            self.send(self.authHex, to: self.c0AF6)
        }
    }
    
    func peripheral(_ p: CBPeripheral, didUpdateValueFor c: CBCharacteristic, error: Error?) {
        guard let data = c.value else { return }
        let bytes = Array(data)
        let hex = bytes.map { String(format: "%02X", $0) }.joined()
        log("RX [" + c.uuid.uuidString + "]: " + hex)
        
        if hex.hasPrefix("040500") {
            DispatchQueue.main.async {
                self.isAuth = true
                self.statusText = "Terhubung & Siap"
            }
            syncAll()
        } else if bytes.count >= 8 && bytes[0] == 0x08 && (bytes[1] == 0x01 || bytes[1] == 0x02) {
            let steps = Int(bytes[4]) + (Int(bytes[5]) * 256) + (Int(bytes[6]) * 65536)
            if steps > 0 && steps < 100000 {
                DispatchQueue.main.async {
                    self.lastSteps = steps
                }
                saveSteps(Double(steps))
            }
        } else if bytes.count >= 6 && bytes[0] == 0x08 && (bytes[1] == 0x03 || bytes[1] == 0x04) {
            let now = Date().timeIntervalSince1970
            if now - lastSave > 5, let bpm = bytes.dropFirst(4).first(where: { $0 >= 45 && $0 <= 210 }) {
                lastSave = now
                DispatchQueue.main.async {
                    self.lastBPM = Int(bpm)
                }
                saveHeartRate(Double(bpm))
            }
        }
    }
    
    func syncAll() {
        syncTime()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            self.send("0801010000000000000000000000000000000000", to: self.c0AF6)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            self.send("0803010000000000000000000000000000000000", to: self.c0AF6)
        }
    }
    
    func syncTime() {
        let now = Date()
        let cal = Calendar.current
        let yr = cal.component(.year, from: now)
        let yrLow = UInt8(yr % 256)
        let yrHigh = UInt8(yr / 256)
        let wd = cal.component(.weekday, from: now)
        let vfWd = UInt8(wd == 1 ? 7 : wd - 1)
        
        var pkt: [UInt8] = [
            0x03, 0x01, yrLow, yrHigh,
            UInt8(cal.component(.month, from: now)),
            UInt8(cal.component(.day, from: now)),
            UInt8(cal.component(.hour, from: now)),
            UInt8(cal.component(.minute, from: now)),
            UInt8(cal.component(.second, from: now)),
            vfWd
        ]
        while pkt.count < 20 {
            pkt.append(0)
        }
        send(pkt.map { String(format: "%02X", $0) }.joined(), to: c0AF6)
        log("TX Set Time")
    }
    
    func findBand() {
        send("0308010000000000000000000000000000000000", to: c0AF6)
        log("TX Find Band")
    }
    
    private func send(_ hex: String, to c: CBCharacteristic?) {
        guard let b = band, let ch = c else { return }
        var d = Data()
        var idx = hex.startIndex
        while idx < hex.endIndex {
            let next = hex.index(idx, offsetBy: 2, limitedBy: hex.endIndex) ?? hex.endIndex
            if let byte = UInt8(hex[idx..<next], radix: 16) {
                d.append(byte)
            }
            idx = next
        }
        b.writeValue(d, for: ch, type: .withResponse)
    }
    
    private func saveHeartRate(_ bpm: Double) {
        guard let type = HKQuantityType.quantityType(forIdentifier: .heartRate) else { return }
        let unit = HKUnit.count().unitDivided(by: .minute())
        let sample = HKQuantitySample(type: type, quantity: HKQuantity(unit: unit, doubleValue: bpm), start: Date(), end: Date())
        health.save(sample) { ok, _ in
            if ok {
                DispatchQueue.main.async {
                    self.savedCount += 1
                }
                self.log("Saved HR: " + String(Int(bpm)) + " BPM")
            }
        }
    }
    
    private func saveSteps(_ steps: Double) {
        guard let type = HKQuantityType.quantityType(forIdentifier: .stepCount) else { return }
        let sample = HKQuantitySample(type: type, quantity: HKQuantity(unit: .count(), doubleValue: steps), start: Date(), end: Date())
        health.save(sample) { ok, _ in
            if ok {
                DispatchQueue.main.async {
                    self.savedCount += 1
                }
                self.log("Saved Steps: " + String(Int(steps)))
            }
        }
    }
}
