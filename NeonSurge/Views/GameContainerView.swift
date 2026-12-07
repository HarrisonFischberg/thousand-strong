import SpriteKit
import SwiftUI

struct GameContainerView: View {
    @EnvironmentObject private var store: ProgressStore
    let level: Int
    let autoplay: Bool

    var body: some View {
        GameRunView(config: GameSession.config(level: level, store: store, autoplay: autoplay))
    }
}

private struct GameRunView: View {
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var router: AppRouter
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var session: GameSession
    private let level: Int

    init(config: RunConfig) {
        level = config.level.number
        _session = StateObject(wrappedValue: GameSession(config: config))
    }

    var body: some View {
        ZStack {
            if let art = session.art3D {
                Game3DView(session: session, art: art)
                    .ignoresSafeArea()
            } else {
                SpriteView(scene: session.scene,
                           preferredFramesPerSecond: 60,
                           options: [.ignoresSiblingOrder],
                           debugOptions: LaunchOptions.current.showStats ? [.showsFPS, .showsNodeCount, .showsDrawCount] : [])
                    .ignoresSafeArea()
                    .accessibilityLabel("Game field. Drag left or right to move the squad.")
            }

            HUDView(hud: session.hud, level: LevelData.level(level), showsBossBar: !session.scene.art.drawsBossHealthBar) { session.pause() }
                .opacity(session.isPaused ? 0 : 1)

            if session.isPaused {
                PauseOverlay(
                    resume: { session.resume() },
                    restart: { router.play(level) },
                    quit: { router.go(.map) })
                .transition(.opacity)
            }
        }
        .onAppear {
            store.setCurrentLevel(level)
            session.onFinish = { result in
                store.recordRun(level: result.level, won: result.won, stars: result.stars, coins: result.coins)
                router.go(.results(result))
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { session.pause() }
        }
    }
}

private struct HUDView: View {
    @ObservedObject var hud: HUDModel
    let level: LevelDef
    let showsBossBar: Bool
    let pause: () -> Void

    var body: some View {
        let s = hud.snapshot
        VStack(spacing: 8) {
            HStack(alignment: .center, spacing: 12) {
                IconButton(symbol: "pause.fill", label: "Pause", action: pause)
                VStack(spacing: 4) {
                    Text("LEVEL \(level.number)")
                        .font(.neon(.caption, weight: .heavy))
                        .tracking(2)
                        .foregroundStyle(.white)
                    ProgressView(value: s.progress)
                        .tint(.neonCyan)
                        .frame(maxWidth: 140)
                        .accessibilityLabel("Level progress")
                }
                .frame(maxWidth: .infinity)
                CoinBadge(coins: s.coins)
            }
            if showsBossBar, let name = s.bossName {
                VStack(spacing: 3) {
                    Text(name.uppercased())
                        .font(.neon(.caption, weight: .heavy))
                        .tracking(2)
                        .foregroundStyle(Color.neonRed)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.12))
                            Capsule().fill(LinearGradient(colors: [.neonRed, .neonMagenta], startPoint: .leading, endPoint: .trailing))
                                .frame(width: geo.size.width * s.bossHealth)
                        }
                    }
                    .frame(height: 10)
                    .overlay(Capsule().stroke(Color.neonRed.opacity(0.8), lineWidth: 1))
                    .shadow(color: .neonRed, radius: 6)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(name) health \(Int(s.bossHealth * 100)) percent")
            }
            HStack(spacing: 6) {
                ForEach(s.powers, id: \.self) { p in
                    Text(p)
                        .font(.neon(.caption2, weight: .bold))
                        .lineLimit(1)
                        .fixedSize()
                        .foregroundStyle(Color.night)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.neonGold))
                }
            }
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.top, 4)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

private struct PauseOverlay: View {
    let resume: () -> Void
    let restart: () -> Void
    let quit: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.65).ignoresSafeArea()
            VStack(spacing: 14) {
                GlowTitle(text: "PAUSED", color: .neonMagenta, size: 40)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, 10)
                Button { AudioManager.shared.play(.uiTap); resume() } label: { Label("Resume", systemImage: "play.fill") }
                    .buttonStyle(NeonButtonStyle(color: .neonCyan, filled: true))
                Button { AudioManager.shared.play(.uiTap); restart() } label: { Label("Restart", systemImage: "arrow.counterclockwise") }
                    .buttonStyle(NeonButtonStyle(color: .neonMagenta))
                Button { AudioManager.shared.play(.uiTap); quit() } label: { Label("Quit to Map", systemImage: "map.fill") }
                    .buttonStyle(NeonButtonStyle(color: .neonPurple))
            }
            .padding(28)
            .frame(maxWidth: 340)
        }
    }
}
