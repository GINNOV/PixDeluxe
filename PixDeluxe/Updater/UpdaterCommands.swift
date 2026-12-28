//
//  UpdaterCommands.swift
//  PixDeluxe
//

import SwiftUI

struct UpdaterCommands: Commands {
    @ObservedObject private var updaterController: UpdaterController

    init(updaterController: UpdaterController) {
        self._updaterController = ObservedObject(wrappedValue: updaterController)
    }

    var body: some Commands {
        CommandGroup(after: .appInfo) {
            Button("Check for Updates...") {
                updaterController.checkForUpdates()
            }
            .disabled(!updaterController.canCheckForUpdates)
        }
    }
}
