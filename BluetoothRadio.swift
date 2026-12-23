import Foundation
import CoreBluetooth
import SwiftUI

@MainActor
final class BluetoothRadio: NSObject, ObservableObject, CBPeripheralManagerDelegate {
    // Keep these UUIDs identical to windows/frequency.py
    static let serviceUUID = CBUUID(string: "7B6E0001-7A4B-4D31-9A2C-5E7F4B110001")
    static let chatUUID    = CBUUID(string: "7B6E0002-7A4B-4D31-9A2C-5E7F4B110001")

    @Published var status = "Starting Bluetooth…"
    @Published var isAdvertising = false
    @Published var messages: [ChatMessage] = []
    @Published var draft = ""
    @Published var connectedCentral = false

    private var manager: CBPeripheralManager!
    private var chatCharacteristic: CBMutableCharacteristic?
    private let deviceName = "FREQUENCY-iPhone"

    override init() {
        super.init()
        manager = CBPeripheralManager(delegate: self, queue: nil)
    }

    func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        switch peripheral.state {
        case .poweredOn: publishService()
        case .poweredOff: status = "Bluetooth is off. Turn it on in Control Center or Settings."; isAdvertising = false
        case .unauthorized: status = "Bluetooth permission denied. Enable it in Settings."; isAdvertising = false
        case .unsupported: status = "This device does not support the required Bluetooth mode."
        case .resetting: status = "Bluetooth is resetting…"
        case .unknown: status = "Waiting for Bluetooth…"
        @unknown default: status = "Bluetooth unavailable."
        }
    }

    private func publishService() {
        manager.removeAllServices()
        let characteristic = CBMutableCharacteristic(
            type: Self.chatUUID,
            properties: [.write, .writeWithoutResponse, .notify],
            value: nil,
            permissions: [.writeable]
        )
        chatCharacteristic = characteristic
        let service = CBMutableService(type: Self.serviceUUID, primary: true)
        service.characteristics = [characteristic]
        manager.add(service)
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didAdd service: CBService, error: Error?) {
        if let error { status = "Could not create Bluetooth service: \(error.localizedDescription)"; return }
        manager.startAdvertising([CBAdvertisementDataServiceUUIDsKey: [Self.serviceUUID], CBAdvertisementDataLocalNameKey: deviceName])
    }

    func peripheralManagerDidStartAdvertising(_ peripheral: CBPeripheralManager, error: Error?) {
        if let error { status = "Advertising failed: \(error.localizedDescription)"; isAdvertising = false; return }
        status = "Bluetooth ready · visible to nearby FREQUENCY clients"
        isAdvertising = true
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral, didSubscribeTo characteristic: CBCharacteristic) {
        connectedCentral = true
        status = "Connected to a nearby device"
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral, didUnsubscribeFrom characteristic: CBCharacteristic) {
        connectedCentral = false
        status = "Advertising · waiting for a device"
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveWrite requests: [CBATTRequest]) {
        for request in requests {
            guard request.characteristic.uuid == Self.chatUUID, let data = request.value else { continue }
            if let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let text = object["text"] as? String, !text.isEmpty {
                let clean = String(text.prefix(500))
                messages.append(ChatMessage(text: clean, fromMe: false, time: Date()))
                let reply: [String: Any] = ["type": "ack", "text": "Received by iPhone", "id": object["id"] as? String ?? ""]
                if let response = try? JSONSerialization.data(withJSONObject: reply), let characteristic = chatCharacteristic {
                    _ = manager.updateValue(response, for: characteristic, onSubscribedCentrals: nil)
                }
            }
            peripheral.respond(to: request, withResult: .success)
        }
    }

    func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        // This sends an iPhone-originated notification to subscribed laptop clients.
        let object: [String: Any] = ["type": "message", "text": String(text.prefix(500)), "id": UUID().uuidString]
        guard let data = try? JSONSerialization.data(withJSONObject: object), let characteristic = chatCharacteristic else { return }
        if manager.updateValue(data, for: characteristic, onSubscribedCentrals: nil) {
            messages.append(ChatMessage(text: text, fromMe: true, time: Date()))
            draft = ""
        } else {
            status = "Bluetooth send queue is busy. Try again."
        }
    }
}

struct ChatMessage: Identifiable {
    let id = UUID()
    let text: String
    let fromMe: Bool
    let time: Date
}
