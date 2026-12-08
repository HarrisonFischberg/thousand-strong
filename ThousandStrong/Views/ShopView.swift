import SwiftUI

struct ShopView: View {
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var router: AppRouter
    let nextLevel: Int?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                IconButton(symbol: "chevron.left", label: "Back to level map") { router.go(.map) }
                Spacer()
                GlowTitle(text: "UPGRADE BAY", color: .neonGold, size: 26, style: .title2, ribbon: true)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            CoinBadge(coins: store.data.coins).padding(.vertical, 8)

            ScrollView {
                VStack(spacing: 10) {
                    sectionHeader("SQUAD UPGRADES")
                    ForEach(UpgradeKind.allCases) { kind in upgradeRow(kind) }
                    sectionHeader("WEAPONS")
                    ForEach(Weapon.allCases) { weapon in weaponRow(weapon) }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }

            if let nextLevel {
                Button {
                    AudioManager.shared.play(.uiTap)
                    store.setCurrentLevel(nextLevel)
                    router.play(nextLevel)
                } label: {
                    Label("Play Level \(nextLevel)", systemImage: "play.fill")
                }
                .buttonStyle(NeonButtonStyle(color: .neonCyan, filled: true))
                .padding(.horizontal, 24)
                .padding(.vertical, 10)
            }
        }
        .background(NeonBackdrop())
    }

    private func sectionHeader(_ text: String) -> some View {
        Text(text)
            .font(.neon(.caption, weight: .bold))
            .tracking(2)
            .foregroundStyle(UITheme.neon ? Color.neonMagenta : .white)
            .shadow(color: UITheme.neon ? .clear : Color.ink, radius: 0, x: 0, y: 1.5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)
            .accessibilityAddTraits(.isHeader)
    }

    private func upgradeRow(_ kind: UpgradeKind) -> some View {
        let level = store.level(of: kind)
        let cost = store.cost(of: kind)
        let affordable = cost.map { store.data.coins >= $0 } ?? false
        return HStack(spacing: 12) {
            Image(systemName: kind.symbol)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Color.neonCyan)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Color.neonCyan.opacity(0.12)))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(kind.title).font(.neon(.headline)).foregroundStyle(.white)
                if Experiments.isOn(.upgradePreview), level < UpgradeKind.maxLevel {
                    (Text(kind.previewValue(level: level)).foregroundStyle(.white.opacity(0.7))
                     + Text(" → ").foregroundStyle(.white.opacity(0.5))
                     + Text(kind.previewValue(level: level + 1)).foregroundStyle(Color.neonGold).fontWeight(.heavy)
                     + Text(" \(kind.previewNoun)").foregroundStyle(.white.opacity(0.7)))
                        .font(.neon(.caption, weight: .medium))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityHidden(true)   // the price button's label already says "from X to Y"
                } else {
                    Text(kind.effectDescription(level: level))
                        .font(.neon(.caption, weight: .medium))
                        .foregroundStyle(.white.opacity(0.7))
                }
                HStack(spacing: 3) {
                    ForEach(0..<UpgradeKind.maxLevel, id: \.self) { i in
                        Capsule().fill(i < level ? Color.neonCyan : Color.white.opacity(0.15))
                            .frame(width: 12, height: 5)
                    }
                }
                .accessibilityHidden(true)
            }
            Spacer(minLength: 4)
            Button {
                if store.buy(kind) { AudioManager.shared.play(.gateBreak) }
            } label: {
                Text(cost.map { "\($0)" } ?? "MAX")
                    .font(.neon(.subheadline))
                    .monospacedDigit()
                    .foregroundStyle(affordable ? Color.night : Color.white.opacity(0.6))
                    .frame(minWidth: 64, minHeight: 44)
                    .background(Capsule().fill(affordable ? Color.neonGold : Color.white.opacity(0.08)))
            }
            .disabled(!affordable)
            .accessibilityLabel(cost.map { c in
                if Experiments.isOn(.upgradePreview) {
                    return "Upgrade \(kind.title) for \(c) coins, from \(kind.previewValue(level: level)) to \(kind.previewValue(level: level + 1)) \(kind.previewNoun)"
                }
                return "Upgrade \(kind.title) for \(c) coins"
            } ?? "\(kind.title) maxed")
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.panel))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.panelEdge, lineWidth: UITheme.neon ? 1 : 2.5))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(kind.title), level \(level) of \(UpgradeKind.maxLevel)")
    }

    private func weaponRow(_ weapon: Weapon) -> some View {
        let owned = store.isUnlocked(weapon: weapon)
        let equipped = store.data.equippedWeapon == weapon
        let affordable = store.data.coins >= weapon.unlockCost
        return HStack(spacing: 12) {
            Image(systemName: weapon.symbol)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Color.neonMagenta)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Color.neonMagenta.opacity(0.12)))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(weapon.title).font(.neon(.headline)).foregroundStyle(.white)
                Text(weapon.blurb).font(.neon(.caption, weight: .medium)).foregroundStyle(.white.opacity(0.7))
            }
            Spacer(minLength: 4)
            Button {
                if owned { store.equip(weapon) } else if store.unlock(weapon) { AudioManager.shared.play(.gateBreak) }
                AudioManager.shared.play(.uiTap)
            } label: {
                Text(equipped ? "EQUIPPED" : owned ? "EQUIP" : "\(weapon.unlockCost)")
                    .font(.neon(.caption))
                    .monospacedDigit()
                    .foregroundStyle(equipped ? Color.neonCyan : (owned || affordable) ? Color.night : Color.white.opacity(0.6))
                    .frame(minWidth: 76, minHeight: 44)
                    .background(Capsule().fill(equipped ? Color.neonCyan.opacity(0.12) : owned ? Color.neonCyan : affordable ? Color.neonGold : Color.white.opacity(0.08)))
                    .overlay(Capsule().stroke(equipped ? Color.neonCyan : .clear))
            }
            .disabled(equipped || (!owned && !affordable))
            .accessibilityLabel(equipped ? "\(weapon.title) equipped" : owned ? "Equip \(weapon.title)" : "Unlock \(weapon.title) for \(weapon.unlockCost) coins")
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.panel))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(equipped ? Color.neonCyan.opacity(0.7) : Color.panelEdge, lineWidth: UITheme.neon ? 1 : 2.5))
    }
}
