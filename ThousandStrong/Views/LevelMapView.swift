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
        .safeAreaInset(edge: .bottom) {
            if LastStandWave.isAvailable(flagOn: Experiments.isOn(.lastStand), levelTwentyStars: store.stars(for: LevelData.handmadeCount),
                                         unlockAll: LaunchOptions.current.unlockAll) {
                lastStandButton
            }
        }
        .background(NeonBackdrop().opacity(UITheme.neon ? 0.35 : 1))
    }

    /// Last Stand (experiment): endless waves once the campaign is done. Pinned under the level
    /// list so it is in reach wherever the map is scrolled.
    private var lastStandButton: some View {
        VStack(spacing: 6) {
            Button {
                AudioManager.shared.play(.uiTap)
                router.playLastStand()
            } label: { Label("LAST STAND", systemImage: "flame.fill") }
            .buttonStyle(NeonButtonStyle(color: .neonMagenta, filled: true))
            .accessibilityLabel("Last Stand")
            .accessibilityHint("Endless waves. How long can you hold?")
            Text("Endless waves. How long can you hold?")
                .font(.neon(.caption, weight: .semibold))
                .foregroundStyle(.white.opacity(0.85))
                .shadow(color: UITheme.neon ? .clear : Color.ink, radius: 0, y: 1)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 24)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .background(
            LinearGradient(colors: [.clear, Color.night.opacity(0.85)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
        )
    }

    private var header: some View {
        HStack {
            IconButton(symbol: "chevron.left", label: "Back to title") { router.go(.title) }
            Spacer()
            GlowTitle(text: UITheme.neon ? "SECTOR MAP" : "LEVELS", color: .neonMagenta, size: 26, style: .title2, ribbon: true)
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
        .stroke(UITheme.neon ? Color.neonPurple.opacity(0.6) : Color.white.opacity(0.9),
                style: StrokeStyle(lineWidth: UITheme.neon ? 3 : 6, lineCap: .round, dash: UITheme.neon ? [6, 8] : [2, 12]))
        .shadow(color: UITheme.neon ? .neonPurple : Color.ink.opacity(0.5), radius: UITheme.neon ? 6 : 0, y: UITheme.neon ? 0 : 2)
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
                if UITheme.neon {
                    neonDisc(n, def: def, unlocked: unlocked, color: color, diameter: diameter)
                } else {
                    toyDisc(n, def: def, unlocked: unlocked, stars: stars, diameter: diameter)
                }
                HStack(spacing: 2) {
                    ForEach(0..<3, id: \.self) { i in
                        Image(systemName: i < stars ? "star.fill" : "star")
                            .font(.system(size: UITheme.neon ? 11 : 13, weight: .bold))
                            .foregroundStyle(i < stars ? Color.neonGold : Color.white.opacity(UITheme.neon ? 0.25 : 0.6))
                            .shadow(color: UITheme.neon ? .clear : Color.ink, radius: 0, y: 1)
                    }
                }
            }
            .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.plain)
        .disabled(!unlocked)
        .accessibilityLabel(accessibilityText(n, def: def, unlocked: unlocked, stars: stars))
    }

    private func toyDisc(_ n: Int, def: LevelDef, unlocked: Bool, stars: Int, diameter: CGFloat) -> some View {
        let base: Color = !unlocked ? Color(white: 0.55) : def.isBossLevel ? UITheme.glossy(.neonRed)
            : stars > 0 ? UITheme.glossy(.neonCyan) : UITheme.glossy(.neonMagenta)
        let current = n == store.data.currentLevel
        return ZStack {
            Circle().fill(Color.ink).offset(y: 4)
            Circle().fill(LinearGradient(colors: [base.blend(.white, 0.35), base], startPoint: .top, endPoint: .bottom))
            Circle().inset(by: 6).trim(from: 0.55, to: 0.95).stroke(.white.opacity(0.45), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            Circle().stroke(current ? Color.white : Color.ink, lineWidth: current ? 5 : 3)
            if current { Circle().inset(by: -4).stroke(Color.ink, lineWidth: 3) }
            if unlocked {
                VStack(spacing: -2) {
                    if def.isBossLevel {
                        Image(systemName: "crown.fill").font(.system(size: 14, weight: .black)).foregroundStyle(Color.neonGold)
                            .shadow(color: Color.ink, radius: 0, y: 1.5)
                    }
                    ChunkyText(text: "\(n)", size: 24, style: .title3)
                }
            } else {
                Image(systemName: "lock.fill").font(.system(size: 20, weight: .black)).foregroundStyle(.white)
                    .shadow(color: Color.ink, radius: 0, y: 1.5)
            }
        }
        .frame(width: diameter, height: diameter)
    }

    private func neonDisc(_ n: Int, def: LevelDef, unlocked: Bool, color: Color, diameter: CGFloat) -> some View {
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
    }

    private func accessibilityText(_ n: Int, def: LevelDef, unlocked: Bool, stars: Int) -> String {
        var text = "Level \(n)"
        if let boss = def.boss { text += ", boss: \(boss.displayName)" }
        text += unlocked ? ", \(stars) of 3 stars" : ", locked"
        return text
    }
}
