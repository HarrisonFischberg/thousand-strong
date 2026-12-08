import SpriteKit
import SwiftUI

struct GameContainerView: View {
    @EnvironmentObject private var store: ProgressStore
    let level: Int
    let autoplay: Bool
    var lastStand = false

    var body: some View {
        GameRunView(config: lastStand ? GameSession.lastStandConfig(store: store, autoplay: autoplay)
                                       : GameSession.config(level: level, store: store, autoplay: autoplay))
    }
}

private struct GameRunView: View {
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var router: AppRouter
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var session: GameSession
    private let level: Int
    private let lastStand: Bool

    init(config: RunConfig) {
        level = config.level.number
        lastStand = config.lastStand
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

            if session.isPaused {
                PauseOverlay(
                    resume: { session.resume() },
                    restart: { lastStand ? router.playLastStand() : router.play(level) },
                    quit: { router.go(.map) })
                .transition(.opacity)
            }
        }
        .overlay { DragHintView(model: session.dragHint).opacity(session.isPaused ? 0 : 1) }
        // An overlay can't change the game view's size, whatever the HUD holds.
        .overlay {
            HUDView(hud: session.hud, level: LevelData.level(level), showsBossBar: !session.scene.art.drawsBossHealthBar) { session.pause() }
                .opacity(session.isPaused ? 0 : 1)
        }
        .onAppear {
            if lastStand {
                // Last Stand only pays coins: the campaign's level, stars and unlocks stay as they are.
                session.onFinish = { result in
                    store.recordRun(level: store.data.currentLevel, won: false, stars: 0, coins: result.coins)
                    router.go(.results(result))
                }
                return
            }
            store.setCurrentLevel(level)
            session.onFinish = { result in
                if Experiments.isOn(.reinforcements) { LossStreak.record(level: result.level, won: result.won) }
                store.recordRun(level: result.level, won: result.won, stars: result.stars, coins: result.coins)
                router.go(.results(result))
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { session.pause() }
        }
    }
}

/// "1,240 DOWN" under the HUD row; pops every 100 kills (static under Reduce Motion).
struct KillTicker: View {
    let kills: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pop = false

    /// Grouped with the player's locale ("1,240" / "1.240").
    static func text(_ kills: Int) -> String {
        kills.formatted(.number.grouping(.automatic)) + " DOWN"
    }

    var body: some View {
        Text(Self.text(kills))
            .font(.neon(.caption, weight: .heavy))
            .monospacedDigit()
            .tracking(1.5)
            .foregroundStyle(Color.neonGold)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .background(Capsule().fill(Color.black.opacity(0.62)))
            .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
            .scaleEffect(pop ? 1.15 : 1)
            .onChange(of: kills / 100) { _, hundreds in
                guard hundreds > 0, !reduceMotion else { return }
                withAnimation(.spring(response: 0.2, dampingFraction: 0.5)) { pop = true }
                Task {
                    try? await Task.sleep(for: .milliseconds(200))
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) { pop = false }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(kills) enemies down")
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
                // Level and progress sit on their own dark plate so the bar never reads as
                // cutting through the horde behind it.
                VStack(spacing: 5) {
                    Text(s.wave.map { "WAVE \($0)" } ?? "LEVEL \(level.number)")
                        .font(.neon(.caption, weight: .heavy))
                        .tracking(2)
                        .foregroundStyle(.white)
                    ProgressView(value: s.progress)
                        .tint(.neonCyan)
                        .frame(width: 120)
                        .accessibilityLabel(s.wave == nil ? "Level progress" : "Wave progress")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(Capsule().fill(Color.black.opacity(0.62)))
                .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
                .frame(maxWidth: .infinity)
                CoinBadge(coins: s.coins)
            }
            if let kills = s.kills { KillTicker(kills: kills) }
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
            // Chips wrap onto a second row instead of widening the screen (a too-wide HUD used to
            // stretch the whole game view and reflow the 3D bridge).
            ChipFlow(spacing: 6) {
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
        // A dark scrim under the status bar and HUD row: the 3D scene fades into the night sky
        // there instead of the horde running under the controls.
        .background(alignment: .top) {
            LinearGradient(colors: [Color.black.opacity(0.78), Color.black.opacity(0.45), .clear],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 150)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// Lays chips out left to right, wrapping to a new centred row when the width runs out.
private struct ChipFlow: Layout {
    var spacing: CGFloat

    private func rows(_ sizes: [CGSize], width: CGFloat) -> [[Int]] {
        var rows: [[Int]] = [[]]
        var x: CGFloat = 0
        for (i, s) in sizes.enumerated() {
            if !rows[rows.count - 1].isEmpty, x + spacing + s.width > width {
                rows.append([])
                x = 0
            }
            x += (rows[rows.count - 1].isEmpty ? 0 : spacing) + s.width
            rows[rows.count - 1].append(i)
        }
        return rows
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let r = rows(sizes, width: width)
        let height = r.reduce(0) { $0 + ($1.map { sizes[$0].height }.max() ?? 0) } + spacing * CGFloat(max(r.count - 1, 0))
        return CGSize(width: proposal.width ?? (sizes.map(\.width).max() ?? 0), height: sizes.isEmpty ? 0 : height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        var y = bounds.minY
        for row in rows(sizes, width: bounds.width) {
            let rowWidth = row.reduce(0) { $0 + sizes[$1].width } + spacing * CGFloat(max(row.count - 1, 0))
            var x = bounds.midX - rowWidth / 2
            let h = row.map { sizes[$0].height }.max() ?? 0
            for i in row {
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(sizes[i]))
                x += sizes[i].width + spacing
            }
            y += h + spacing
        }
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
