import SwiftUI

struct FileInfoView: View {
    @EnvironmentObject var state: AnalysisState

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(state.fileInfo?.name ?? "Loading...")
                    .font(.headline).foregroundColor(.white)
                if let f = state.fileInfo {
                    Text("\(f.format) · \(f.sample_rate)Hz · \(f.durationFormatted)")
                        .font(.caption).foregroundColor(.secondary)
                } else {
                    Text(state.statusMessage)
                        .font(.caption).foregroundColor(.secondary)
                }
            }
            Spacer()
            if let r = state.readiness {
                Text(r.label == "Ready" ? "✓ CLEAN" : "⚠ ISSUES FOUND")
                    .font(.caption).fontWeight(.bold)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(r.label == "Ready" ? Color.green.opacity(0.2) : Color.red.opacity(0.2))
                    .foregroundColor(r.label == "Ready" ? .green : .red)
                    .cornerRadius(4)
            } else if state.isAnalyzing {
                ProgressView().scaleEffect(0.7)
            }
        }
        .padding(12)
        .background(Color(white: 0.16))
        .cornerRadius(8)
    }
}
