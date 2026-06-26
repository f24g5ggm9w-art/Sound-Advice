import SwiftUI

struct DriftChartView: View {
    let driftCurve: [SyncDriftPoint]
    let referenceDuration: Double

    private var maxAbsOffset: Double {
        max(driftCurve.map { abs($0.offset_ms) }.max() ?? 1, 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("DRIFT OVER TIME", systemImage: "chart.line.uptrend.xyaxis")
                .font(.caption).fontWeight(.bold).foregroundColor(.secondary)

            Canvas { ctx, size in
                ctx.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .color(Color(white: 0.1)))

                let midY = size.height / 2
                var zeroLine = Path()
                zeroLine.move(to: CGPoint(x: 0, y: midY))
                zeroLine.addLine(to: CGPoint(x: size.width, y: midY))
                ctx.stroke(zeroLine, with: .color(.secondary.opacity(0.4)), lineWidth: 1)

                guard driftCurve.count > 1, referenceDuration > 0 else { return }
                var path = Path()
                for (i, point) in driftCurve.enumerated() {
                    let x = CGFloat(point.time / referenceDuration) * size.width
                    let normalized = CGFloat(point.offset_ms / maxAbsOffset)
                    let y = midY - normalized * (size.height * 0.45)
                    if i == 0 {
                        path.move(to: CGPoint(x: x, y: y))
                    } else {
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                }
                ctx.stroke(path, with: .color(.orange), lineWidth: 1.5)
            }
            .frame(height: 80)
            .cornerRadius(4)

            HStack {
                Text("0:00").font(.caption2).foregroundColor(.secondary)
                Spacer()
                Text("±\(Int(maxAbsOffset))ms drift range").font(.caption2).foregroundColor(.secondary)
                Spacer()
                Text(formatDuration(referenceDuration)).font(.caption2).foregroundColor(.secondary)
            }
        }
        .padding(12)
        .background(Color(white: 0.16))
        .cornerRadius(8)
    }

    private func formatDuration(_ duration: Double) -> String {
        let m = Int(duration) / 60
        let s = Int(duration) % 60
        return String(format: "%d:%02d", m, s)
    }
}
