import Foundation
import SwiftUI

/// One case per App Evolve iteration. Each flag is OFF for App Store users no matter what;
/// test builds (Debug or TestFlight) can turn flags on from Settings (long-press the version row)
/// or with the launch argument `-evolve_all YES`.
enum Experiment: String, CaseIterable, Identifiable {
    case reinforcements = "exp_reinforcements"
    case lastStand = "exp_last_stand"
    case killTicker = "exp_kill_ticker"
    case hazardTelegraph = "exp_hazard_telegraph"
    case nextGoal = "exp_next_goal"
    case airStrike = "exp_air_strike"

    var id: String { rawValue }
    var title: String {
        switch self {
        case .reinforcements: return "Reinforcements after repeat losses"
        case .lastStand: return "Last Stand endless mode"
        case .killTicker: return "Kill counter on the HUD"
        case .hazardTelegraph: return "Minus tiles warn before you hit them"
        case .nextGoal: return "Next upgrade goal on results"
        case .airStrike: return "Air strike crate"
        }
    }
}

enum Experiments {
    /// A separate suite so clearing overrides can never touch the player's save.
    /// Unit tests get their own suite so they never read, or wipe, the toggles a tester set in the app.
    private static let store = UserDefaults(suiteName: ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
                                            ? "evolve.experiments.tests" : "evolve.experiments")!

    static var canOverride: Bool {
        #if DEBUG
        true
        #else
        Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
        #endif
    }

    private static let allFromLaunch = ProcessInfo.processInfo.arguments.contains("-evolve_all")

    static func isOn(_ e: Experiment) -> Bool {
        guard canOverride else { return false }
        if allFromLaunch { return true }
        return store.bool(forKey: e.rawValue)
    }

    static func set(_ e: Experiment, _ on: Bool) { store.set(on, forKey: e.rawValue) }
    static func setAll(_ on: Bool) { Experiment.allCases.forEach { set($0, on) } }
}

/// Hidden screen for test builds only.
struct ExperimentsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var refresh = 0

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Experiment.allCases) { e in
                        Toggle(e.title, isOn: Binding(get: { _ = refresh; return Experiments.isOn(e) },
                                                      set: { Experiments.set(e, $0); refresh += 1 }))
                    }
                } footer: {
                    Text("Changes apply to the next level you start.")
                }
                Section {
                    Button("Turn all ON") { Experiments.setAll(true); refresh += 1 }
                    Button("Reset", role: .destructive) { Experiments.setAll(false); refresh += 1 }
                }
            }
            .navigationTitle("Experiments")
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
