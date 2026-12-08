import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var router: AppRouter
    @State private var didBoot = false

    var body: some View {
        ZStack {
            Color.night.ignoresSafeArea()
            switch router.screen {
            case .title:
                TitleView().transition(.opacity)
            case .map:
                LevelMapView().transition(.opacity)
            case .game(let level):
                GameContainerView(level: level, autoplay: router.autoplay)
                    .id(router.runID)
                    .transition(.opacity)
            case .lastStand:
                GameContainerView(level: LastStandWave.base.number, autoplay: router.autoplay, lastStand: true)
                    .id(router.runID)
                    .transition(.opacity)
            case .results(let result):
                ResultsView(result: result).transition(.opacity)
            case .shop(let next):
                ShopView(nextLevel: next).transition(.opacity)
            }
        }
        .overlay(alignment: .bottom) { toastView }
        .sheet(isPresented: $router.showSettings) { SettingsView() }
        .onAppear(perform: boot)
        .onChange(of: store.data.settings) { _, settings in apply(settings) }
    }

    @ViewBuilder
    private var toastView: some View {
        if let toast = router.toast {
            HStack(spacing: 12) {
                Text(toast.message).font(.neon(.subheadline, weight: .semibold)).foregroundStyle(.white)
                Spacer(minLength: 8)
                if let title = toast.actionTitle {
                    Button(title) {
                        router.toastAction?()
                        router.toast = nil
                    }
                    .font(.neon(.subheadline))
                    .foregroundStyle(Color.neonGold)
                    .frame(minWidth: 44, minHeight: 44)
                }
            }
            .padding(.horizontal, 16)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.panel))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.neonGold.opacity(0.6)))
            .padding()
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    private func boot() {
        guard !didBoot else { return }
        didBoot = true
        let options = LaunchOptions.current
        if options.resetProgress { _ = store.resetProgress() }
        if options.unlockAll { store.unlockAll() }
        if options.maxUpgrades { store.maxUpgrades() }
        if options.progression, let level = options.level { store.applyProgression(level: level) }
        router.autoplay = options.autoplay
        apply(store.data.settings)
        AudioManager.shared.start()

        if let level = options.level {
            // `-screen map -level N`: the map, scrolled to level N (screenshot runs).
            if options.screen == "map" { store.setCurrentLevel(level); router.screen = .map; return }
            router.play(level)
            return
        }
        switch options.screen {
        case "map": router.screen = .map
        case "shop": router.screen = .shop(next: store.data.currentLevel)
        case "settings": router.showSettings = true
        case "laststand" where Experiments.isOn(.lastStand): router.playLastStand()
        case "results":
            router.screen = .results(RunResult(level: 3, won: true, stars: 2, coins: 184, squadLeft: 27, kills: 70))
        default: router.screen = .title
        }
    }

    private func apply(_ settings: GameSettings) {
        AudioManager.shared.soundEnabled = settings.sound
        AudioManager.shared.musicEnabled = settings.music
        Haptics.shared.enabled = settings.haptics
    }
}
