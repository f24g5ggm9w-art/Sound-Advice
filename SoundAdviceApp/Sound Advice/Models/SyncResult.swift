import Foundation
import Combine

enum AppMode: Equatable {
    case analyze
    case sync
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
