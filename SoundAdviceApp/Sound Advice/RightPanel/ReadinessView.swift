import SwiftUI

struct ReadinessView: View {
    @EnvironmentObject var state: AnalysisState

    var ringColor: Color {
        guard let r = state.readiness else { return .gray }
        switch r.score {
        case 75...100: return .green
        case 50..<75: return .yellow
        default: return .red
        }
    }

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle().stroke(Color(white: 0.25), lineWidth: 4).frame(width: 56, height: 56)
                Circle()
                    .trim(from: 0, to: CGFloat(state.readiness?.score ?? 0) / 100)
                    .stroke(ringColor, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 56, height: 56)
                    .animation(.easeOut(duration: 0.6), value: state.readiness?.score)
                Text(state.readiness.map { "\($0.score)" } ?? "—")
                    .font(.headline).foregroundColor(ringColor)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(state.readiness?.label ?? "Analyzing...")
                    .font(.headline).foregroundColor(ringColor)
                Text(state.readiness?.explanation ?? state.statusMessage)
                    .font(.caption).foregroundColor(.secondary)
            }
            Spacer()
        }
        .padding(12)
        .background(Color(white: 0.16))
        .cornerRadius(8)
    }
}
