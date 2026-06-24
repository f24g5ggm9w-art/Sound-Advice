import Foundation

class EngineRunner {
    private let pythonPath: String
    private let mainScriptPath: String
    private var process: Process?
    private var outputPipe: Pipe?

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
    }

    func analyze(filePath: String, hfToken: String = "",
                 onEvent: @escaping (String, Data) -> Void,
                 onComplete: @escaping () -> Void,
                 onError: @escaping (String) -> Void) {
        stop()
        let p = Process()
        p.executableURL = URL(fileURLWithPath: pythonPath)
        p.arguments = [mainScriptPath, filePath, hfToken]

        var env = ProcessInfo.processInfo.environment
        if !hfToken.isEmpty { env["HF_TOKEN"] = hfToken }
        p.environment = env

        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice

        self.outputPipe = pipe

        pipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            let lines = String(data: data, encoding: .utf8)?
                .components(separatedBy: "\n") ?? []
            for line in lines where !line.isEmpty {
                guard let lineData = line.data(using: .utf8),
                      let json = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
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
