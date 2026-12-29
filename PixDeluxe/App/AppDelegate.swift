//
//  AppDelegate.swift
//  PixDeluxe
//
//  Created by Mario Esposito on 7/6/25.
//

import AppKit
import os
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
    private static let logger = Logger(subsystem: "com.theblifemovement.PixDeluxe", category: "Lifecycle")

    func applicationWillFinishLaunching(_ notification: Notification) {
        UserDefaults.standard.set("always", forKey: "AppleWindowTabbingMode")
        UserDefaults.standard.set(false, forKey: "NSShowAppCentricOpenPanelInsteadOfUntitledFile")
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let isDefaultLaunch = (notification.userInfo?[NSApplication.launchIsDefaultUserInfoKey] as? Bool) ?? true
        let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

        // Defer until AppKit finishes launch so panels/windows activate reliably
        // even when no document window is open.
        DispatchQueue.main.async {
            if #unavailable(macOS 15.0) {
                if !isRunningTests && isDefaultLaunch && LaunchAction.current() != .openNewCanvas {
                    for document in NSDocumentController.shared.documents where document.fileURL == nil && !document.isDocumentEdited {
                        document.close()
                    }
                }
            }

            let hasOpenDocuments = !NSDocumentController.shared.documents.isEmpty
            guard let action = LaunchAction.actionToPerformOnLaunch(
                isDefaultLaunch: isDefaultLaunch,
                hasOpenDocuments: hasOpenDocuments,
                isRunningTests: isRunningTests
            ) else {
                Self.logger.info(
                    "Skipping launch action (isDefaultLaunch=\(isDefaultLaunch), hasOpenDocuments=\(hasOpenDocuments), isRunningTests=\(isRunningTests))"
                )
                return
            }

            self.performLaunchAction(action)
        }
    }

    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool {
        LaunchAction.current() == .openNewCanvas
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard let action = LaunchAction.actionToPerformOnReopen(hasVisibleWindows: flag) else {
            return true
        }

        performLaunchAction(action)
        return false
    }

    @MainActor
    private func performLaunchAction(_ launchAction: LaunchAction) {
        Self.logger.info("Executing launch action: \(launchAction.rawValue, privacy: .public)")
        switch launchAction {
        case .openNewCanvas:
            NSDocumentController.shared.newDocument(nil)
            NSApp.activate(ignoringOtherApps: true)
        case .openImageBrowser:
            ImageBrowserWindowController.shared.show()
        case .openFileSelection:
            NSApp.activate(ignoringOtherApps: true)
            NSDocumentController.shared.openDocument(nil)
        case .doNothing:
            break
        }
    }
}
