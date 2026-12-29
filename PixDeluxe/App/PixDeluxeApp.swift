//
//  PixDeluxeApp.swift
//  PixDeluxe
//
//  Created by Mario Esposito on 7/1/25.
//

import SwiftUI

@main
enum PixDeluxeAppLauncher {
    static func main() {
        if #available(macOS 15.0, *) {
            PixDeluxeModernApp.main()
        } else {
            PixDeluxeLegacyApp.main()
        }
    }
}

@available(macOS 15.0, *)
private struct PixDeluxeModernApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var updaterController = UpdaterController()

    var body: some Scene {
        DocumentGroup(newDocument: PixDeluxeDocument()) { file in
            ContentView(document: file.$document, fileURL: file.fileURL)
        }
        .defaultLaunchBehavior(.suppressed)
        .commands {
            PixDeluxeCommands(updaterController: updaterController)
        }

        SwiftUI.Settings {
            PreferencesView()
        }
    }
}

private struct PixDeluxeLegacyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var updaterController = UpdaterController()

    var body: some Scene {
        DocumentGroup(newDocument: PixDeluxeDocument()) { file in
            ContentView(document: file.$document, fileURL: file.fileURL)
        }
        .commands {
            PixDeluxeCommands(updaterController: updaterController)
        }

        SwiftUI.Settings {
            PreferencesView()
        }
    }
}

private struct PixDeluxeCommands: Commands {
    @ObservedObject var updaterController: UpdaterController

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About PixDeluxe") {
                AboutWindowController.shared.show()
            }
        }
        UtilitiesCommands()
        BrowserCommands()
        UpdaterCommands(updaterController: updaterController)
    }
}

/// A command set to add the "Open Image Browser" button to the File menu.
struct BrowserCommands: Commands {
    var body: some Commands {
        CommandGroup(after: .newItem) {
            Divider()
            Button("Open Image Browser...") {
                ImageBrowserWindowController.shared.show()
            }
            .keyboardShortcut("B", modifiers: [.command, .shift])
        }
    }
}
