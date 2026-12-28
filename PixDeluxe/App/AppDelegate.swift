//
//  AppDelegate.swift
//  PixDeluxe
//
//  Created by Mario Esposito on 7/6/25.
//

import AppKit
import SwiftUI

@MainActor
final class ImageBrowserWindowController: NSObject, NSWindowDelegate {
    static let shared = ImageBrowserWindowController()

    private var window: NSWindow?

    private override init() {
        super.init()
    }

    func show() {
        if let window {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let hostingController = NSHostingController(
            rootView: ImageBrowserView()
                .frame(minWidth: 400, minHeight: 300)
        )
        let window = NSWindow(contentViewController: hostingController)
        window.title = "Image Browser"
        window.setContentSize(NSSize(width: 800, height: 600))
        window.minSize = NSSize(width: 400, height: 300)
        window.tabbingMode = .disallowed
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()

        self.window = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        if let closingWindow = notification.object as? NSWindow, closingWindow === window {
            window?.delegate = nil
            window = nil
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        UserDefaults.standard.set("always", forKey: "AppleWindowTabbingMode")
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let launchActionRaw = UserDefaults.standard.string(forKey: "launchAction")
        let launchAction = LaunchAction(rawValue: launchActionRaw ?? "")

        // Defer until AppKit finishes launch so panels/windows activate reliably
        // even when no document window is open.
        DispatchQueue.main.async {
            self.performLaunchAction(launchAction)
        }
    }

    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool {
        let launchActionRaw = UserDefaults.standard.string(forKey: "launchAction")

        // If a preference has been set (even the default "Do Nothing"),
        // we take control and prevent the default window.
        if launchActionRaw != nil {
            return false
        }

        // If no preference has ever been set (truly the first launch), allow the default behavior.
        return true
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard !flag else { return true }

        let launchActionRaw = UserDefaults.standard.string(forKey: "launchAction")
        let launchAction = LaunchAction(rawValue: launchActionRaw ?? "")

        switch launchAction {
        case .openFileSelection:
            NSDocumentController.shared.openDocument(nil)
            return false
        case .openImageBrowser:
            ImageBrowserWindowController.shared.show()
            return false
        case .doNothing:
            return false
        case .none:
            return true
        }
    }

    @MainActor
    private func performLaunchAction(_ launchAction: LaunchAction?) {
        switch launchAction {
        case .openFileSelection:
            NSDocumentController.shared.openDocument(nil)
        case .openImageBrowser:
            ImageBrowserWindowController.shared.show()
        case .doNothing, .none:
            break
        }
    }
}
