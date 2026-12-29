//
//  Settings.swift
//  PixDeluxe
//
//  Created by Mario Esposito on 7/8/25.
//

import Foundation
import SwiftUI

/// An enumeration of possible actions the app can take on launch.
enum LaunchAction: String, CaseIterable, Identifiable {
    case openNewCanvas = "New Pixel Canvas"
    case openImageBrowser = "Open Image Browser"
    case openFileSelection = "Show Open Dialog"
    case doNothing = "Do Nothing"

    static let userDefaultsKey = "launchAction"
    static let defaultAction: LaunchAction = .openNewCanvas

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .openNewCanvas:
            return "Open Pixel Editor"
        case .openImageBrowser:
            return "Open Image Browser"
        case .openFileSelection:
            return "Show Open Dialog"
        case .doNothing:
            return "Do Nothing"
        }
    }

    static func current(from defaults: UserDefaults = .standard) -> LaunchAction {
        guard let rawValue = defaults.string(forKey: userDefaultsKey),
              let action = LaunchAction(rawValue: rawValue) else {
            return defaultAction
        }
        return action
    }

    static func actionToPerformOnLaunch(
        isDefaultLaunch: Bool,
        hasOpenDocuments: Bool,
        isRunningTests: Bool,
        defaults: UserDefaults = .standard
    ) -> LaunchAction? {
        guard !isRunningTests, isDefaultLaunch, !hasOpenDocuments else {
            return nil
        }
        return current(from: defaults)
    }

    static func actionToPerformOnReopen(
        hasVisibleWindows: Bool,
        defaults: UserDefaults = .standard
    ) -> LaunchAction? {
        guard !hasVisibleWindows else {
            return nil
        }
        return current(from: defaults)
    }
}
