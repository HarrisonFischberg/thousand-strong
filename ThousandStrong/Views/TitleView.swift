import SwiftUI

struct TitleView: View {
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var router: AppRouter
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    var body: some View {
        ZStack {
            NeonBackdrop()
            VStack(spacing: 14) {
                HStack {
                    CoinBadge(coins: store.data.coins)
                    Spacer()
                    IconButton(symbol: "gearshape.fill", label: "Settings") { router.showSettings = true }
                }
                Spacer()
                VStack(spacing: 0) {
                    GlowTitle(text: "THOUSAND", color: .neonMagenta, size: 68)
                    GlowTitle(text: "STRONG", color: .neonCyan, size: 68)
                }
                .scaleEffect(pulse ? 1.03 : 1)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Thousand Strong")
                .accessibilityAddTraits(.isHeader)
                Text("Hold the road. Grow your army.")
                    .font(.neon(.subheadline, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.75))
                Spacer()
                Spacer()
                VStack(spacing: 12) {
                    Button {
                        AudioManager.shared.play(.uiTap)
                        router.play(store.data.currentLevel)
                    } label: {
                        Label("Play Level \(store.data.currentLevel)", systemImage: "play.fill")
                    }
                    .buttonStyle(NeonButtonStyle(color: .neonCyan, filled: true))
                    .accessibilityHint("Starts the next level right away")

                    HStack(spacing: 12) {
                        Button {
                            AudioManager.shared.play(.uiTap)
                            router.go(.map)
                        } label: { Label("Levels", systemImage: "map.fill") }
                        .buttonStyle(NeonButtonStyle(color: .neonMagenta))

                        Button {
                            AudioManager.shared.play(.uiTap)
                            router.go(.shop(next: nil))
                        } label: { Label("Shop", systemImage: "cart.fill") }
                        .buttonStyle(NeonButtonStyle(color: .neonGold))
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { pulse = true }
        }
    }
}
