import SwiftUI

/// Third-party art used by the 3D renderer. Both packs are CC0; credit is given anyway.
struct CreditsView: View {
    @Environment(\.dismiss) private var dismiss

    private let entries: [(title: String, author: String, use: String, license: String)] = [
        ("Animated Characters Protagonists", "Kenney (www.kenney.nl)",
         "Squad soldiers, horde, brute and colossus models and animations, recolored", "CC0 1.0"),
        ("Animated Monsters", "Quaternius",
         "Dragon and slime boss models", "CC0 1.0"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                GlowTitle(text: "CREDITS", color: .neonGold, size: 26, style: .title2, ribbon: true)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                IconButton(symbol: "xmark", label: "Close credits") { dismiss() }
            }
            .padding(20)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(entries, id: \.title) { e in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(e.title).font(.neon(.headline, weight: .bold)).foregroundStyle(.white)
                            Text(e.author).font(.neon(.subheadline, weight: .semibold)).foregroundStyle(Color.neonCyan)
                            Text(e.use).font(.neon(.footnote, weight: .medium)).foregroundStyle(.white.opacity(0.7))
                            Text("License: \(e.license)").font(.neon(.footnote, weight: .medium)).foregroundStyle(.white.opacity(0.7))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color.panel))
                        .accessibilityElement(children: .combine)
                    }
                    Text("Code, textures, sounds and music are original to Thousand Strong (Rare Creatures LLC).")
                        .font(.neon(.footnote, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, 20)
            }
        }
        .background(Color.night.ignoresSafeArea())
        .presentationBackground(Color.night)
    }
}
