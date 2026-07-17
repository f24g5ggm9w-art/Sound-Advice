import Foundation
import Combine

class EngineRunner: ObservableObject {
    private let pythonPath: String
    private let mainScriptPath: String
    private let syncPythonPath: String
    private let syncScriptPath: String
    private let stemsPythonPath: String
    private let stemsScriptPath: String
    private var process: Process?
    private var outputPipe: Pipe?
    private var lineBuffer: Data = Data()

    init() {
        // In development: use the venv Python and project engine/main.py
        // In distribution: these would be bundled inside the .app
        let projectRoot = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        self.pythonPath = projectRoot
            .appendingPathComponent("engine/.venv/bin/python3").path
        self.mainScriptPath = projectRoot
            .appendingPathComponent("engine/main.py").path
        // The track-sync feature (SyncToolbox) needs numpy 2.x / scipy 1.15+,
        // which conflict with the analysis engine's pins above, so it lives
        // in its own venv. See engine/requirements-sync.txt.
        self.syncPythonPath = projectRoot
            .appendingPathComponent("engine/.venv-sync/bin/python3").path
        self.syncScriptPath = projectRoot
            .appendingPathComponent("engine/sync_main.py").path
        // The stems feature (Demucs + Basic Pitch) has its own PyTorch/numpy
        // dependency tree, isolated from both the analysis and sync venvs.
        self.stemsPythonPath = projectRoot
            .appendingPathComponent("engine/.venv-stems/bin/python3").path
        self.stemsScriptPath = projectRoot
            .appendingPathComponent("engine/stems_main.py").path
    }

    func analyze(filePath: String, hfToken: String = "",
                 onEvent: @escaping (String, Data) -> Void,
                 onComplete: @escaping () -> Void,
                 onError: @escaping (String) -> Void) {
        var env = ProcessInfo.processInfo.environment
        if !hfToken.isEmpty { env["HF_TOKEN"] = hfToken }
        run(pythonPath: pythonPath, arguments: [mainScriptPath, filePath, hfToken], environment: env,
            onEvent: onEvent, onComplete: onComplete, onError: onError)
    }

    func stems(inputPath: String,
               onEvent: @escaping (String, Data) -> Void,
               onComplete: @escaping () -> Void,
               onError: @escaping (String) -> Void) {
        run(pythonPath: stemsPythonPath, arguments: [stemsScriptPath, inputPath],
            environment: ProcessInfo.processInfo.environment,
            onEvent: onEvent, onComplete: onComplete, onError: onError)
    }

    func sync(referencePath: String, targetPath: String,
              onEvent: @escaping (String, Data) -> Void,
              onComplete: @escaping () -> Void,
              onError: @escaping (String) -> Void) {
        run(pythonPath: syncPythonPath, arguments: [syncScriptPath, referencePath, targetPath],
            environment: ProcessInfo.processInfo.environment,
            onEvent: onEvent, onComplete: onComplete, onError: onError)
    }

    private func run(pythonPath: String, arguments: [String], environment: [String: String],
                      onEvent: @escaping (String, Data) -> Void,
                      onComplete: @escaping () -> Void,
                      onError: @escaping (String) -> Void) {
        stop()
        let p = Process()
        p.executableURL = URL(fileURLWithPath: pythonPath)
        p.arguments = arguments
        p.environment = environment

        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice

        self.outputPipe = pipe
        self.lineBuffer = Data()

        let newlineByte: UInt8 = 0x0A // "\n"

        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            guard let self = self else { return }
            let data = handle.availableData
            guard !data.isEmpty else { return }

            // Stdout can deliver large JSON lines (e.g. the frequency/spectrogram
            // event) across multiple chunks. Accumulate into a buffer and only
            // process complete lines (split on "\n"), carrying any partial
            // trailing line over to the next read.
            self.lineBuffer.append(data)

            while let newlineIndex = self.lineBuffer.firstIndex(of: newlineByte) {
                let lineData = self.lineBuffer.subdata(in: self.lineBuffer.startIndex..<newlineIndex)
                self.lineBuffer.removeSubrange(self.lineBuffer.startIndex...newlineIndex)

                guard !lineData.isEmpty else { continue }
                guard let json = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
                      let event = json["event"] as? String else { continue }
                DispatchQueue.main.async { onEvent(event, lineData) }
            }
        }

        p.terminationHandler = { _ in
            self.outputPipe?.fileHandleForReading.readabilityHandler = nil
            DispatchQueue.main.async { onComplete() }
        }

        do {
            try p.run()
            self.process = p
            print("[EngineRunner] Process started successfully: \(p.processIdentifier)")
        } catch {
            let nsError = error as NSError
            print("[EngineRunner] Failed to start process. domain=\(nsError.domain) code=\(nsError.code) description=\(error.localizedDescription)")
            onError("Failed to start Python engine: \(error.localizedDescription) [domain=\(nsError.domain), code=\(nsError.code)]")
        }
    }

    func stop() {
        outputPipe?.fileHandleForReading.readabilityHandler = nil
        process?.terminate()
        process = nil
        outputPipe = nil
    }
}
