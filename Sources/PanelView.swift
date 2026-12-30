import SwiftUI

struct PanelView: View {
    @ObservedObject var model: AbuzzModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            row("Keep speakers awake", detail: status, isOn: $model.isOn).font(.headline)

            if let message = model.message {
                Text(message).font(.callout).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Picker("Speakers", selection: $model.chosen) {
                    if model.chosen.isEmpty { Text("Choose…").tag("") }
                    ForEach(model.speakers) { Text($0.name).tag($0.uid) }
                    if !model.chosen.isEmpty, !model.speakers.contains(where: { $0.uid == model.chosen }) {
                        Text("\(model.chosenName) (not connected)").tag(model.chosen)
                    }
                }
                caption("The tone plays only while these are your Mac's sound output.")
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Slider(value: Binding(get: { model.level }, set: { model.level = $0.rounded() }), in: Tone.levelRange) {
                        Text("Tone level")
                    } minimumValueLabel: {
                        Image(systemName: "speaker.wave.1")
                    } maximumValueLabel: {
                        Image(systemName: "speaker.wave.3")
                    }
                    .labelsHidden()
                    Text("\(Int(model.level)) dB").font(.caption).monospacedDigit().foregroundStyle(.secondary)
                        .frame(width: 42, alignment: .trailing)
                }
                .help("Tone level")
                caption("Use the lowest level that keeps your speakers on.")
            }

            Divider()

            row("Open at login", isOn: Binding(get: { model.opensAtLogin }, set: model.setOpensAtLogin))

            Divider()

            HStack {
                Text("Click the speaker to switch. Right-click for this panel.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
        }
        .padding(16)
        .frame(width: 320)
    }

    private var status: String {
        switch model.state {
        case .off: "Off, speakers sleep normally"
        case .needsSpeaker: "Choose your speakers to start"
        case .asleep: "Paused while the Mac sleeps"
        case .disconnected: "Waiting for \(model.chosenName) to connect"
        case .otherOutput: "Waiting, sound is going to \(model.current?.name ?? "another output")"
        case .play: model.isPlaying ? "On, playing to \(model.chosenName)" : "Can't play to \(model.chosenName)"
        }
    }

    private func caption(_ text: String) -> some View {
        Text(text).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }

    private func row(_ title: String, detail: String? = nil, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let detail { caption(detail) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
    }
}
