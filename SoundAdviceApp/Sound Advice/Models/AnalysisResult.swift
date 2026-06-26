import Foundation
import Combine

struct EngineEvent: Decodable {
    let event: String
    let message: String?
}

struct FileInfo: Decodable, Identifiable {
    var id = UUID()
    let name: String
    let format: String
    let duration: Double
    let sample_rate: Int
    let channels: Int

    var durationFormatted: String {
        let m = Int(duration) / 60
        let s = Int(duration) % 60
        return String(format: "%d:%02d", m, s)
    }

    enum CodingKeys: String, CodingKey {
        case name, format, duration, sample_rate, channels
    }
}

struct PitchResult: Decodable {
    let bpm: Double
    let key: String
    let pitch_range_hz: PitchRange
    let timing_regularity: Double

    struct PitchRange: Decodable {
        let low: Double
        let high: Double
    }
}

struct DynamicsResult: Decodable {
    let peak_dbfs: Double
    let rms_dbfs: Double
    let dynamic_range_db: Double
    let noise_floor_dbfs: Double
    let clipping_risk: Bool
}

struct VoiceSegment: Decodable, Identifiable {
    var id = UUID()
    let voice_id: String
    let start: Double
    let end: Double
    enum CodingKeys: String, CodingKey { case voice_id, start, end }
}

struct OverlapRegion: Decodable, Identifiable {
    var id = UUID()
    let start: Double
    let end: Double
    enum CodingKeys: String, CodingKey { case start, end }
}

struct VoiceResult: Decodable {
    let voice_count: Int
    let segments: [VoiceSegment]
    let overlap_regions: [OverlapRegion]
}

struct FrequencyResult: Decodable {
    let spectrogram: Spectrogram
    let problem_bands: [ProblemBand]
    let reverb_amount: Double
    let encoding_artifacts: Bool

    struct Spectrogram: Decodable {
        let frequencies: [Double]
        let times: [Double]
        let magnitude_db: [[Double]]
    }

    struct ProblemBand: Decodable, Identifiable {
        var id = UUID()
        let name: String
        let low_hz: Double
        let high_hz: Double
        let energy_db: Double
        enum CodingKeys: String, CodingKey { case name, low_hz, high_hz, energy_db }
    }
}

struct ReadinessResult: Decodable {
    let score: Int
    let label: String
    let explanation: String

    var color: String {
        switch score {
        case 75...100: return "green"
        case 50..<75: return "yellow"
        default: return "red"
        }
    }
}

struct FixStep: Decodable, Identifiable {
    var id = UUID()
    let step: Int
    let tool: String
    let action: String
    let instructions: String
    let why: String
    enum CodingKeys: String, CodingKey { case step, tool, action, instructions, why }
}

struct FixPlanResult: Decodable {
    let steps: [FixStep]
}

struct WaveformResult: Decodable {
    let envelope: [Double]
}

class AnalysisState: ObservableObject {
    @Published var mode: AppMode = .analyze
    @Published var fileInfo: FileInfo?
    @Published var pitch: PitchResult?
    @Published var dynamics: DynamicsResult?
    @Published var frequency: FrequencyResult?
    @Published var voice: VoiceResult?
    @Published var readiness: ReadinessResult?
    @Published var fixPlan: [FixStep] = []
    @Published var reportMarkdown: String = ""
    @Published var statusMessage: String = "Drop an audio file to begin"
    @Published var isAnalyzing: Bool = false
    @Published var errorMessage: String?
    @Published var waveform: WaveformResult?

    func reset() {
        fileInfo = nil; pitch = nil; dynamics = nil; frequency = nil
        voice = nil; readiness = nil; fixPlan = []; reportMarkdown = ""
        statusMessage = "Drop an audio file to begin"
        isAnalyzing = false; errorMessage = nil; waveform = nil
    }
}
