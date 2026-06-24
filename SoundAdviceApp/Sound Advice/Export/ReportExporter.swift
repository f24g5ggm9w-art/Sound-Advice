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
            writePaginatedPDF(markdown: markdown, to: url)
        }
    }

    /// Renders markdown text into a multi-page PDF using manual Core Text pagination.
    /// This avoids the truncation that occurs when rendering into a single fixed-size
    /// NSTextView and calling dataWithPDF(inside:), which silently clips overflow content.
    static func writePaginatedPDF(markdown: String, to url: URL) {
        let pageWidth: CGFloat = 612 // US Letter at 72 DPI
        let pageHeight: CGFloat = 792
        let margin: CGFloat = 54
        let textRect = CGRect(x: margin, y: margin, width: pageWidth - margin * 2, height: pageHeight - margin * 2)

        let font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
        let attrString = NSAttributedString(string: markdown, attributes: [.font: font, .foregroundColor: NSColor.black])

        let framesetter = CTFramesetterCreateWithAttributedString(attrString)

        guard let consumer = CGDataConsumer(url: url as CFURL) else { return }
        var mediaBox = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
        guard let pdfContext = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else { return }

        var currentIndex = 0
        let fullLength = attrString.length
        let path = CGPath(rect: textRect, transform: nil)

        repeat {
            let currentRange = CFRange(location: currentIndex, length: 0)
            pdfContext.beginPDFPage(nil)
            let frame = CTFramesetterCreateFrame(framesetter, currentRange, path, nil)
            pdfContext.saveGState()
            CTFrameDraw(frame, pdfContext)
            pdfContext.restoreGState()
            pdfContext.endPDFPage()

            let visibleRange = CTFrameGetVisibleStringRange(frame)
            // Guard against zero-length frames (e.g. text too tall for the rect) to avoid an infinite loop.
            let advance = max(visibleRange.length, 1)
            currentIndex += advance
        } while currentIndex < fullLength

        pdfContext.closePDF()
    }
}
