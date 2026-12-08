import UIKit

enum HapticEvent {
    case gateBreak, bossHit, win, lose, squadLoss, airStrike
}

/// Haptics fire only for meaningful moments, and only when the setting is on.
@MainActor
final class Haptics {
    static let shared = Haptics()

    var enabled = true

    private let light = UIImpactFeedbackGenerator(style: .light)
    private let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private let notify = UINotificationFeedbackGenerator()

    func play(_ event: HapticEvent) {
        guard enabled else { return }
        switch event {
        case .gateBreak: light.impactOccurred(intensity: 0.8)
        case .bossHit: heavy.impactOccurred()
        case .win: notify.notificationOccurred(.success)
        case .lose: notify.notificationOccurred(.error)
        case .squadLoss: heavy.impactOccurred(intensity: 0.6)
        case .airStrike: heavy.impactOccurred()
        }
    }
}
