import Foundation
import CoreBluetooth
import SwiftUI

@MainActor
final class BluetoothRadio: NSObject, ObservableObject {
    static let serviceUUID = CBUUID(string: "7B6E0001-7A4B-4D31-9A2C-5E7F4B110001")
    static let chatUUID    = CBUUID(string: "7B6E0002-7A4B-4D31-9A2C-5E7F4B110001")

    @Published var status = "Starting Bluetooth…"
    @Published var isAdvertising = false
    @Published var isScanning = false
    @Published var connectedPeerName: String?
    @Published var messages: [ChatMessage] = []
    @Published var draft = ""

    private let localID: String
    private let localAdvertisedName: String
    private var peripheralManager: CBPeripheralManager!
    private var centralManager: CBCentralManager!
    private var chatCharacteristic: CBMutableCharacteristic?
    private var connectedPeripheral: CBPeripheral?
    private var remoteChatCharacteristic: CBCharacteristic?
    private var subscribedCentrals: [UUID: CBCentral] = [:]
    private var didPublishService = false

    override init() {
        let defaults = UserDefaults.standard
        let storedID = defaults.string(forKey: "frequency.deviceID") ?? UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        defaults.set(storedID, forKey: "frequency.deviceID")
        localID = String(storedID.prefix(8))
        localAdvertisedName = "FREQ-\(String(storedID.prefix(8)))"
        super.init()
        peripheralManager = CBPeripheralManager(delegate: self, queue: .main)
        centralManager = CBCentralManager(delegate: self, queue: .main)
    }

    private func updateStatus() {
        if let connectedPeerName {
            status = "Connected to \(connectedPeerName) · Bluetooth only"
        } else if isAdvertising && isScanning {
            status = "Discoverable · searching for nearby FREQUENCY users"
        } else if isAdvertising {
            status = "Discoverable · waiting for nearby users"
        } else {
            status = "Waiting for Bluetooth…"
        }
    }

    private func publishServiceIfReady() {
        guard peripheralManager.state == .poweredOn, !didPublishService else { return }
        peripheralManager.removeAllServices()
        let characteristic = CBMutableCharacteristic(
            type: Self.chatUUID,
            properties: [.write, .writeWithoutResponse, .notify],
            value: nil,
            permissions: [.writeable]
        )
        chatCharacteristic = characteristic
        let service = CBMutableService(type: Self.serviceUUID, primary: true)
        service.characteristics = [characteristic]
        didPublishService = true
        peripheralManager.add(service)
    }

    private func startScanningIfReady() {
        guard centralManager.state == .poweredOn, connectedPeripheral == nil, !isScanning else { return }
        centralManager.scanForPeripherals(withServices: [Self.serviceUUID], options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
        isScanning = true
        updateStatus()
    }

    private func startAdvertising() {
        guard peripheralManager.state == .poweredOn, chatCharacteristic != nil, !peripheralManager.isAdvertising else { return }
        peripheralManager.startAdvertising([
            CBAdvertisementDataServiceUUIDsKey: [Self.serviceUUID],
            CBAdvertisementDataLocalNameKey: localAdvertisedName
        ])
    }

    private func receive(_ data: Data) {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              object["type"] as? String == "message",
              let text = object["text"] as? String,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let sender = object["sender"] as? String ?? "Nearby device"
        let message = ChatMessage(text: String(text.prefix(1000)), fromMe: false, sender: sender, time: Date())
        messages.append(message)
    }

    func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let envelope: [String: Any] = [
            "type": "message",
            "id": UUID().uuidString,
            "sender": localAdvertisedName,
            "text": String(text.prefix(1000)),
            "timestamp": Date().timeIntervalSince1970
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: envelope) else { return }

        // On the device that initiated the BLE connection, send via GATT write.
        if let peer = connectedPeripheral, let characteristic = remoteChatCharacteristic {
            let maxLength = max(20, peer.maximumWriteValueLength(for: .withResponse))
            guard data.count <= maxLength else {
                status = "Message is too large for one BLE packet. Keep it shorter."
                return
            }
            peer.writeValue(data, for: characteristic, type: .withResponse)
            messages.append(ChatMessage(text: text, fromMe: true, sender: "Me", time: Date()))
            draft = ""
            return
        }

        // On the device accepting the connection, send back through GATT notification.
        guard !subscribedCentrals.isEmpty, let characteristic = chatCharacteristic else {
            status = "No nearby FREQUENCY connection yet. Keep both apps open and close together."
            return
        }
        guard data.count <= 180 else {
            status = "Message is too large for this BLE prototype. Keep it under 180 bytes."
            return
        }
        if peripheralManager.updateValue(data, for: characteristic, onSubscribedCentrals: nil) {
            messages.append(ChatMessage(text: text, fromMe: true, sender: "Me", time: Date()))
            draft = ""
        } else {
            status = "Bluetooth is busy. Try sending again."
        }
    }
}

extension BluetoothRadio: CBPeripheralManagerDelegate {
    func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        if peripheral.state == .poweredOn {
            publishServiceIfReady()
            startAdvertising()
        } else {
            isAdvertising = false
            switch peripheral.state {
            case .poweredOff: status = "Bluetooth is off. Turn Bluetooth on in Control Center."
            case .unauthorized: status = "Bluetooth permission is not allowed. Check Settings."
            case .unsupported: status = "This iPhone does not support BLE peripheral mode."
            case .resetting: status = "Bluetooth is resetting…"
            default: status = "Waiting for Bluetooth…"
            }
        }
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didAdd service: CBService, error: Error?) {
        if let error {
            status = "Could not publish Bluetooth service: \(error.localizedDescription)"
            didPublishService = false
            return
        }
        startAdvertising()
    }

    func peripheralManagerDidStartAdvertising(_ peripheral: CBPeripheralManager, error: Error?) {
        if let error {
            status = "Bluetooth advertising failed: \(error.localizedDescription)"
            isAdvertising = false
            return
        }
        isAdvertising = true
        updateStatus()
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral, didSubscribeTo characteristic: CBCharacteristic) {
        subscribedCentrals[central.identifier] = central
        connectedPeerName = "Nearby iPhone"
        updateStatus()
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral, didUnsubscribeFrom characteristic: CBCharacteristic) {
        subscribedCentrals.removeValue(forKey: central.identifier)
        if subscribedCentrals.isEmpty { connectedPeerName = nil }
        updateStatus()
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveWrite requests: [CBATTRequest]) {
        for request in requests {
            guard request.characteristic.uuid == Self.chatUUID, let data = request.value else {
                peripheral.respond(to: request, withResult: .requestNotSupported)
                continue
            }
            receive(data)
            peripheral.respond(to: request, withResult: .success)
        }
    }
}

extension BluetoothRadio: CBCentralManagerDelegate, CBPeripheralDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state == .poweredOn {
            startScanningIfReady()
            publishServiceIfReady()
            startAdvertising()
        } else if central.state == .poweredOff {
            isScanning = false
            status = "Bluetooth is off. Turn Bluetooth on in Control Center."
        } else if central.state == .unauthorized {
            status = "Bluetooth permission is not allowed. Check Settings."
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String: Any], rssi RSSI: NSNumber) {
        guard connectedPeripheral == nil else { return }
        let advertisedName = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? peripheral.name ?? ""
        guard advertisedName.hasPrefix("FREQ-") else { return }
        let peerID = String(advertisedName.dropFirst(5)).lowercased()
        // Deterministic tie-break: only the lexicographically smaller ID initiates.
        // Both phones advertise and scan, but this prevents crossed duplicate connections.
        guard !peerID.isEmpty, localID < peerID else { return }
        central.stopScan()
        isScanning = false
        connectedPeripheral = peripheral
        connectedPeerName = "Nearby FREQUENCY user"
        peripheral.delegate = self
        central.connect(peripheral, options: nil)
        updateStatus()
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        connectedPeripheral = peripheral
        peripheral.discoverServices([Self.serviceUUID])
        connectedPeerName = "Nearby FREQUENCY user"
        updateStatus()
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        connectedPeripheral = nil
        remoteChatCharacteristic = nil
        connectedPeerName = nil
        startScanningIfReady()
        status = "Connection failed. Searching again…"
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        connectedPeripheral = nil
        remoteChatCharacteristic = nil
        connectedPeerName = nil
        startScanningIfReady()
        updateStatus()
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard error == nil, let service = peripheral.services?.first(where: { $0.uuid == Self.serviceUUID }) else { return }
        peripheral.discoverCharacteristics([Self.chatUUID], for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard error == nil, let characteristic = service.characteristics?.first(where: { $0.uuid == Self.chatUUID }) else { return }
        remoteChatCharacteristic = characteristic
        peripheral.setNotifyValue(true, for: characteristic)
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        if let error {
            status = "Could not subscribe to messages: \(error.localizedDescription)"
            return
        }
        connectedPeerName = "Nearby FREQUENCY user"
        updateStatus()
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard error == nil, characteristic.uuid == Self.chatUUID, let data = characteristic.value else { return }
        receive(data)
    }
}

struct ChatMessage: Identifiable {
    let id = UUID()
    let text: String
    let fromMe: Bool
    let sender: String
    let time: Date
}
