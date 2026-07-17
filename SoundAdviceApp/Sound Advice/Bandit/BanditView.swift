import SwiftUI
import Combine
import AppKit
import UniformTypeIdentifiers

class BanditViewModel: ObservableObject {
    @Published var dialoguePath:        URL? = nil
    @Published var midiPath:            URL? = nil
    @Published var referencePath:       URL? = nil
    @Published var outputPath:          URL? = nil
    @Published var editSourcePath:      URL? = nil
    @Published var editReplacementPath: URL? = nil
    @Published var segmentStart: Double = 0.0
    @Published var segmentEnd:   Double = 1.0
    @Published var activeStage: BanditStage = .callTake
    @Published var isRunning:    Bool   = false
    @Published var progress:     Double = 0.0
    @Published var stageName:    String = ""
    @Published var statusMessage:String = ""
    @Published var isError:      Bool   = false
    @Published var voicecraftURLs: [VCSpace] = []
    private var engineProcess: Process?

    enum BanditStage: String, CaseIterable {
        case prepPerformer = "Prep the Performer"
        case callTake      = "Call it a Take"
        case pickUpTake    = "Pick Up the Take"
    }

    struct VCSpace: Identifiable {
        let id = UUID()
        let name: String
        let url:  String
        let note: String
    }

    var venvPython: String {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Claude/Projects/A/V Workflows/engine/.venv-bandit/bin/python3").path
    }
    var engineDir: String {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Claude/Projects/A/V Workflows/engine").path
    }

    func callTake() {
        guard let d = dialoguePath, let m = midiPath, let r = referencePath else {
            setStatus("Cast your performer, set the score, and set the stage first.", error: true); return
        }
        let out = d.deletingLastPathComponent()
            .appendingPathComponent(d.deletingPathExtension().lastPathComponent + "_bandit.wav")
        outputPath = out
        runEngine(script: engineDir + "/bandit.py",
                  args: ["--dialogue", d.path, "--midi", m.path, "--reference", r.path, "--output", out.path])
    }

    func isolateSegment() {
        guard let s = editSourcePath else { setStatus("Load a source file first.", error: true); return }
        let out = s.deletingLastPathComponent()
            .appendingPathComponent("segment_" + String(Int(segmentStart)) + "s_" + String(Int(segmentEnd)) + "s.wav")
        runEngine(script: engineDir + "/bandit_edit.py",
                  args: ["isolate", "--input", s.path, "--start", String(segmentStart),
                         "--end", String(segmentEnd), "--output", out.path])
    }

    func spliceReplacement() {
        guard let s = editSourcePath, let rep = editReplacementPath else {
            setStatus("Load both the original and the replacement clip.", error: true); return
        }
        let out = s.deletingLastPathComponent()
            .appendingPathComponent(s.deletingPathExtension().lastPathComponent + "_spliced.wav")
        runEngine(script: engineDir + "/bandit_edit.py",
                  args: ["splice", "--original", s.path, "--replacement", rep.path,
                         "--start", String(segmentStart), "--end", String(segmentEnd), "--output", out.path])
    }

    func openInPraat() {
        guard let s = editSourcePath else { setStatus("Load a file first.", error: true); return }
        runEngine(script: engineDir + "/bandit_edit.py", args: ["praat", "--input", s.path])
    }

    func getVoiceCraftURLs() {
        runEngine(script: engineDir + "/bandit_edit.py", args: ["voicecraft"]) { [weak self] result in
            if let raw = result["spaces"] as? [[String: Any]] {
                self?.voicecraftURLs = raw.map {
                    VCSpace(name: $0["name"] as? String ?? "",
                            url:  $0["url"]  as? String ?? "",
                            note: $0["note"] as? String ?? "")
                }
            }
        }
    }

    func cancel() { engineProcess?.terminate(); isRunning = false; statusMessage = "Cancelled."; progress = 0 }
    func revealOutput() { guard let u = outputPath else { return }
        NSWorkspace.shared.selectFile(u.path, inFileViewerRootedAtPath: "") }
    func openURL(_ s: String) { guard let u = URL(string: s) else { return }; NSWorkspace.shared.open(u) }
    private func setStatus(_ m: String, error: Bool = false) { statusMessage = m; isError = error }

    private func runEngine(script: String, args: [String], onDone: (([String: Any]) -> Void)? = nil) {
        isRunning = true; progress = 0; stageName = "starting"
        isError = false; statusMessage = ""; voicecraftURLs = []
        let p = Process()
        p.executableURL = URL(fileURLWithPath: venvPython)
        p.arguments = [script] + args
        let pipe = Pipe()
        p.standardOutput = pipe; p.standardError = pipe
        pipe.fileHandleForReading.readabilityHandler = { [weak self] h in
            let d = h.availableData
            guard !d.isEmpty, let raw = String(data: d, encoding: .utf8) else { return }
            for line in raw.components(separatedBy: "\n") {
                let t = line.trimmingCharacters(in: .whitespaces)
                guard !t.isEmpty, let jd = t.data(using: .utf8),
                      let obj = try? JSONSerialization.jsonObject(with: jd) as? [String: Any]
                else { continue }
                DispatchQueue.main.async { self?.handleMsg(obj, onDone: onDone) }
            }
        }
        p.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async {
                self?.isRunning = false
                pipe.fileHandleForReading.readabilityHandler = nil
            }
        }
        engineProcess = p
        do { try p.run() } catch { isRunning = false
            setStatus("Engine error: " + error.localizedDescription, error: true) }
    }

    private func handleMsg(_ obj: [String: Any], onDone: (([String: Any]) -> Void)?) {
        switch obj["status"] as? String ?? "" {
        case "progress":
            stageName = obj["stage"] as? String ?? stageName
            if let n = obj["pct"] as? NSNumber { progress = n.doubleValue / 100.0 }
        case "done", "launched":
            progress = 1.0
            if let o = obj["output"] as? String {
                outputPath = URL(fileURLWithPath: o)
                statusMessage = "Take complete -> " + URL(fileURLWithPath: o).lastPathComponent
            } else if let m = obj["message"] as? String { statusMessage = m }
            if let raw = obj["spaces"] as? [[String: Any]] {
                voicecraftURLs = raw.map {
                    VCSpace(name: $0["name"] as? String ?? "",
                            url:  $0["url"]  as? String ?? "",
                            note: $0["note"] as? String ?? "")
                }
            }
            onDone?(obj)
        case "error": isError = true; statusMessage = obj["message"] as? String ?? "Unknown error"
        default: break
        }
    }
}

struct BanditView: View {
    @StateObject private var vm = BanditViewModel()
    var body: some View {
        VStack(spacing: 0) {
            BanditHeader()
            Picker("", selection: $vm.activeStage) {
                ForEach(BanditViewModel.BanditStage.allCases, id: \.self) { s in
                    Text(s.rawValue).tag(s)
                }
            }.pickerStyle(.segmented).padding(.horizontal, 24).padding(.vertical, 12)
            Divider().opacity(0.3)
            ScrollView {
                VStack(spacing: 28) {
                    switch vm.activeStage {
                    case .prepPerformer: PrepPerformerView(vm: vm)
                    case .callTake:      CallTakeView(vm: vm)
                    case .pickUpTake:    PickUpTakeView(vm: vm)
                    }
                }.padding(24)
            }
            Divider().opacity(0.3)
            BanditStatusBar(vm: vm)
        }
    }
}

struct BanditHeader: View {
    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8).fill(Color.accentColor.opacity(0.15)).frame(width: 36, height: 36)
                Text("\u{1F3AC}").font(.system(size: 20))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Band-It").font(.system(size: 18, weight: .semibold, design: .rounded))
                Text("Every voice has a performance in it.").font(.system(size: 11)).foregroundColor(.secondary)
            }
            Spacer()
        }.padding(.horizontal, 24).padding(.vertical, 14)
    }
}

struct PrepPerformerView: View {
    @ObservedObject var vm: BanditViewModel
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            BanditSectionLabel(icon: "person.fill", title: "Prep the Performer",
                               subtitle: "Fix pronunciation before rendering. Spoken: VoiceCraft. Sung: Praat.")
            BanditDropZone(label: "Source File", icon: "waveform", path: vm.editSourcePath) { vm.editSourcePath = $0 }
            GroupBox {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Choose your edit tool").font(.system(size: 12, weight: .medium)).foregroundColor(.secondary)
                    HStack(spacing: 12) {
                        BanditToolCard(icon: "text.bubble", title: "VoiceCraft",
                                       subtitle: "Spoken / rhythmic sections",
                                       warning: "Will not preserve melody on sung notes") { vm.getVoiceCraftURLs() }
                        BanditToolCard(icon: "waveform.path.ecg", title: "Praat",
                                       subtitle: "Sung sections",
                                       warning: "Opens Praat - save to reimport") { vm.openInPraat() }
                    }
                    if !vm.voicecraftURLs.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Open a VoiceCraft Space:").font(.system(size: 11)).foregroundColor(.secondary)
                            ForEach(vm.voicecraftURLs) { space in
                                Button { vm.openURL(space.url) } label: {
                                    HStack {
                                        Text(space.name).font(.system(size: 12))
                                        Spacer()
                                        Image(systemName: "arrow.up.right.square").font(.system(size: 10))
                                    }
                                }.buttonStyle(.plain).foregroundColor(.accentColor)
                            }
                        }
                    }
                }.padding(4)
            }
        }
    }
}

struct CallTakeView: View {
    @ObservedObject var vm: BanditViewModel
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            BanditSectionLabel(icon: "record.circle", title: "Call it a Take", subtitle: "Cast, score, stage - then call it.")
            VStack(spacing: 12) {
                BanditDropZone(label: "Cast your performer", icon: "person.wave.2",
                               hint: "Leia dialogue WAV", path: vm.dialoguePath) { vm.dialoguePath = $0 }
                BanditDropZone(label: "Set the score", icon: "music.note",
                               hint: "Melody MIDI file", path: vm.midiPath,
                               allowedTypes: ["mid","midi"]) { vm.midiPath = $0 }
                BanditDropZone(label: "Set the stage", icon: "guitars",
                               hint: "Reference vocal stem WAV", path: vm.referencePath) { vm.referencePath = $0 }
            }
            BanditReadinessRow(items: [
                BanditReadinessItem(label: "Performer", ready: vm.dialoguePath  != nil),
                BanditReadinessItem(label: "Score",     ready: vm.midiPath      != nil),
                BanditReadinessItem(label: "Stage",     ready: vm.referencePath != nil)
            ])
            if vm.isRunning {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(vm.stageName.capitalized).font(.system(size: 11)).foregroundColor(.secondary)
                        Spacer()
                        Text(String(Int(vm.progress * 100)) + "%")
                            .font(.system(size: 11, design: .monospaced)).foregroundColor(.secondary)
                    }
                    ProgressView(value: vm.progress).tint(.accentColor)
                }
            }
            HStack(spacing: 12) {
                Button { vm.callTake() } label: {
                    Label("Call it a Take", systemImage: "play.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).controlSize(.large)
                .disabled(vm.isRunning || vm.dialoguePath == nil || vm.midiPath == nil || vm.referencePath == nil)
                if vm.isRunning { Button("Cancel", action: vm.cancel).buttonStyle(.bordered).controlSize(.large) }
                if vm.outputPath != nil && !vm.isRunning {
                    Button { vm.revealOutput() } label: { Label("Show in Finder", systemImage: "folder") }
                        .buttonStyle(.bordered).controlSize(.large)
                }
            }
            if let out = vm.outputPath, !vm.isRunning {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill").foregroundColor(.green).font(.system(size: 12))
                    Text(out.lastPathComponent).font(.system(size: 11, design: .monospaced)).foregroundColor(.secondary)
                }
            }
            GroupBox {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "arrow.right.circle").foregroundColor(.accentColor).font(.system(size: 14))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Next: Dress the voice").font(.system(size: 12, weight: .medium))
                        Text("Run output through Replay or Applio/RVC for the Leia voice, then mix in Logic Pro.")
                            .font(.system(size: 11)).foregroundColor(.secondary)
                    }
                }.padding(4)
            }
        }
    }
}

struct PickUpTakeView: View {
    @ObservedObject var vm: BanditViewModel
    @State private var editMode: PickEditMode = .splice
    enum PickEditMode: String, CaseIterable {
        case splice   = "Word Splice"
        case praat    = "Praat Surgery"
        case reRecord = "Re-Record & Splice"
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            BanditSectionLabel(icon: "scissors", title: "Pick Up the Take",
                               subtitle: "Fix one word without touching the rest.")
            BanditDropZone(label: "Rendered output", icon: "waveform",
                           hint: "_bandit.wav from your last take", path: vm.editSourcePath) { vm.editSourcePath = $0 }
            Picker("Edit method", selection: $editMode) {
                ForEach(PickEditMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.segmented)
            switch editMode {
            case .splice:   SpliceEditView(vm: vm)
            case .praat:    PraatEditView(vm: vm)
            case .reRecord: ReRecordEditView(vm: vm)
            }
        }
    }
}

struct SpliceEditView: View {
    @ObservedObject var vm: BanditViewModel
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Mark the problem word, isolate it, fix it, splice it back.")
                .font(.system(size: 11)).foregroundColor(.secondary)
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Start (sec)").font(.system(size: 11)).foregroundColor(.secondary)
                    TextField("0.0", value: $vm.segmentStart, format: .number).textFieldStyle(.roundedBorder).frame(width: 80)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("End (sec)").font(.system(size: 11)).foregroundColor(.secondary)
                    TextField("1.0", value: $vm.segmentEnd, format: .number).textFieldStyle(.roundedBorder).frame(width: 80)
                }
                Spacer()
            }
            Button { vm.isolateSegment() } label: { Label("Isolate this segment", systemImage: "scissors") }
                .buttonStyle(.bordered).disabled(vm.editSourcePath == nil || vm.isRunning)
            Divider().opacity(0.3)
            Text("Drop fixed segment back in to splice:").font(.system(size: 11)).foregroundColor(.secondary)
            BanditDropZone(label: "Fixed clip", icon: "arrow.uturn.left",
                           hint: "Repaired word WAV", path: vm.editReplacementPath) { vm.editReplacementPath = $0 }
            Button { vm.spliceReplacement() } label: {
                Label("Splice it in", systemImage: "waveform.badge.magnifyingglass").frame(maxWidth: .infinity)
            }.buttonStyle(.borderedProminent)
             .disabled(vm.editSourcePath == nil || vm.editReplacementPath == nil || vm.isRunning)
        }
    }
}

struct PraatEditView: View {
    @ObservedObject var vm: BanditViewModel
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            GroupBox {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "info.circle").foregroundColor(.accentColor).font(.system(size: 13))
                    Text("Best for sung notes. Edit formants in Praat spectrogram. Save (Cmd+S) to reimport.")
                        .font(.system(size: 11)).foregroundColor(.secondary)
                }.padding(4)
            }
            Button { vm.openInPraat() } label: {
                Label("Open in Praat", systemImage: "waveform.path.ecg").frame(maxWidth: .infinity)
            }.buttonStyle(.borderedProminent).disabled(vm.editSourcePath == nil || vm.isRunning)
        }
    }
}

struct ReRecordEditView: View {
    @ObservedObject var vm: BanditViewModel
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Re-record the problem word. Band-It renders it through the same pipeline and splices it back.")
                .font(.system(size: 11)).foregroundColor(.secondary)
            BanditDropZone(label: "Re-recorded word", icon: "mic",
                           hint: "New dialogue WAV", path: vm.editReplacementPath) { vm.editReplacementPath = $0 }
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Start (sec)").font(.system(size: 11)).foregroundColor(.secondary)
                    TextField("0.0", value: $vm.segmentStart, format: .number).textFieldStyle(.roundedBorder).frame(width: 80)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("End (sec)").font(.system(size: 11)).foregroundColor(.secondary)
                    TextField("1.0", value: $vm.segmentEnd, format: .number).textFieldStyle(.roundedBorder).frame(width: 80)
                }
                Spacer()
            }
            Button { vm.spliceReplacement() } label: {
                Label("Render & splice", systemImage: "play.fill").frame(maxWidth: .infinity)
            }.buttonStyle(.borderedProminent)
             .disabled(vm.editSourcePath == nil || vm.editReplacementPath == nil || vm.isRunning)
        }
    }
}

struct BanditDropZone: View {
    let label: String; let icon: String
    var hint: String = "Drop WAV here or click to browse"
    var path: URL?
    var allowedTypes: [String] = ["wav","aiff","aif","flac","m4a","mp3"]
    let onDrop: (URL) -> Void
    @State private var isHovering = false
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 14)).foregroundColor(.accentColor).frame(width: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.system(size: 12, weight: .medium))
                if let p = path {
                    Text(p.lastPathComponent).font(.system(size: 11, design: .monospaced)).foregroundColor(.accentColor)
                } else {
                    Text(hint).font(.system(size: 11)).foregroundColor(.secondary)
                }
            }
            Spacer()
            Button("Browse") { browseFile() }.font(.system(size: 11)).buttonStyle(.bordered).controlSize(.small)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 8)
            .fill(isHovering ? Color.accentColor.opacity(0.08) : Color(NSColor.controlBackgroundColor))
            .overlay(RoundedRectangle(cornerRadius: 8)
                .strokeBorder(path != nil ? Color.accentColor.opacity(0.4) : Color.secondary.opacity(0.2), lineWidth: 1)))
        .onDrop(of: ["public.file-url"], isTargeted: $isHovering) { providers in
            providers.first?.loadDataRepresentation(forTypeIdentifier: "public.file-url") { data, _ in
                if let data = data,
                   let str = String(data: data, encoding: .utf8),
                   let url = URL(string: str.trimmingCharacters(in: .whitespacesAndNewlines)) {
                    DispatchQueue.main.async { onDrop(url) }
                }
            }
            return true
        }
    }
    private func browseFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = allowedTypes.compactMap { UTType(filenameExtension: $0) }
        panel.canChooseFiles = true; panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url { onDrop(url) }
    }
}

struct BanditToolCard: View {
    let icon: String; let title: String; let subtitle: String; let warning: String; let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: icon).font(.system(size: 13)).foregroundColor(.accentColor)
                    Text(title).font(.system(size: 13, weight: .semibold))
                }
                Text(subtitle).font(.system(size: 11))
                Text(warning).font(.system(size: 10)).foregroundColor(.orange)
            }
            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color(NSColor.controlBackgroundColor))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.secondary.opacity(0.2), lineWidth: 1)))
        }.buttonStyle(.plain)
    }
}

struct BanditReadinessItem { let label: String; let ready: Bool }

struct BanditReadinessRow: View {
    let items: [BanditReadinessItem]
    var body: some View {
        HStack(spacing: 16) {
            ForEach(items, id: \.label) { item in
                HStack(spacing: 5) {
                    Image(systemName: item.ready ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 11)).foregroundColor(item.ready ? .green : .secondary)
                    Text(item.label).font(.system(size: 11))
                        .foregroundColor(item.ready ? .primary : .secondary)
                }
            }
            Spacer()
        }
    }
}

struct BanditSectionLabel: View {
    let icon: String; let title: String; let subtitle: String
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon).font(.system(size: 16)).foregroundColor(.accentColor)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 15, weight: .semibold, design: .rounded))
                Text(subtitle).font(.system(size: 11)).foregroundColor(.secondary)
            }
        }
    }
}

struct BanditStatusBar: View {
    @ObservedObject var vm: BanditViewModel
    var body: some View {
        HStack(spacing: 8) {
            if vm.isError {
                Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.red).font(.system(size: 11))
            } else if vm.isRunning {
                ProgressView().scaleEffect(0.6)
            }
            Text(vm.statusMessage.isEmpty ? "Ready." : vm.statusMessage)
                .font(.system(size: 11)).foregroundColor(vm.isError ? .red : .secondary).lineLimit(1)
            Spacer()
        }.padding(.horizontal, 16).padding(.vertical, 8).background(Color(NSColor.windowBackgroundColor))
    }
}
