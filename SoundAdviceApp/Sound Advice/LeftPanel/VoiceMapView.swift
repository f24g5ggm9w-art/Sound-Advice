import SwiftUI

struct VoiceMapView: View {
    @EnvironmentObject var state: AnalysisState

    let voiceColors: [Color] = [.blue, .red, .green, .orange]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("VOICE ACTIVITY MAP", systemImage: "person.2.fill")
                .font(.caption).fontWeight(.bold).foregroundColor(.secondary)

            if let voice = state.voice, let duration = state.fileInfo?.duration, duration > 0 {
                let speakers = Array(Set(voice.segments.map(\.voice_id))).sorted()
                ForEach(Array(speakers.enumerated()), id: \.offset) { idx, speaker in
                    HStack(spacing: 8) {
                        Text("Voice \(idx + 1)")
                            .font(.caption).foregroundColor(voiceColors[idx % voiceColors.count])
                            .frame(width: 56, alignment: .leading)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(Color(white: 0.1))
                                ForEach(voice.segments.filter { $0.voice_id == speaker }) { seg in
                                    let x = CGFloat(seg.start / duration) * geo.size.width
                                    let w = CGFloat((seg.end - seg.start) / duration) * geo.size.width
                                    RoundedRectangle(cornerRadius: 3)
                                        .fill(voiceColors[idx % voiceColors.count].opacity(0.6))
                                        .frame(width: max(w, 2), height: geo.size.height)
                                        .offset(x: x)
                                }
                            }
                        }
                        .frame(height: 14)
                    }
                }
                if !voice.overlap_regions.isEmpty {
                    Text("Overlap in \(voice.overlap_regions.count) region(s)")
                        .font(.caption2).foregroundColor(.red.opacity(0.8))
                }
            } else {
                Text("Waiting for voice analysis...").font(.caption).foregroundColor(.secondary)
            }
        }
        .padding(12)
        .background(Color(white: 0.16))
        .cornerRadius(8)
    }
}
