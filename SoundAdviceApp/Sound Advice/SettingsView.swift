import SwiftUI

struct SettingsView: View {
    @AppStorage("hf_token") private var hfToken: String = ""
    @State private var isRevealed = false

    var body: some View {
        Form {
            Section("Hugging Face Token") {
                HStack {
                    if isRevealed {
                        TextField("Paste token here", text: $hfToken)
                    } else {
                        SecureField("Paste token here", text: $hfToken)
                    }
                    Button(isRevealed ? "Hide" : "Show") { isRevealed.toggle() }
                }
                Text("Required for voice detection. Get a free token at huggingface.co/settings/tokens\nAlso accept model terms at huggingface.co/pyannote/speaker-diarization-3.1 and huggingface.co/pyannote/segmentation-3.0")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
        .padding()
        .frame(width: 460)
    }
}
