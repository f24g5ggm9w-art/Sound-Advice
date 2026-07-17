//
//  Sound_AdviceApp.swift
//  Sound Advice
//
//  Created by Baylan Skoll on 6/19/26.
//

import SwiftUI

@main
struct Sound_AdviceApp: App {
    @StateObject private var analysisState = AnalysisState()
    @StateObject private var syncState = SyncState()
    @StateObject private var stemsState = StemsState()
    private let engineRunner = EngineRunner()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(analysisState)
                .environmentObject(syncState)
                .environmentObject(stemsState)
                .environmentObject(engineRunner)
                .onDrop(of: ["public.file-url"], isTargeted: nil) { providers in
                    guard analysisState.mode == .analyze else { return false }
                    providers.first?.loadItem(forTypeIdentifier: "public.file-url") { item, _ in
                        guard let data = item as? Data,
                              let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                        print("[Drop] Received file: \(url.path)")
                        DispatchQueue.main.async {
                            self.runAnalysis(url: url)
                        }
                    }
                    return true
                }
                .frame(minWidth: 960, minHeight: 640)
        }
        .windowStyle(.hiddenTitleBar)

        Settings {
            SettingsView()
        }
    }

    private func runAnalysis(url: URL) {
        analysisState.reset()
        analysisState.isAnalyzing = true
        let hfToken = UserDefaults.standard.string(forKey: "hf_token") ?? ""
        engineRunner.analyze(
            filePath: url.path,
            hfToken: hfToken,
            onEvent: { event, data in
                self.handleEvent(event: event, data: data)
            },
            onComplete: {
                analysisState.isAnalyzing = false
            },
            onError: { message in
                analysisState.errorMessage = message
                analysisState.isAnalyzing = false
            }
        )
    }

    private func handleEvent(event: String, data: Data) {
        let decoder = JSONDecoder()
        switch event {
        case "file_info":
            do {
                analysisState.fileInfo = try decoder.decode(FileInfo.self, from: data)
            } catch {
                print("[Decode Error] file_info: \(error)")
            }
        case "pitch":
            do {
                analysisState.pitch = try decoder.decode(PitchResult.self, from: data)
            } catch {
                print("[Decode Error] pitch: \(error)")
            }
        case "dynamics":
            do {
                analysisState.dynamics = try decoder.decode(DynamicsResult.self, from: data)
            } catch {
                print("[Decode Error] dynamics: \(error)")
            }
        case "frequency":
            do {
                analysisState.frequency = try decoder.decode(FrequencyResult.self, from: data)
            } catch {
                print("[Decode Error] frequency: \(error)")
            }
        case "voice":
            do {
                analysisState.voice = try decoder.decode(VoiceResult.self, from: data)
            } catch {
                print("[Decode Error] voice: \(error)")
            }
        case "waveform":
            do {
                analysisState.waveform = try decoder.decode(WaveformResult.self, from: data)
            } catch {
                print("[Decode Error] waveform: \(error)")
            }
        case "readiness":
            do {
                analysisState.readiness = try decoder.decode(ReadinessResult.self, from: data)
            } catch {
                print("[Decode Error] readiness: \(error)")
            }
        case "fix_plan":
            do {
                let result = try decoder.decode(FixPlanResult.self, from: data)
                analysisState.fixPlan = result.steps
            } catch {
                print("[Decode Error] fix_plan: \(error)")
            }
        case "report_markdown":
            struct MarkdownPayload: Decodable { let content: String }
            if let payload = try? decoder.decode(MarkdownPayload.self, from: data) {
                analysisState.reportMarkdown = payload.content
            }
        case "status":
            struct StatusPayload: Decodable { let message: String }
            if let payload = try? decoder.decode(StatusPayload.self, from: data) {
                analysisState.statusMessage = payload.message
            }
        case "error":
            struct ErrorPayload: Decodable { let message: String }
            if let payload = try? decoder.decode(ErrorPayload.self, from: data) {
                analysisState.errorMessage = payload.message
            }
        default: break
        }
    }
}
