import AppKit
import IOBluetooth

protocol InputLink {
    func connected(_ address: String) -> Bool
    func connect(_ address: String) -> Bool
    func release(_ address: String) -> Bool
    func cancel()
}

final class BluetoothLink: NSObject, InputLink, IOBluetoothDevicePairDelegate {
    private var pairing: IOBluetoothDevicePair?
    private var opening: IOBluetoothDevice?
    private var started: TimeInterval = 0
    private var prompt: NSAlert?

    func connected(_ address: String) -> Bool {
        guard let device = IOBluetoothDevice(addressString: address) else { return false }
        return device.isPaired() && device.isConnected()
    }

    func connect(_ address: String) -> Bool {
        let now = ProcessInfo.processInfo.systemUptime
        if now - started > 12 && prompt == nil { cancel() }
        guard pairing == nil, opening == nil, let device = IOBluetoothDevice(addressString: address) else { return false }
        started = now
        if device.isPaired() {
            opening = device
            if device.openConnection(self, withPageTimeout: 4800, authenticationRequired: true) != kIOReturnSuccess {
                opening = nil
            }
        } else if let pair = IOBluetoothDevicePair(device: device) {
            pairing = pair
            pair.delegate = self
            if pair.start() != kIOReturnSuccess { cancel() }
        }
        return true
    }

    func release(_ address: String) -> Bool {
        guard let device = IOBluetoothDevice(addressString: address) else { return false }
        if device.isPaired() {
            let remove = NSSelectorFromString("remove")
            guard device.responds(to: remove) else { return false }
            device.perform(remove)
        }
        if device.isConnected() { _ = device.closeConnection() }
        return true
    }

    func cancel() {
        let active = pairing
        pairing = nil
        opening = nil
        active?.delegate = nil
        active?.stop()
        dismissPrompt()
    }

    @objc func connectionComplete(_ device: IOBluetoothDevice, status: IOReturn) {
        guard device === opening else { return }
        opening = nil
        if status == kBluetoothHCIErrorAuthenticationFailure || status == kBluetoothHCIErrorKeyMissing,
           let address = device.addressString {
            _ = release(address)
        }
    }

    func devicePairingFinished(_ sender: Any!, error: IOReturn) {
        guard sender as? IOBluetoothDevicePair === pairing else { return }
        pairing = nil
        dismissPrompt()
    }

    func devicePairingUserPasskeyNotification(_ sender: Any!, passkey: BluetoothPasskey) {
        guard sender as? IOBluetoothDevicePair === pairing else { return }
        showCode(passkey, confirmation: false)
    }

    func devicePairingUserConfirmationRequest(_ sender: Any!, numericValue: BluetoothNumericValue) {
        guard sender as? IOBluetoothDevicePair === pairing else { return }
        showCode(numericValue, confirmation: true)
    }

    private func showCode(_ code: UInt32, confirmation: Bool) {
        guard let pair = pairing else { return }
        let alert = NSAlert()
        alert.messageText = String(format: "Bluetooth pairing code %06u", code)
        alert.informativeText = confirmation ? "Confirm only if this matches the code on your device."
                                             : "Type this code on the Magic Keyboard and press Return."
        if confirmation { alert.addButton(withTitle: "Pair") }
        alert.addButton(withTitle: "Cancel")
        prompt = alert
        let result = alert.runModal()
        prompt = nil
        guard pair === pairing else { return }
        if confirmation { pair.replyUserConfirmation(result == .alertFirstButtonReturn) }
        else { cancel() }
    }

    private func dismissPrompt() {
        if let prompt, NSApp.modalWindow === prompt.window { NSApp.abortModal() }
    }
}
