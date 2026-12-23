import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var radio: BluetoothRadio
    var body: some View {
        ZStack {
            Color(red: 0.035, green: 0.045, blue: 0.04).ignoresSafeArea()
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: "dot.radiowaves.left.and.right").font(.title2).foregroundStyle(Color.green)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("FREQUENCY").font(.headline).tracking(2).foregroundStyle(.white)
                        Text("OFFLINE RADIO · BLE").font(.system(size: 9, weight: .semibold)).tracking(1.5).foregroundStyle(.gray)
                    }
                    Spacer()
                    Circle().fill(radio.isAdvertising ? Color.green : Color.orange).frame(width: 9, height: 9)
                    Text(radio.isAdvertising ? "ON AIR" : "WAITING").font(.caption2.bold()).foregroundStyle(radio.isAdvertising ? .green : .orange)
                }.padding()
                VStack(alignment: .leading, spacing: 6) {
                    Text(radio.status).font(.caption).foregroundStyle(.white.opacity(0.75))
                    Text(radio.connectedCentral ? "A laptop or nearby device is subscribed." : "Keep this screen open while connecting from Windows.")
                        .font(.caption2).foregroundStyle(.gray)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(12).background(Color.white.opacity(0.06)).clipShape(RoundedRectangle(cornerRadius: 12)).padding(.horizontal)
                HStack { Text("LOCAL CHAT").font(.caption.bold()).tracking(1.5).foregroundStyle(.gray); Spacer(); Text("NO INTERNET").font(.caption2.bold()).foregroundStyle(.green) }.padding()
                ScrollView {
                    LazyVStack(spacing: 10) {
                        if radio.messages.isEmpty {
                            VStack(spacing: 10) {
                                Image(systemName: "antenna.radiowaves.left.and.right").font(.system(size: 42)).foregroundStyle(Color.green.opacity(0.8))
                                Text("Waiting for your first message").foregroundStyle(.gray).font(.subheadline)
                                Text("Run the Windows companion and connect to FREQUENCY-iPhone.").foregroundStyle(.gray.opacity(0.8)).font(.caption).multilineTextAlignment(.center)
                            }.padding(.top, 70)
                        }
                        ForEach(radio.messages) { message in
                            HStack {
                                if message.fromMe { Spacer(minLength: 45) }
                                Text(message.text).font(.body).foregroundStyle(.white).padding(12)
                                    .background(message.fromMe ? Color(red: 0.20, green: 0.38, blue: 0.20) : Color.white.opacity(0.10))
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                                if !message.fromMe { Spacer(minLength: 45) }
                            }
                        }
                    }.padding(.horizontal)
                }
                HStack(spacing: 8) {
                    TextField("Message over Bluetooth…", text: $radio.draft, axis: .vertical).lineLimit(1...4).padding(11).background(Color.white.opacity(0.09)).clipShape(RoundedRectangle(cornerRadius: 12)).foregroundStyle(.white)
                    Button(action: radio.send) { Image(systemName: "arrow.up").font(.headline).foregroundStyle(.black).frame(width: 42, height: 42).background(Color.green).clipShape(Circle()) }
                }.padding()
            }
        }.preferredColorScheme(.dark)
    }
}
