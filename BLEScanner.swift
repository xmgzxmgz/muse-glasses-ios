import Combine
import CoreBluetooth
import Foundation

struct DiscoveredDevice: Identifiable {
    let id: UUID
    var name: String
    var rssi: Int
    var advertisedServices: [String]
}

/// Diagnostic scanner: finds out whether the glasses expose any BLE (GATT)
/// services that a third-party iOS app is allowed to talk to.
/// The known Android protocol uses Bluetooth Classic SPP, which iOS blocks
/// for non-MFi accessories, so this scan decides if a native iOS control
/// channel exists at all.
final class BLEScanner: NSObject, ObservableObject {
    @Published var devices: [DiscoveredDevice] = []
    @Published var isScanning: Bool = false
    @Published var log: String = ""
    @Published var bluetoothState: String = "未知"

    private var central: CBCentralManager?
    private var peripherals: [UUID: CBPeripheral] = [:]
    private var connected: CBPeripheral?
    private var pendingScan = false

    func startScan() {
        if central == nil {
            central = CBCentralManager(delegate: self, queue: .main)
        }
        devices.removeAll()
        peripherals.removeAll()
        isScanning = true
        // CBCentralManager reports its state asynchronously; scanning before
        // .poweredOn silently does nothing, so queue the first scan.
        if central?.state == .poweredOn {
            beginScan()
        } else {
            pendingScan = true
            appendLog("等藍牙就緒後開始掃描…")
        }
    }

    private func beginScan() {
        pendingScan = false
        appendLog("開始掃描 BLE 裝置…")
        central?.scanForPeripherals(withServices: nil, options: [
            CBCentralManagerScanOptionAllowDuplicatesKey: false
        ])
    }

    func stopScan() {
        pendingScan = false
        central?.stopScan()
        isScanning = false
        appendLog("停止掃描，共找到 \(devices.count) 個裝置。")
    }

    func inspect(_ device: DiscoveredDevice) {
        guard let peripheral = peripherals[device.id] else { return }
        stopScan()
        connected = peripheral
        peripheral.delegate = self
        appendLog("連接 \(device.name)，探索 GATT 服務…")
        central?.connect(peripheral, options: nil)
    }

    private func appendLog(_ line: String) {
        log += line + "\n"
    }
}

extension BLEScanner: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn: bluetoothState = "藍牙已開啟"
        case .poweredOff: bluetoothState = "藍牙未開啟"
        case .unauthorized: bluetoothState = "沒有藍牙權限"
        case .unsupported: bluetoothState = "此裝置不支援 BLE"
        default: bluetoothState = "藍牙狀態：\(central.state.rawValue)"
        }
        appendLog(bluetoothState)
        if central.state == .poweredOn && pendingScan {
            beginScan()
        }
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let name = peripheral.name
            ?? (advertisementData[CBAdvertisementDataLocalNameKey] as? String)
            ?? "(無名稱)"
        let services = (advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID])?
            .map { $0.uuidString } ?? []
        peripherals[peripheral.identifier] = peripheral
        let device = DiscoveredDevice(
            id: peripheral.identifier,
            name: name,
            rssi: RSSI.intValue,
            advertisedServices: services
        )
        if let index = devices.firstIndex(where: { $0.id == device.id }) {
            devices[index] = device
        } else {
            devices.append(device)
        }
        devices.sort { $0.rssi > $1.rssi }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        appendLog("已連接 \(peripheral.name ?? "裝置")，探索服務中…")
        peripheral.discoverServices(nil)
    }

    func centralManager(
        _ central: CBCentralManager,
        didFailToConnect peripheral: CBPeripheral,
        error: Error?
    ) {
        appendLog("連接失敗：\(error?.localizedDescription ?? "未知錯誤")")
    }
}

extension BLEScanner: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        if let error {
            appendLog("探索服務失敗：\(error.localizedDescription)")
            return
        }
        guard let services = peripheral.services, !services.isEmpty else {
            appendLog("這個裝置沒有公開任何 GATT 服務。")
            return
        }
        for service in services {
            appendLog("服務：\(service.uuid.uuidString)")
            peripheral.discoverCharacteristics(nil, for: service)
        }
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: Error?
    ) {
        if let error {
            appendLog("探索特徵失敗：\(error.localizedDescription)")
            return
        }
        for characteristic in service.characteristics ?? [] {
            appendLog("  特徵：\(characteristic.uuid.uuidString) 屬性：\(characteristic.properties.rawValue)")
        }
    }
}
