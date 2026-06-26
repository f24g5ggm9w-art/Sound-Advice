import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct SyncView: View {
    @EnvironmentObject var syncState: SyncState
    @EnvironmentObject var engineRunner: EngineRunner
    @State private var referenceURL: URL?
    @State private var targetURL: URL?

    private var canSync: Bool {
        referenceURL != nil && targetURL != nil && !syncState.isSyncing
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                HStack(spacing: 16) {
                    TrackPickerZone(title: "Reference Track",
                                    subtitle: "The timeline to sync onto",
                                    url: $referenceURL)
                    TrackPickerZone(title: "Target Track",
                                    subtitle: "The track that gets time-aligned",
                                    url: $targetURL)
                }

                BarButton(syncState.isSyncing ? "Syncing..." : "Sync Tracks",
                          icon: "arrow.triangle.2.circlepath", accent: true) {
                    startSync()
                }
                .disabled(!canSync)
                .opacity(canSync ? 1 : 0.4)

                if syncState.isSyncing {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(syncState.statusMessage)
                            .font(.caption).foregroundColor(.secondary)
                    }
                }

                if let error = syncState.errorMessage {
                    Text(error)
                        .font(.caption).foregroundColor(.red)
                        .padding(8)
                        .background(Color.red.opacity(0.1))
                        .cornerRadius(6)
                }

                if let result = syncState.result {
                    SyncResultView(result: result)
                }

                Spacer(minLength: 0)
            }
            .padding(20)
        }
    }

    private func startSync() {
        guard let ref = referenceURL, let tgt = targetURL else { return }
        syncState.reset()
        syncState.isSyncing = true
        engineRunner.sync(
            referencePath: ref.path,
            targetPath: tgt.path,
            onEvent: { event, data in handleSyncEvent(event: event, data: data) },
            onComplete: {
                syncState.isSyncing = false
            },
            onError: { message in
                syncState.errorMessage = message
                syncState.isSyncing = false
            }
        )
    }

    private func handleSyncEvent(event: String, data: Data) {
        let decoder = JSONDecoder()
        switch event {
        case "sync_result":
            do {
                syncState.result = try decoder.decode(SyncResult.self, from: data)
            } catch {
                print("[Decode Error] sync_result: \(error)")
            }
        case "status":
            struct StatusPayload: Decodable { let message: String }
            if let payload = try? decoder.decode(StatusPayload.self, from: data) {
                syncState.statusMessage = payload.message
            }
        case "error":
            struct ErrorPayload: Decodable { let message: String }
            if let payload = try? decoder.decode(ErrorPayload.self, from: data) {
                syncState.errorMessage = payload.message
            }
        default:
            break
        }
    }
}

struct TrackPickerZone: View {
    let title: String
    let subtitle: String
    @Binding var url: URL?
    @State private var isTargeted = false

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: url == nil ? "waveform.badge.plus" : "checkmark.circle.fill")
                .font(.system(size: 28))
                .foregroundColor(url == nil ? .secondary : .green)
            Text(title).font(.subheadline).fontWeight(.semibold)
            Text(url?.lastPathComponent ?? subtitle)
                .font(.caption).foregroundColor(.secondary)
                .lineLimit(1).truncationMode(.middle)
        }
        .frame(maxWidth: .infinity, minHeight: 120)
        .padding(12)
        .background(isTargeted ? Color.blue.opacity(0.15) : Color(white: 0.16))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(isTargeted ? Color.blue : Color.clear, lineWidth: 2)
        )
        .cornerRadius(8)
        .onDrop(of: ["public.file-url"], isTargeted: $isTargeted) { providers in
            providers.first?.loadItem(forTypeIdentifier: "public.file-url") { item, _ in
                guard let data = item as? Data,
                      let droppedURL = URL(dataRepresentation: data, relativeTo: nil) else { return }
                DispatchQueue.main.async { url = droppedURL }
            }
            return true
        }
        .onTapGesture {
            let panel = NSOpenPanel()
            panel.allowsMultipleSelection = false
            panel.canChooseDirectories = false
            panel.canChooseFiles = true
            panel.allowedContentTypes = [.audio]
            if panel.runModal() == .OK {
                url = panel.url
            }
        }
    }
}

struct SyncResultView: View {
    let result: SyncResult

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                StatCell(label: "MEAN DRIFT", value: "\(Int(result.stats.mean_offset_ms))ms")
                StatCell(label: "MAX DRIFT", value: "\(Int(result.stats.max_offset_ms))ms",
                         alert: result.stats.max_offset_ms > 60)
                StatCell(label: "CONFIDENCE", value: "\(Int(result.match_confidence))%",
                         alert: result.match_confidence < 60)
            }

            DriftChartView(driftCurve: result.drift_curve, referenceDuration: result.reference.duration)

            VStack(alignment: .leading, spacing: 6) {
                Label("NOTES", systemImage: "lightbulb")
                    .font(.caption).fontWeight(.bold).foregroundColor(.secondary)
                ForEach(Array(result.notes.enumerated()), id: \.offset) { _, note in
                    Text("• \(note)").font(.caption).foregroundColor(.primary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Color(white: 0.16))
            .cornerRadius(8)

            HStack {
                Text(result.synced_file_path)
                    .font(.caption2).foregroundColor(.secondary)
                    .lineLimit(1).truncationMode(.middle)
                Spacer()
                BarButton("Show in Finder", icon: "folder") {
                    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: result.synced_file_path)])
                }
            }
        }
    }
}
