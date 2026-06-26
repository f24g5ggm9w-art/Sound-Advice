import SwiftUI

struct SpectrogramView: View {
    @EnvironmentObject var state: AnalysisState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("FREQUENCY SPECTROGRAM", systemImage: "chart.bar.fill")
                .font(.caption).fontWeight(.bold).foregroundColor(.secondary)

            ZStack {
                RoundedRectangle(cornerRadius: 4).fill(Color(white: 0.1))
                if state.frequency != nil {
                    LinearGradient(
                        colors: [.blue.opacity(0.3), .green.opacity(0.4),
                                 .yellow.opacity(0.5), .red.opacity(0.6)],
                        startPoint: .leading, endPoint: .trailing
                    ).cornerRadius(4)
                    VStack {
                        Spacer()
                        HStack {
                            Text("20Hz").font(.caption2).foregroundColor(.white.opacity(0.6))
                            Spacer()
                            Text("20kHz").font(.caption2).foregroundColor(.white.opacity(0.6))
                        }.padding(.horizontal, 6).padding(.bottom, 4)
                    }
                } else {
                    Text("Waiting for analysis...").font(.caption).foregroundColor(.secondary)
                }
            }
            .frame(height: 70)
        }
        .padding(12)
        .background(Color(white: 0.16))
        .cornerRadius(8)
    }
}
