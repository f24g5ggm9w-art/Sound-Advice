import AppKit
import UniformTypeIdentifiers

struct ReportExporter {
    static func copyMarkdownToClipboard(_ markdown: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(markdown, forType: .string)
    }

    static func openInClaude(_ markdown: String) {
        copyMarkdownToClipboard(markdown)
        if let url = URL(string: "https://claude.ai") {
            NSWorkspace.shared.open(url)
        }
    }

    static func exportPDF(_ markdown: String, filename: String) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        let baseName = filename.replacingOccurrences(of: ".wav", with: "")
            .replacingOccurrences(of: ".mp3", with: "")
            .replacingOccurrences(of: ".aiff", with: "")
            .replacingOccurrences(of: ".flac", with: "")
            .replacingOccurrences(of: ".m4a", with: "")
        panel.nameFieldStringValue = baseName + "_SoundAdvice.pdf"

        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }

            let font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black]
            let attrString = NSAttributedString(string: markdown, attributes: attrs)

            let textView = NSTextView(frame: NSRect(x: 0, y: 0, width: 487, height: 770))
            textView.textStorage?.setAttributedString(attrString)

            let pdfData = textView.dataWithPDF(inside: textView.bounds)
            try? pdfData.write(to: url)
        }
    }
}
