import SwiftUI

@main
struct FrequencyApp: App {
    @StateObject private var radio = BluetoothRadio()
    var body: some Scene {
        WindowGroup { ContentView().environmentObject(radio) }
    }
}
