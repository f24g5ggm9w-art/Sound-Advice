import SwiftUI

struct FixPlanView: View {
    @EnvironmentObject var state: AnalysisState
    @State private var expandedStep: Int? = nil

    let stepColors: [Color] = [.green, .blue, .purple, .orange]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("FIX PLAN · \(state.fixPlan.count) STEP\(state.fixPlan.count == 1 ? "" : "S")",
                  systemImage: "list.bullet.clipboard.fill")
                .font(.caption).fontWeight(.bold).foregroundColor(.secondary)

            ForEach(state.fixPlan) { step in
                let colorIndex = ((step.step - 1) % stepColors.count + stepColors.count) % stepColors.count
                let color = stepColors[colorIndex]
                let isExpanded = expandedStep == step.step

                VStack(alignment: .leading, spacing: 0) {
                    Button(action: {
                        withAnimation { expandedStep = isExpanded ? nil : step.step }
                    }) {
                        HStack {
                            Text("STEP \(step.step)")
                                .font(.caption).fontWeight(.bold).foregroundColor(color)
                            Spacer()
                            Text(step.tool).font(.caption).foregroundColor(.secondary)
                            Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                                .font(.caption).foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 10).padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)

                    Text(step.action)
                        .font(.subheadline).fontWeight(.semibold).foregroundColor(.white)
                        .padding(.horizontal, 10).padding(.bottom, isExpanded ? 0 : 8)

                    if isExpanded {
                        Divider().padding(.horizontal, 10)
                        Text(step.instructions)
                            .font(.caption).foregroundColor(.secondary)
                            .padding(10)
                        Text("Why: \(step.why)")
                            .font(.caption).foregroundColor(.yellow.opacity(0.8))
                            .padding(.horizontal, 10).padding(.bottom, 10)
                    }
                }
                .background(Color(white: 0.12))
                .cornerRadius(6)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(color.opacity(0.4), lineWidth: 1))
            }

            if state.fixPlan.isEmpty && state.isAnalyzing {
                Text("Generating fix plan...").font(.caption).foregroundColor(.secondary)
            }
        }
        .padding(12)
        .background(Color(white: 0.16))
        .cornerRadius(8)
    }
}
