//
//  PixDeluxeApp.swift
//  PixDeluxe
//
//  Created by Mario Esposito on 7/1/25.
//

import SwiftUI

@main
struct PixDeluxeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var updaterController = UpdaterController()

    var body: some Scene {
        DocumentGroup(newDocument: PixDeluxeDocument()) { file in
            ContentView(document: file.$document, fileURL: file.fileURL)
        }
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About PixDeluxe") {
                    AboutWindowController.shared.show()
                }
            }
            UtilitiesCommands()
            BrowserCommands()
            UpdaterCommands(updaterController: updaterController)
        }

        SwiftUI.Settings {
            PreferencesView()
        }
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
