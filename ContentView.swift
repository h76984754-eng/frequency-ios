
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var radio: BluetoothRadio
    @FocusState private var composerFocused: Bool

    var body: some View {
        ZStack {
            Color(red: 0.035, green: 0.045, blue: 0.04)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                header
                statusPanel

                HStack {
                    Text("LOCAL CHAT")
                        .font(.caption.bold())
                        .tracking(1.5)
                        .foregroundStyle(.gray)

                    Spacer()

                    Text("NO INTERNET")
                        .font(.caption2.bold())
                        .foregroundStyle(.green)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 13)

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            if radio.messages.isEmpty {
                                VStack(spacing: 10) {
                                    Image(systemName: "antenna.radiowaves.left.and.right")
                                        .font(.system(size: 42))
                                        .foregroundStyle(Color.green.opacity(0.8))

                                    Text("Looking for nearby FREQUENCY users")
                                        .foregroundStyle(.white.opacity(0.8))
                                        .font(.subheadline)

                                    Text("Keep FREQUENCY open on both iPhones, with Bluetooth enabled. No laptop or internet is needed.")
                                        .foregroundStyle(.gray)
                                        .font(.caption)
                                        .multilineTextAlignment(.center)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.top, 64)
                                .padding(.horizontal, 28)
                            }

                            ForEach(radio.messages) { message in
                                HStack {
                                    if message.fromMe {
                                        Spacer(minLength: 48)
                                    }

                                    VStack(
                                        alignment: message.fromMe ? .trailing : .leading,
                                        spacing: 4
                                    ) {
                                        if !message.fromMe {
                                            Text(message.sender)
                                                .font(.caption2)
                                                .foregroundStyle(.green.opacity(0.9))
                                        }

                                        Text(message.text)
                                            .font(.body)
                                            .foregroundColor(.white)
                                            .textSelection(.enabled)
                                            .padding(12)
                                            .background(
                                                message.fromMe
                                                ? Color(red: 0.20, green: 0.38, blue: 0.20)
                                                : Color.white.opacity(0.12)
                                            )
                                            .clipShape(
                                                RoundedRectangle(cornerRadius: 14)
                                            )
                                    }

                                    if !message.fromMe {
                                        Spacer(minLength: 48)
                                    }
                                }
                                .id(message.id)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.bottom, 12)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .scrollDismissesKeyboard(.interactively)
                    .onChange(of: radio.messages.count) { _ in
                        if let last = radio.messages.last {
                            withAnimation {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        // Composer is attached to the entire screen, not the chat.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            composer
        }
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "dot.radiowaves.left.and.right")
                .font(.title2)
                .foregroundStyle(Color.green)

            VStack(alignment: .leading, spacing: 2) {
                Text("FREQUENCY")
                    .font(.headline)
                    .tracking(2)
                    .foregroundStyle(.white)

                Text("OFFLINE RADIO · BLUETOOTH LE")
                    .font(.system(size: 9, weight: .semibold))
                    .tracking(1.2)
                    .foregroundStyle(.gray)
            }

            Spacer()

            Circle()
                .fill(radio.isAdvertising ? Color.green : Color.orange)
                .frame(width: 9, height: 9)

            Text(radio.isAdvertising ? "ON AIR" : "STARTING")
                .font(.caption2.bold())
                .foregroundStyle(radio.isAdvertising ? .green : .orange)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private var statusPanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(radio.status)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.9))

            Text("Both phones advertise and search. One automatically connects; no laptop is required.")
                .font(.caption2)
                .foregroundStyle(.gray)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.white.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 14)
    }

    private var composer: some View {
        VStack(spacing: 5) {
            if composerFocused {
                HStack {
                    Spacer()

                    Button {
                        composerFocused = false
                    } label: {
                        Label(
                            "Done",
                            systemImage: "keyboard.chevron.compact.down"
                        )
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.green)
                    }
                }
                .padding(.horizontal, 14)
            }

            HStack(alignment: .bottom, spacing: 9) {
                TextField(
                    "Type a message…",
                    text: $radio.draft,
                    axis: .vertical
                )
                .font(.body)
                .foregroundColor(.white)
                .tint(.green)
                .lineLimit(1...4)
                .textInputAutocapitalization(.sentences)
                .autocorrectionDisabled(false)
                .submitLabel(.send)
                .focused($composerFocused)
                .onSubmit {
                    sendMessage()
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 11)
                .background(Color.white.opacity(0.13))
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                )

                Button {
                    sendMessage()
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.headline.bold())
                        .foregroundColor(.black)
                        .frame(width: 48, height: 48)
                        .background(Color.green)
                        .clipShape(Circle())
                }
                .accessibilityLabel("Send message")
                .disabled(
                    radio.draft.trimmingCharacters(
                        in: .whitespacesAndNewlines
                    ).isEmpty
                )
                .opacity(
                    radio.draft.trimmingCharacters(
                        in: .whitespacesAndNewlines
                    ).isEmpty ? 0.55 : 1
                )
            }
            .padding(.horizontal, 12)
        }
        .padding(.top, 10)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial)
    }

    private func sendMessage() {
        guard !radio.draft.trimmingCharacters(
            in: .whitespacesAndNewlines
        ).isEmpty else {
            return
        }

        radio.send()
    }
}
