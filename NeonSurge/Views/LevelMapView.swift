import SwiftUI

struct LevelMapView: View {
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var router: AppRouter

    private let rowHeight: CGFloat = 104
    private let pattern: [CGFloat] = [0.5, 0.76, 0.5, 0.24]

    var body: some View {
        VStack(spacing: 0) {
            header
            GeometryReader { geo in
                ScrollViewReader { proxy in
                    ScrollView {
                        ZStack(alignment: .topLeading) {
                            path(width: geo.size.width)
                            ForEach(1...LevelData.count, id: \.self) { n in
                                node(n)
                                    .position(point(n, width: geo.size.width))
                                    .id(n)
                            }
                        }
                        .frame(width: geo.size.width, height: rowHeight * CGFloat(LevelData.count) + 40)
                    }
                    .onAppear { proxy.scrollTo(store.data.currentLevel, anchor: .center) }
                }
            }
        }
        .background(NeonBackdrop().opacity(0.35))
    }

    private var header: some View {
        HStack {
            IconButton(symbol: "chevron.left", label: "Back to title") { router.go(.title) }
            Spacer()
            GlowTitle(text: "SECTOR MAP", color: .neonMagenta, size: 26, style: .title2)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            IconButton(symbol: "cart.fill", label: "Shop", color: .neonGold) { router.go(.shop(next: nil)) }
        }
        .overlay(alignment: .bottom) {
            CoinBadge(coins: store.data.coins).offset(y: 44)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 44)
    }

    private func point(_ n: Int, width: CGFloat) -> CGPoint {
        CGPoint(x: width * pattern[(n - 1) % pattern.count], y: CGFloat(n - 1) * rowHeight + 60)
    }

    private func path(width: CGFloat) -> some View {
        Path { p in
            p.move(to: point(1, width: width))
            for n in 2...LevelData.count { p.addLine(to: point(n, width: width)) }
        }
        .stroke(Color.neonPurple.opacity(0.6), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [6, 8]))
        .shadow(color: .neonPurple, radius: 6)
        .accessibilityHidden(true)
    }

    private func node(_ n: Int) -> some View {
        let def = LevelData.level(n)
        let unlocked = store.isUnlocked(level: n)
        let stars = store.stars(for: n)
        let color: Color = def.isBossLevel ? .neonRed : (stars > 0 ? .neonCyan : .neonMagenta)
        let diameter: CGFloat = def.isBossLevel ? 74 : 60
        return Button {
            AudioManager.shared.play(.uiTap)
            store.setCurrentLevel(n)
            router.play(n)
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    Circle().fill(Color.panel)
                    Circle().stroke(unlocked ? color : Color.gray.opacity(0.5), lineWidth: n == store.data.currentLevel ? 4 : 2.5)
                    if unlocked {
                        VStack(spacing: 0) {
                            if def.isBossLevel {
                                Image(systemName: "burst.fill").font(.system(size: 14, weight: .bold)).foregroundStyle(color)
                            }
                            Text("\(n)").font(.neon(.title3, weight: .black)).foregroundStyle(.white)
                        }
                    } else {
                        Image(systemName: "lock.fill").foregroundStyle(.gray)
                    }
                }
                .frame(width: diameter, height: diameter)
                .shadow(color: unlocked ? color.opacity(0.8) : .clear, radius: 10)
                HStack(spacing: 2) {
                    ForEach(0..<3, id: \.self) { i in
                        Image(systemName: i < stars ? "star.fill" : "star")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(i < stars ? Color.neonGold : Color.white.opacity(0.25))
                    }
                }
            }
            .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.plain)
        .disabled(!unlocked)
        .accessibilityLabel(accessibilityText(n, def: def, unlocked: unlocked, stars: stars))
    }

    private func accessibilityText(_ n: Int, def: LevelDef, unlocked: Bool, stars: Int) -> String {
        var text = "Level \(n)"
        if let boss = def.boss { text += ", boss: \(boss.displayName)" }
        text += unlocked ? ", \(stars) of 3 stars" : ", locked"
        return text
    }
}
