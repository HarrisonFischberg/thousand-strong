import SwiftUI

@main
struct ThousandStrongApp: App {
    @StateObject private var store = ProgressStore()
    @StateObject private var router = AppRouter()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(router)
                .preferredColorScheme(.dark)
                .statusBarHidden()
        }
    }
}

enum Screen: Equatable {
    case title
    case map
    case game(level: Int)
    /// Last Stand endless mode (experiment `exp_last_stand`).
    case lastStand
    case results(RunResult)
    case shop(next: Int?)
}

@MainActor
final class AppRouter: ObservableObject {
    @Published var screen: Screen = .title
    @Published var showSettings = false
    @Published var runID = UUID()
    @Published var toast: ToastData?
    var toastAction: (() -> Void)?
    var autoplay = false

    func go(_ screen: Screen) {
        withAnimation(.easeInOut(duration: 0.2)) { self.screen = screen }
    }

    func play(_ level: Int) {
        runID = UUID()
        go(.game(level: level))
    }

    func playLastStand() {
        runID = UUID()
        go(.lastStand)
    }

    func showToast(_ message: String, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        let t = ToastData(message: message, actionTitle: actionTitle)
        toastAction = action
        toast = t
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(6))
            if self.toast == t { self.toast = nil; self.toastAction = nil }
        }
    }
}
