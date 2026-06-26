import SwiftUI

struct WaveformView: View {
    @EnvironmentObject var state: AnalysisState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("WAVEFORM", systemImage: "waveform")
                .font(.caption).fontWeight(.bold).foregroundColor(.secondary)

            if let voice = state.voice, let duration = state.fileInfo?.duration, duration > 0 {
                Canvas { ctx, size in
                    ctx.fill(Path(CGRect(origin: .zero, size: size)),
                             with: .color(Color(white: 0.1)))

                    for region in voice.overlap_regions {
                        let x = CGFloat(region.start / duration) * size.width
                        let w = CGFloat((region.end - region.start) / duration) * size.width
                        let rect = CGRect(x: x, y: 0, width: w, height: size.height)
                        ctx.fill(Path(rect), with: .color(Color.red.opacity(0.15)))
                    }

                    if let envelope = state.waveform?.envelope, !envelope.isEmpty {
                        let midY = size.height / 2
                        let barWidth = size.width / CGFloat(envelope.count)
                        for (i, value) in envelope.enumerated() {
                            let barHeight = CGFloat(value) * (size.height * 0.9)
                            let x = CGFloat(i) * barWidth
                            let rect = CGRect(x: x, y: midY - barHeight / 2, width: max(barWidth - 1, 1), height: max(barHeight, 1))
                            ctx.fill(Path(rect), with: .color(.blue.opacity(0.7)))
                        }
                    } else {
                        var path = Path()
                        path.move(to: CGPoint(x: 0, y: size.height / 2))
                        path.addLine(to: CGPoint(x: size.width, y: size.height / 2))
                        ctx.stroke(path, with: .color(.blue.opacity(0.6)), lineWidth: 1)
                    }
                }
                .frame(height: 60)
                .cornerRadius(4)

                HStack {
                    Text("0:00").font(.caption2).foregroundColor(.secondary)
                    Spacer()
                    if let fi = state.fileInfo {
                        Text(fi.durationFormatted).font(.caption2).foregroundColor(.secondary)
                    }
                }
            } else {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color(white: 0.1))
                    .frame(height: 60)
                    .overlay(Text("Waiting for analysis...")
                        .font(.caption).foregroundColor(.secondary))
            }
        }
        .padding(12)
        .background(Color(white: 0.16))
        .cornerRadius(8)
    }
}
