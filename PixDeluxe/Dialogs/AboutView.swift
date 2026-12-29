//
//  AboutView.swift
//  PixDeluxe
//
//  Created by Mario Esposito on 7/8/25.
//

import AppKit
import SwiftUI

struct AboutView: View {
    @Environment(\.dismiss) var dismiss
    var onClose: (() -> Void)? = nil

    var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "N/A"
    }
    var buildNumber: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "N/A"
    }
    var appName: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "PixDeluxe"
    }

    var body: some View {
        VStack(spacing: 15) {
            if let nsImage = NSApp.applicationIconImage {
                Image(nsImage: nsImage)
                    .resizable()
                    .scaledToFit()
                    .clipShape(Circle())
                    .shadow(color: .gray.opacity(0.6), radius: 10, x: 0, y: 5)
                    .frame(width: 128, height: 128)
            } else {
                Image(systemName: "magnifyingglass.circle.fill")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 60, height: 60)
                    .foregroundColor(.accentColor)
            }

            Text(appName)
                .font(.title2.weight(.semibold))

            Text("Version \(appVersion) (Build \(buildNumber))")
                .font(.callout)
                .foregroundColor(.secondary)

            Text("A tool for browsing large collections of IFFs and converting them to PNG/JPG or back.\nCreated by Mario Esposito")
                .font(.caption)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Divider()

            Text("CONTRIBUTIONS & DEV TIPS")
                .font(.caption.weight(.semibold))
            HStack(alignment: .top, spacing: 32) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("🔌 Powered by [IFFLib](https://github.com/svanderburg/libiff/tree/master).")
                    Text("🎨 Some icons by [thiings.co](https://thiings.co)")
                    Text("🐛 [Report bugs or suggest features](https://github.com/GINNOV/PixDeluxe/issues)")
                    Text("❣️ Lots of love from the community.")
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("👷🏼‍♂️ Build [IFFLib](https://github.com/GINNOV/swiftlibIFF) for macOS.")
                    Text("👷🏼‍♀️ Project [source & README](https://github.com/GINNOV/PixDeluxe#readme).")
                    Text("🌎 More tools available [here](https://ginnov.github.io/littlethings).")
                }
            }
            .font(.caption)
            .padding(.bottom)

            Button("CLOSE") {
                if let onClose {
                    onClose()
                } else {
                    dismiss()
                }
            }
            .keyboardShortcut(.cancelAction)
        }
        .padding(30)
        .frame(minWidth: 320, idealWidth: 350)
    }
}

@MainActor
final class AboutWindowController: NSObject, NSWindowDelegate {
    static let shared = AboutWindowController()

    private var window: NSWindow?

    private override init() {
        super.init()
    }

    func show() {
        if let existing = window {
            if !existing.isVisible {
                existing.center()
            }
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let hostingController = NSHostingController(
            rootView: AboutView(onClose: { [weak self] in
                self?.close()
            })
        )
        let fittingSize = hostingController.view.fittingSize
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: fittingSize),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "About PixDeluxe"
        window.isReleasedWhenClosed = false
        window.tabbingMode = .disallowed
        window.contentViewController = hostingController
        window.setContentSize(fittingSize)
        window.center()
        window.delegate = self

        self.window = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func close() {
        window?.close()
    }

    func windowWillClose(_ notification: Notification) {
        window = nil
    }
}

struct AboutView_Previews: PreviewProvider {
    static var previews: some View {
        AboutView()
    }
}
