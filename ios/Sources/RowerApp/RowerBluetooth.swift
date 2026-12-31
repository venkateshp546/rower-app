import CoreBluetooth
import CRower

/// Finds the first FTMS rower, subscribes to its data and reconnects if it drops.
final class RowerBluetooth: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    @Published var status = "Starting Bluetooth…"
    var onSample: ((RowerSample) -> Void)?

    private let ftms = CBUUID(string: "1826")
    private let rowerData = CBUUID(string: "2AD1")
    private let controlPoint = CBUUID(string: "2AD9")
    private var central: CBCentralManager!
    private var rower: CBPeripheral?

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    private func scan() {
        rower = nil
        status = "Searching for rower… pull a few strokes to wake it"
        central.scanForPeripherals(withServices: [ftms])
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn: scan()
        case .unauthorized: status = "Allow Bluetooth for Rower in Settings"
        case .poweredOff: status = "Turn Bluetooth on"
        default: status = "Bluetooth not available"
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String: Any], rssi RSSI: NSNumber) {
        rower = peripheral
        central.stopScan()
        status = "Connecting to \(peripheral.name ?? "rower")…"
        central.connect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        status = "Connected to \(peripheral.name ?? "rower")"
        peripheral.delegate = self
        peripheral.discoverServices([ftms])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        if central.state == .poweredOn { scan() }
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        if central.state == .poweredOn { scan() }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        for service in peripheral.services ?? [] {
            peripheral.discoverCharacteristics([rowerData, controlPoint], for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for c in service.characteristics ?? [] where c.uuid == rowerData || c.uuid == controlPoint {
            peripheral.setNotifyValue(true, for: c)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        // Some rowers only stream after "Request Control" (opcode 0x00).
        if characteristic.uuid == controlPoint && error == nil {
            peripheral.writeValue(Data([0x00]), for: characteristic, type: .withResponse)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard characteristic.uuid == rowerData, let data = characteristic.value else { return }
        var sample = RowerSample()
        let ok = data.withUnsafeBytes { raw in
            rower_parse(raw.bindMemory(to: UInt8.self).baseAddress, raw.count, &sample)
        }
        if ok { onSample?(sample) }
    }
}
