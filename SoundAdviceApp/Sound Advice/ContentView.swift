//
//  ContentView.swift
//  Sound Advice
//
//  Created by Baylan Skoll on 6/19/26.
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject var state: AnalysisState

    var body: some View {
        VStack(spacing: 0) {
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
        }
        .background(Color(red: 0.1, green: 0.1, blue: 0.18))
        .preferredColorScheme(.dark)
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
    var body: some View { Text("Bottom Bar — Task 16") }
}
