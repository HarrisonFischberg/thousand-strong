import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var router: AppRouter
    @Environment(\.dismiss) private var dismiss
    @State private var showCredits = false
    @State private var showExperiments = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                GlowTitle(text: "SETTINGS", color: .neonMagenta, size: 26, style: .title2, ribbon: true)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                IconButton(symbol: "xmark", label: "Close settings") { dismiss() }
            }
            .padding(20)

            ScrollView {
                VStack(spacing: 12) {
                    toggle("Sound Effects", "speaker.wave.2.fill", binding(\.sound))
                    toggle("Music", "music.note", binding(\.music))
                    toggle("Haptics", "iphone.radiowaves.left.and.right", binding(\.haptics))

                    Text("Shake and flash effects follow the system Reduce Motion setting.")
                        .font(.neon(.footnote, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 4)

                    Button { showCredits = true } label: {
                        Label("Credits", systemImage: "heart.text.square")
                    }
                    .buttonStyle(NeonButtonStyle(color: .neonGold))
                    .padding(.top, 8)

                    Button(role: .destructive) {
                        let progress = store
                        let backup = progress.resetProgress()
                        dismiss()
                        router.go(.title)
                        router.showToast("Progress reset", actionTitle: "Undo") { progress.restore(backup) }
                    } label: {
                        Label("Reset Progress", systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(NeonButtonStyle(color: .neonRed))
                    .padding(.top, 20)
                    .accessibilityHint("Clears levels, stars, coins and upgrades. You can undo for a few seconds.")

                    if Experiments.canOverride {
                        Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?")")
                            .font(.neon(.footnote, weight: .medium))
                            .foregroundStyle(.white.opacity(0.5))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                            .onLongPressGesture { showExperiments = true }
                            .accessibilityAddTraits(.isButton)
                            .accessibilityHint("Test builds: opens Experiments")
                            .accessibilityAction { showExperiments = true }
                            .padding(.top, 12)
                    }
                }
                .padding(.horizontal, 20)
            }
        }
        .background(NeonBackdrop())
        .sheet(isPresented: $showCredits) { CreditsView() }
        .sheet(isPresented: $showExperiments) { ExperimentsView() }
        .presentationDetents([.medium, .large])
        .presentationBackground(Color.night)
    }

    private func binding(_ key: WritableKeyPath<GameSettings, Bool>) -> Binding<Bool> {
        Binding(get: { store.data.settings[keyPath: key] },
                set: { value in store.updateSettings { $0[keyPath: key] = value } })
    }

    private func toggle(_ title: String, _ symbol: String, _ value: Binding<Bool>) -> some View {
        Toggle(isOn: value) {
            Label(title, systemImage: symbol)
                .font(.neon(.headline, weight: .semibold))
                .foregroundStyle(.white)
        }
        .tint(UITheme.neon ? Color.neonCyan : UITheme.glossy(.neonCyan))
        .padding(.horizontal, 16)
        .frame(minHeight: 56)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.panel))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.panelEdge, lineWidth: UITheme.neon ? 1 : 2.5))
    }
}
