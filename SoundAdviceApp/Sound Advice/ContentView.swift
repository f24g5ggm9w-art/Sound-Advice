//
//  ContentView.swift
//  Sound Advice
//
//  Created by Baylan Skoll on 6/19/26.
//

import SwiftUI
import AppKit

struct ContentView: View {
    @EnvironmentObject var state: AnalysisState

    var body: some View {
        VStack(spacing: 0) {
            ModeSwitcherView()

            switch state.mode {
            case .analyze:
                if state.fileInfo == nil && !state.isAnalyzing {
                    DropZoneView()
                } else {
                    HSplitView {
                        LeftPanelView()
                            .frame(minWidth: 460)
                        RightPanelView()
                            .frame(minWidth: 460)
                    }
                    BottomBarView()
                        .frame(height: 44)
                }
            case .sync:
                SyncView()
            case .bandit:
                BanditView()
            case .stems:
                StemsView()
            }
        }
        .background(Color(red: 0.1, green: 0.1, blue: 0.18))
        .preferredColorScheme(.dark)
    }
}

struct ModeSwitcherView: View {
    @EnvironmentObject var state: AnalysisState

    var body: some View {
        HStack(spacing: 8) {
            ModeButton(label: "Analyze File", icon: "waveform", isActive: state.mode == .analyze) {
                state.mode = .analyze
            }
            ModeButton(label: "Sync Two Tracks", icon: "arrow.triangle.2.circlepath", isActive: state.mode == .sync) {
                state.mode = .sync
            }
            ModeButton(label: "Band-It", icon: "guitars", isActive: state.mode == .bandit) {
                state.mode = .bandit
            }
            ModeButton(label: "Stems to MIDI", icon: "waveform.and.magnifyingglass", isActive: state.mode == .stems) {
                state.mode = .stems
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color(white: 0.08))
        .overlay(alignment: .bottom) { Divider() }
    }
}

struct ModeButton: View {
    let label: String
    let icon: String
    let isActive: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(label, systemImage: icon)
                .font(.caption).fontWeight(.semibold)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(isActive ? Color.blue.opacity(0.8) : Color(white: 0.18))
                .foregroundColor(.white)
                .cornerRadius(6)
        }
        .buttonStyle(.plain)
    }
}

struct DropZoneView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "waveform.and.mic")
                .font(.system(size: 64))
                .foregroundColor(.secondary)
            Text("Drop an audio file to analyze")
                .font(.title2)
                .foregroundColor(.secondary)
            Text("WAV · AIFF · MP3 · AAC · FLAC")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct LeftPanelView: View {
    @EnvironmentObject var state: AnalysisState

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                FileInfoView()
                WaveformView()
                SpectrogramView()
                VoiceMapView()
                StatsRowView()
            }
            .padding(16)
        }
    }
}

struct RightPanelView: View {
    @EnvironmentObject var state: AnalysisState

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                ReadinessView()
                IssuesView()
                FixPlanView()
            }
            .padding(16)
        }
    }
}

struct BottomBarView: View {
    @EnvironmentObject var state: AnalysisState
    @State private var showCopiedToast = false

    var body: some View {
        HStack {
            Text(state.isAnalyzing ? state.statusMessage : "Analysis complete")
                .font(.caption).foregroundColor(.secondary)
            Spacer()

            if !state.reportMarkdown.isEmpty {
                BarButton("Export Report", icon: "doc.richtext") {
                    ReportExporter.exportPDF(state.reportMarkdown,
                                            filename: state.fileInfo?.name ?? "report")
                }
                BarButton("Copy Fix Plan", icon: "doc.on.clipboard") {
                    let planText = state.fixPlan.map {
                        "STEP \($0.step) — \($0.tool)\n\($0.action)\n\($0.instructions)\nWhy: \($0.why)"
                    }.joined(separator: "\n\n---\n\n")
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(planText, forType: .string)
                    showToast()
                }
                BarButton("Copy for Claude", icon: "sparkle", accent: true) {
                    ReportExporter.copyMarkdownToClipboard(state.reportMarkdown)
                    showToast()
                }
                BarButton("Open in Claude", icon: "arrow.up.right.square") {
                    ReportExporter.openInClaude(state.reportMarkdown)
                }
            }
        }
        .padding(.horizontal, 16)
        .background(Color(white: 0.1))
        .overlay(alignment: .top) { Divider() }
        .overlay(alignment: .center) {
            if showCopiedToast {
                Text("Copied!").font(.caption).foregroundColor(.white)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(Color.green.opacity(0.8)).cornerRadius(8)
                    .transition(.opacity)
            }
        }
    }

    private func showToast() {
        withAnimation { showCopiedToast = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation { showCopiedToast = false }
        }
    }
}

struct BarButton: View {
    let label: String
    let icon: String
    var accent: Bool = false
    let action: () -> Void

    init(_ label: String, icon: String, accent: Bool = false, action: @escaping () -> Void) {
        self.label = label; self.icon = icon; self.accent = accent; self.action = action
    }

    var body: some View {
        Button(action: action) {
            Label(label, systemImage: icon)
                .font(.caption).fontWeight(.medium)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(accent ? Color.blue.opacity(0.8) : Color(white: 0.22))
                .foregroundColor(.white)
                .cornerRadius(5)
        }
        .buttonStyle(.plain)
    }
}
