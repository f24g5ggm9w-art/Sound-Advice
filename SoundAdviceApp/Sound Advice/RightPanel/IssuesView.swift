import SwiftUI

struct IssuesView: View {
    @EnvironmentObject var state: AnalysisState

    var issues: [(color: Color, title: String, detail: String)] {
        var result: [(Color, String, String)] = []
        if let v = state.voice, v.voice_count > 1 {
            result.append((.red, "\(v.voice_count) distinct voices detected",
                "AI tools will attempt to process all voices as one, causing distortion."))
        }
        if let d = state.dynamics, d.clipping_risk {
            result.append((.red, "Clipping detected",
                "Audio is at or above 0 dBFS — normalize before processing."))
        }
        if let f = state.frequency, !f.problem_bands.isEmpty {
            let names = f.problem_bands.map(\.name).joined(separator: ", ")
            result.append((.yellow, "Problem frequency bands: \(names)",
                "These bands may cause artifacts in AI processing."))
        }
        if let f = state.frequency, f.encoding_artifacts {
            result.append((.yellow, "Lossy encoding artifacts detected",
                "Use the highest quality source file available."))
        }
        if let f = state.frequency, f.reverb_amount > 0.5 {
            result.append((.yellow, "High reverb / room tone",
                "De-reverb before pitch correction to avoid ghost notes."))
        }
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("ISSUES DETECTED", systemImage: "exclamationmark.triangle.fill")
                .font(.caption).fontWeight(.bold).foregroundColor(.secondary)

            if issues.isEmpty && state.readiness != nil {
                Label("No issues found", systemImage: "checkmark.circle.fill")
                    .font(.subheadline).foregroundColor(.green)
            } else {
                ForEach(Array(issues.enumerated()), id: \.offset) { _, issue in
                    HStack(alignment: .top, spacing: 8) {
                        Circle().fill(issue.color).frame(width: 8, height: 8).padding(.top, 4)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(issue.title).font(.subheadline).fontWeight(.semibold).foregroundColor(.white)
                            Text(issue.detail).font(.caption).foregroundColor(.secondary)
                        }
                    }
                }
            }
        }
        .padding(12)
        .background(Color(white: 0.16))
        .cornerRadius(8)
    }
}
