//
//  LaunchSettingsTests.swift
//  PixDeluxeTests
//

import Foundation
import Testing
@testable import PixDeluxe

struct LaunchSettingsTests {
    private func makeIsolatedDefaults() -> (suiteName: String, defaults: UserDefaults) {
        let suiteName = "com.theblifemovement.PixDeluxe.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        return (suiteName, defaults)
    }

    @Test("Defaults to openNewCanvas when unset with Open Pixel Editor label")
    func defaultsToOpenNewCanvas() {
        let (suiteName, defaults) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let resolved = LaunchAction.current(from: defaults)
        #expect(resolved == .openNewCanvas)
        #expect(resolved.displayName == "Open Pixel Editor")
    }

    @Test("Falls back to openNewCanvas for unknown stored value")
    func unknownStoredValueFallsBackToDefault() {
        let (suiteName, defaults) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        defaults.set("Unrecognized Action", forKey: LaunchAction.userDefaultsKey)
        #expect(LaunchAction.current(from: defaults) == .openNewCanvas)
    }

    @Test("Persists and resolves all LaunchAction cases")
    func persistenceRoundTrip() {
        let (suiteName, defaults) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        for action in LaunchAction.allCases {
            defaults.set(action.rawValue, forKey: LaunchAction.userDefaultsKey)
            #expect(LaunchAction.current(from: defaults) == action)
        }
    }

    @Test("Launch action resolution respects default launch, open documents, and tests")
    func launchActionGating() {
        let (suiteName, defaults) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        // Default unset
        #expect(
            LaunchAction.actionToPerformOnLaunch(
                isDefaultLaunch: true,
                hasOpenDocuments: false,
                isRunningTests: false,
                defaults: defaults
            ) == .openNewCanvas
        )

        // Configured preference honored on default launch
        defaults.set(LaunchAction.openImageBrowser.rawValue, forKey: LaunchAction.userDefaultsKey)
        #expect(
            LaunchAction.actionToPerformOnLaunch(
                isDefaultLaunch: true,
                hasOpenDocuments: false,
                isRunningTests: false,
                defaults: defaults
            ) == .openImageBrowser
        )

        // Non-default launch (e.g. Finder double-click or ADFinder Edit in PixDeluxe) skips action
        #expect(
            LaunchAction.actionToPerformOnLaunch(
                isDefaultLaunch: false,
                hasOpenDocuments: false,
                isRunningTests: false,
                defaults: defaults
            ) == nil
        )

        // Restored or already-open document skips action
        #expect(
            LaunchAction.actionToPerformOnLaunch(
                isDefaultLaunch: true,
                hasOpenDocuments: true,
                isRunningTests: false,
                defaults: defaults
            ) == nil
        )

        // Automated tests skip action
        #expect(
            LaunchAction.actionToPerformOnLaunch(
                isDefaultLaunch: true,
                hasOpenDocuments: false,
                isRunningTests: true,
                defaults: defaults
            ) == nil
        )
    }

    @Test("Dock reopen action only fires when no windows are visible")
    func reopenActionGating() {
        let (suiteName, defaults) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        for action in LaunchAction.allCases {
            defaults.set(action.rawValue, forKey: LaunchAction.userDefaultsKey)
            #expect(LaunchAction.actionToPerformOnReopen(hasVisibleWindows: true, defaults: defaults) == nil)
            #expect(LaunchAction.actionToPerformOnReopen(hasVisibleWindows: false, defaults: defaults) == action)
        }
    }
}
