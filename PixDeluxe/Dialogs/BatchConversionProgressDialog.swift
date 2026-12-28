import AppKit

struct BatchConversionProgressPresentation {
    let completedCount: Int
    let totalCount: Int
    let currentFilename: String
}

struct BatchConversionFailurePresentation {
    let filename: String
    let reason: String
}

struct BatchConversionSummaryPresentation {
    let successfulURLs: [URL]
    let failures: [BatchConversionFailurePresentation]
    let outputDirectory: URL
    let wasCancelled: Bool
}

@MainActor
final class BatchConversionProgressDialog: NSObject {
    private let panel: NSPanel
    private let titleLabel = NSTextField(labelWithString: "Converting Images")
    private let filenameLabel = NSTextField(labelWithString: "")
    private let countLabel = NSTextField(labelWithString: "")
    private let progressIndicator = NSProgressIndicator()
    private let cancelButton = NSButton(title: "Cancel", target: nil, action: nil)
    private var onCancel: (() -> Void)?

    init(totalCount: Int, onCancel: @escaping () -> Void) {
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 164),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        self.onCancel = onCancel
        super.init()

        panel.title = "Convert to IFF"
        panel.isReleasedWhenClosed = false
        panel.standardWindowButton(.zoomButton)?.isHidden = true
        panel.standardWindowButton(.miniaturizeButton)?.isHidden = true
        panel.delegate = self

        titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        filenameLabel.lineBreakMode = .byTruncatingMiddle
        filenameLabel.textColor = .secondaryLabelColor
        countLabel.stringValue = "0 of \(totalCount)"
        countLabel.alignment = .right
        countLabel.textColor = .secondaryLabelColor

        progressIndicator.isIndeterminate = false
        progressIndicator.minValue = 0
        progressIndicator.maxValue = Double(totalCount)
        progressIndicator.doubleValue = 0

        cancelButton.target = self
        cancelButton.action = #selector(cancel)
        cancelButton.keyEquivalent = "\u{1b}"

        let contentView = NSView()
        panel.contentView = contentView

        for view in [titleLabel, filenameLabel, countLabel, progressIndicator, cancelButton] {
            view.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview(view)
        }

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 20),
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),

            filenameLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 10),
            filenameLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            filenameLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),

            progressIndicator.topAnchor.constraint(equalTo: filenameLabel.bottomAnchor, constant: 12),
            progressIndicator.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            progressIndicator.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),

            countLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            countLabel.trailingAnchor.constraint(equalTo: cancelButton.leadingAnchor, constant: -12),
            countLabel.centerYAnchor.constraint(equalTo: cancelButton.centerYAnchor),

            cancelButton.topAnchor.constraint(equalTo: progressIndicator.bottomAnchor, constant: 10),
            cancelButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            cancelButton.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -18)
        ])
    }

    func show() {
        panel.center()
        panel.makeKeyAndOrderFront(nil)
    }

    func update(_ progress: BatchConversionProgressPresentation) {
        filenameLabel.stringValue = progress.currentFilename
        countLabel.stringValue = "\(progress.completedCount) of \(progress.totalCount)"
        progressIndicator.maxValue = Double(progress.totalCount)
        progressIndicator.doubleValue = Double(progress.completedCount)
    }

    func close() {
        onCancel = nil
        panel.delegate = nil
        panel.orderOut(nil)
    }

    func showSummary(_ summary: BatchConversionSummaryPresentation) {
        close()

        let alert = NSAlert()
        alert.messageText = summary.wasCancelled ? "Conversion Cancelled" : "Conversion Complete"
        alert.informativeText = summaryHeaderText(for: summary)
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Show in Finder")

        let details = summaryDetailsText(for: summary)
        if !details.isEmpty {
            alert.accessoryView = makeScrollableDetailsView(text: details)
        }

        if alert.runModal() == .alertSecondButtonReturn {
            if !summary.successfulURLs.isEmpty {
                NSWorkspace.shared.activateFileViewerSelecting(summary.successfulURLs)
            } else {
                NSWorkspace.shared.open(summary.outputDirectory)
            }
        }
    }

    @objc
    private func cancel() {
        cancelButton.isEnabled = false
        cancelButton.title = "Cancelling…"
        onCancel?()
    }

    private func summaryHeaderText(for summary: BatchConversionSummaryPresentation) -> String {
        [
            "\(summary.successfulURLs.count) succeeded, \(summary.failures.count) failed.",
            "Output: \(summary.outputDirectory.path)"
        ].joined(separator: "\n")
    }

    private func summaryDetailsText(for summary: BatchConversionSummaryPresentation) -> String {
        var sections: [String] = []

        if !summary.successfulURLs.isEmpty {
            let lines = ["Succeeded:"] + summary.successfulURLs.map { "• \($0.lastPathComponent)" }
            sections.append(lines.joined(separator: "\n"))
        }

        if !summary.failures.isEmpty {
            let lines = ["Failed:"] + summary.failures.map { "• \($0.filename): \($0.reason)" }
            sections.append(lines.joined(separator: "\n"))
        }

        return sections.joined(separator: "\n\n")
    }

    private func makeScrollableDetailsView(text: String) -> NSScrollView {
        let lineCount = text.components(separatedBy: .newlines).count
        let height = min(220, max(84, CGFloat(lineCount) * 16 + 16))
        let width: CGFloat = 420

        let scrollView = NSScrollView(frame: NSRect(x: 0, y: 0, width: width, height: height))
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .bezelBorder

        let contentSize = scrollView.contentSize
        let textView = NSTextView(frame: NSRect(origin: .zero, size: contentSize))
        textView.minSize = NSSize(width: 0, height: contentSize.height)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.isEditable = false
        textView.isSelectable = true
        textView.drawsBackground = true
        textView.backgroundColor = .textBackgroundColor
        textView.textColor = .labelColor
        textView.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        textView.textContainerInset = NSSize(width: 6, height: 6)
        textView.textContainer?.containerSize = NSSize(width: contentSize.width, height: .greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true
        textView.string = text

        scrollView.documentView = textView
        return scrollView
    }
}

extension BatchConversionProgressDialog: NSWindowDelegate {
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        cancel()
        return false
    }
}
