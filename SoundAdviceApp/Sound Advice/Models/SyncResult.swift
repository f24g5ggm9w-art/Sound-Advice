import Foundation
import Combine

enum AppMode: Equatable {
    case analyze
    case sync
    case bandit
    case stems
}

struct SyncFileInfo: Decodable {
    let name: String
    let duration: Double
    let sample_rate: Int
}

struct SyncStats: Decodable {
    let mean_offset_ms: Double
    let max_offset_ms: Double
    let max_offset_time: Double
    let std_offset_ms: Double
}

struct SyncDriftPoint: Decodable, Identifiable {
    var id = UUID()
    let time: Double
    let offset_ms: Double
    enum CodingKeys: String, CodingKey { case time, offset_ms }
}

struct SyncResult: Decodable {
    let reference: SyncFileInfo
    let target: SyncFileInfo
    let stats: SyncStats
    let drift_curve: [SyncDriftPoint]
    let match_confidence: Double
    let synced_file_path: String
    let notes: [String]
}

// MARK: - Stems to MIDI

struct StemInfo: Decodable {
    let name: String
    let wav_path: String
    let midi_path: String?
    let midi_note: String?
}

struct StemsResult: Decodable {
    let input_file: String
    let output_dir: String
    let stems: [StemInfo]
}

class StemsState: ObservableObject {
    @Published var result: StemsResult?
    @Published var statusMessage: String = "Drop an audio file to separate into stems and convert each to MIDI"
    @Published var isRunning: Bool = false
    @Published var errorMessage: String?

    func reset() {
        result = nil
        errorMessage = nil
        statusMessage = "Starting…"
    }
}

// MARK: - Sync

class SyncState: ObservableObject {
    @Published var result: SyncResult?
    @Published var statusMessage: String = "Drop a reference track and a target track to sync"
    @Published var isSyncing: Bool = false
    @Published var errorMessage: String?

    func reset() {
        result = nil
        errorMessage = nil
        statusMessage = "Starting sync..."
    }
}
