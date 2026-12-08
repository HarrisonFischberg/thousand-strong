import SwiftUI

/// Tells a new player how to steer: a hand sweeping left and right under the horde until the first drag.
/// Levels 1 and 2 only, never saved, and only with exp_drag_hint on.
@MainActor
final class DragHintModel: ObservableObject {
    @Published var dragged = false
    var active = false

    static func shouldShow(level: Int, autoplay: Bool, enabled: Bool) -> Bool {
        enabled && !autoplay && level <= 2
    }
}

struct DragHintView: View {
    @ObservedObject var model: DragHintModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sway = false

    var body: some View {
        ZStack {
            if model.active, !model.dragged {
                VStack(spacing: 6) {
                    Image(systemName: "hand.point.up.left.fill")
                        .font(.system(size: 46, weight: .bold))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.5), radius: 3, y: 2)
                        .offset(x: reduceMotion ? 0 : (sway ? 70 : -70))
                    ChunkyText(text: "DRAG TO STEER", size: 24, style: .headline)
                }
                .offset(y: 130)
                .transition(.opacity)
                .onAppear {
                    guard !reduceMotion else { return }
                    withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { sway = true }
                }
                // The game field already tells VoiceOver to drag left or right; the hint is visual only.
                .accessibilityHidden(true)
            }
        }
        .allowsHitTesting(false)
        .animation(.easeOut(duration: 0.2), value: model.dragged)
    }
}
