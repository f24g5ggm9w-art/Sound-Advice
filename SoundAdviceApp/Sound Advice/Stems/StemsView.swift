import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct StemsView: View {
    @EnvironmentObject var stemsState: StemsState
    @EnvironmentObject var engineRunner: EngineRunner
    @State private var inputURL: URL?

    private var canRun: Bool {
        inputURL != nil && !stemsState.isRunning
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                TrackPickerZone(
                    title: "Audio File",
                    subtitle: "WAV · AIFF · MP3 · AAC · FLAC — any format Demucs can load",
                    url: $inputURL
                )

                BarButton(
                    stemsState.isRunning ? "Processing…" : "Separate Stems & Convert to MIDI",
                    icon: "waveform.and.magnifyingglass",
                    accent: true
                ) {
                    startStems()
                }
                .disabled(!canRun)
                .opacity(canRun ? 1 : 0.4)

                if stemsState.isRunning {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(stemsState.statusMessage)
                            .font(.caption).foregroundColor(.secondary)
                    }
                }

                if let error = stemsState.errorMessage {
                    Text(error)
                        .font(.caption).foregroundColor(.red)
                        .padding(8)
                        .background(Color.red.opacity(0.1))
                        .cornerRadius(6)
                }

                if let result = stemsState.result {
                    StemsResultView(result: result)
                }

                Spacer(minLength: 0)
            }
            .padding(20)
        }
    }

    private func startStems() {
        guard let url = inputURL else { return }
        stemsState.reset()
        stemsState.isRunning = true
        engineRunner.stems(
            inputPath: url.path,
            onEvent:   { event, data in handleStemsEvent(event: event, data: data) },
            onComplete: { stemsState.isRunning = false },
            onError:   { message in
                stemsState.errorMessage = message
                stemsState.isRunning = false
            }
        )
    }

    private func handleStemsEvent(event: String, data: Data) {
        let decoder = JSONDecoder()
        switch event {
        case "stems_result":
            do {
                stemsState.result = try decoder.decode(StemsResult.self, from: data)
            } catch {
                print("[Decode Error] stems_result: \(error)")
            }
        case "status":
            struct StatusPayload: Decodable { let message: String }
            if let payload = try? decoder.decode(StatusPayload.self, from: data) {
                stemsState.statusMessage = payload.message
            }
        case "error":
            struct ErrorPayload: Decodable { let message: String }
            if let payload = try? decoder.decode(ErrorPayload.self, from: data) {
                stemsState.errorMessage = payload.message
            }
        default:
            break
        }
    }
}

// MARK: - Result view

struct StemsResultView: View {
    let result: StemsResult

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Output Folder", systemImage: "folder.fill")
                    .font(.caption).fontWeight(.bold).foregroundColor(.secondary)
                Spacer()
                BarButton("Open Folder", icon: "folder") {
                    NSWorkspace.shared.open(URL(fileURLWithPath: result.output_dir))
                }
            }

            Text(result.output_dir)
                .font(.caption2).foregroundColor(.secondary)
                .lineLimit(1).truncationMode(.middle)

            Divider()

            ForEach(result.stems, id: \.name) { stem in
                StemRowView(stem: stem)
                if stem.name != result.stems.last?.name {
                    Divider().opacity(0.4)
                }
            }
        }
        .padding(12)
        .background(Color(white: 0.16))
        .cornerRadius(8)
    }
}

// MARK: - Per-stem row

struct StemRowView: View {
    let stem: StemInfo

    private var stemIcon: String {
        switch stem.name {
        case "vocals": return "mic.fill"
        case "drums":  return "waveform.path.ecg"
        case "bass":   return "waveform"
        case "other":  return "music.note"
        default:       return "waveform"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: stemIcon)
                    .font(.system(size: 13))
                    .foregroundColor(.accentColor)
                    .frame(width: 18)

                Text(stem.name.capitalized)
                    .font(.subheadline).fontWeight(.semibold)

                Spacer()

                HStack(spacing: 8) {
                    BarButton("WAV", icon: "waveform") {
                        NSWorkspace.shared.activateFileViewerSelecting(
                            [URL(fileURLWithPath: stem.wav_path)]
                        )
                    }
                    if let midi = stem.midi_path {
                        BarButton("MIDI", icon: "music.note.list") {
                            NSWorkspace.shared.activateFileViewerSelecting(
                                [URL(fileURLWithPath: midi)]
                            )
                        }
                    }
                }
            }

            if let note = stem.midi_note {
                Text(note)
                    .font(.caption2)
                    .foregroundColor(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 2)
    }
}
