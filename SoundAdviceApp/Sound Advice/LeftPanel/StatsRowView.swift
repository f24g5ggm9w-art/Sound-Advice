import SwiftUI

struct StatsRowView: View {
    @EnvironmentObject var state: AnalysisState

    var body: some View {
        HStack(spacing: 8) {
            StatCell(label: "KEY", value: state.pitch?.key ?? "—")
            StatCell(label: "BPM", value: state.pitch.map { String(format: "%.0f", $0.bpm) } ?? "—")
            StatCell(label: "PEAK", value: state.dynamics.map { "\($0.peak_dbfs)dB" } ?? "—",
                     alert: state.dynamics?.clipping_risk == true)
            StatCell(label: "DYN RANGE", value: state.dynamics.map { "\($0.dynamic_range_db)dB" } ?? "—")
        }
    }
}

struct StatCell: View {
    let label: String
    let value: String
    var alert: Bool = false

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title3).fontWeight(.bold)
                .foregroundColor(alert ? .red : .yellow)
            Text(label)
                .font(.caption2).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color(white: 0.16))
        .cornerRadius(8)
    }
}
