import SwiftUI

struct ResultsView: View {
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var router: AppRouter
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let result: RunResult
    @State private var shownStars = 0

    private var isLastLevel: Bool { result.level >= LevelData.count }

    /// Only with the next-goal experiment on; nil when every upgrade is maxed.
    private var goal: UpgradeGoal? {
        guard Experiments.isOn(.nextGoal) else { return nil }
        return UpgradeGoal.next(coins: store.data.coins, level: { store.level(of: $0) })
    }

    var body: some View {
        ZStack {
            NeonBackdrop().opacity(UITheme.neon ? 0.5 : 1)
            VStack(spacing: 18) {
                Spacer()
                Text(result.wave == nil ? "LEVEL \(result.level)" : "LAST STAND")
                    .font(.neon(.headline, weight: .bold))
                    .tracking(3)
                    .foregroundStyle(.white.opacity(0.7))
                GlowTitle(text: result.won ? (UITheme.neon ? "SECTOR CLEAR" : "VICTORY") : (UITheme.neon ? "SQUAD LOST" : "DEFEAT"),
                          color: result.won ? (UITheme.neon ? .neonCyan : .neonGold) : .neonRed, size: 42, ribbon: true)
                    .accessibilityAddTraits(.isHeader)

                if result.won {
                    HStack(spacing: 14) {
                        ForEach(0..<3, id: \.self) { i in
                            Image(systemName: i < shownStars ? "star.fill" : "star")
                                .font(.system(size: 46, weight: .bold))
                                .foregroundStyle(i < shownStars ? Color.neonGold : Color.white.opacity(0.2))
                                .shadow(color: i < shownStars ? .neonGold : .clear, radius: 10)
                                .scaleEffect(i < shownStars ? 1 : 0.8)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(result.stars) of 3 stars")
                }

                if let wave = result.wave {
                    waveCard(wave)
                }

                if let line = result.nearMissLine {
                    nearMissCard(line)
                }

                VStack(spacing: 10) {
                    statRow("Coins earned", "+\(result.coins)", .neonGold)
                    statRow(UITheme.neon ? "Aliens destroyed" : "Horde defeated", "\(result.kills)", .neonMagenta)
                    statRow("Squad remaining", "\(result.squadLeft)", .neonCyan)
                }
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 16).fill(Color.panel.opacity(0.92)))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(UITheme.neon ? Color.neonPurple.opacity(0.5) : Color.panelEdge, lineWidth: UITheme.neon ? 1 : 2.5))

                if let goal { goalCard(goal) }

                Spacer()
                VStack(spacing: 12) {
                    if result.won {
                        Button {
                            AudioManager.shared.play(.uiTap)
                            router.go(.shop(next: isLastLevel ? nil : result.level + 1))
                        } label: { Label(isLastLevel ? "Upgrade Bay" : "Continue", systemImage: "arrow.right") }
                        .buttonStyle(NeonButtonStyle(color: .neonCyan, filled: true))
                        Button {
                            AudioManager.shared.play(.uiTap)
                            router.play(result.level)
                        } label: { Label("Replay", systemImage: "arrow.counterclockwise") }
                        .buttonStyle(NeonButtonStyle(color: .neonMagenta))
                    } else {
                        Button {
                            AudioManager.shared.play(.uiTap)
                            if result.wave != nil { router.playLastStand() } else { router.play(result.level) }
                        } label: { Label("Retry", systemImage: "arrow.counterclockwise") }
                        .buttonStyle(NeonButtonStyle(color: .neonCyan, filled: true))
                        Button {
                            AudioManager.shared.play(.uiTap)
                            router.go(.shop(next: result.wave == nil ? result.level : nil))
                        } label: { Label("Upgrade Squad", systemImage: "cart.fill") }
                        .buttonStyle(NeonButtonStyle(color: .neonGold, filled: goal?.affordable == true))
                    }
                    Button {
                        AudioManager.shared.play(.uiTap)
                        router.go(.map)
                    } label: { Label("Level Map", systemImage: "map.fill") }
                    .buttonStyle(NeonButtonStyle(color: .neonPurple))
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
        .task {
            guard result.won else { return }
            if reduceMotion { shownStars = result.stars; return }
            for i in 1...max(result.stars, 1) where i <= result.stars {
                try? await Task.sleep(for: .milliseconds(300))
                withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) { shownStars = i }
                AudioManager.shared.play(.gateBreak)
            }
        }
    }

    /// Last Stand: the wave reached stands where the stars would be.
    private func waveCard(_ wave: Int) -> some View {
        VStack(spacing: 4) {
            Text("REACHED")
                .font(.neon(.caption, weight: .bold))
                .tracking(2)
                .foregroundStyle(.white.opacity(0.7))
            GlowTitle(text: "WAVE \(wave)", color: .neonMagenta, size: 38)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Reached wave \(wave)")
    }

    private func nearMissCard(_ line: String) -> some View {
        VStack(spacing: 8) {
            Text(line)
                .font(.neon(.headline, weight: .bold))
                .foregroundStyle(.white)
            if let boss = result.bossLine {
                Text(boss)
                    .font(.neon(.subheadline, weight: .semibold))
                    .foregroundStyle(Color.neonGold)
            }
            ProgressView(value: min(result.progress, 0.99))
                .tint(Color.neonCyan)
                .accessibilityHidden(true)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.panel.opacity(0.92)))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(UITheme.neon ? Color.neonPurple.opacity(0.5) : Color.panelEdge, lineWidth: UITheme.neon ? 1 : 2.5))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([line, result.bossLine].compactMap { $0 }.joined(separator: ". "))
    }

    private func goalCard(_ goal: UpgradeGoal) -> some View {
        VStack(spacing: 8) {
            Label(goal.line, systemImage: goal.kind.symbol)
                .font(.neon(.subheadline, weight: .bold))
                .foregroundStyle(goal.affordable ? Color.neonGold : .white)
                .fixedSize(horizontal: false, vertical: true)
            if !goal.affordable {
                ProgressView(value: goal.fraction)
                    .tint(Color.neonGold)
                    .accessibilityHidden(true)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.panel.opacity(0.92)))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(UITheme.neon ? Color.neonPurple.opacity(0.5) : Color.panelEdge, lineWidth: UITheme.neon ? 1 : 2.5))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(goal.line)
    }

    private func statRow(_ title: String, _ value: String, _ color: Color) -> some View {
        HStack {
            Text(title).font(.neon(.body, weight: .semibold)).foregroundStyle(.white.opacity(0.8))
            Spacer()
            Text(value).font(.neon(.title3)).monospacedDigit().foregroundStyle(color)
        }
        .accessibilityElement(children: .combine)
    }
}
