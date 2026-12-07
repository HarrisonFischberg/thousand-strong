import SpriteKit

@MainActor
protocol Poolable: AnyObject {
    var isAlive: Bool { get set }
}

/// Fixed-size object pool. Nodes are created once and only hidden/shown afterwards,
/// so the frame loop never allocates. Mark entities dead during iteration, then `compact()`.
@MainActor
final class Pool<T: Poolable> {
    private(set) var active: [T] = []
    private var free: [T] = []

    init(capacity: Int, make: () -> T) {
        free.reserveCapacity(capacity)
        active.reserveCapacity(capacity)
        for _ in 0..<capacity { free.append(make()) }
    }

    func spawn() -> T? {
        guard let e = free.popLast() else { return nil }
        e.isAlive = true
        active.append(e)
        return e
    }

    func compact() {
        var i = 0
        while i < active.count {
            if active[i].isAlive {
                i += 1
            } else {
                free.append(active[i])
                active.swapAt(i, active.count - 1)
                active.removeLast()
            }
        }
    }

    var hasFree: Bool { !free.isEmpty }
}

enum EnemyKind {
    case grunt, tank, runner
}

final class Enemy: Poolable {
    let node: SKNode
    var isAlive = false
    var kind = EnemyKind.grunt
    var wx: CGFloat = 0          // lane-space x in -1...1
    var y: CGFloat = 0
    var sx: CGFloat = 0          // screen x, cached each frame for collisions
    var hp: Double = 1
    var speed: CGFloat = 50
    var radius: CGFloat = 10
    var damage: Double = 1
    var phase: CGFloat = 0
    init(node: SKNode) { self.node = node }
}

final class Bullet: Poolable {
    let node: SKNode
    var isAlive = false
    var x: CGFloat = 0
    var y: CGFloat = 0
    var vx: CGFloat = 0
    var vy: CGFloat = 0
    var damage: Double = 1
    var pierce = 1
    var splash: CGFloat = 0
    var smokeTimer: CGFloat = 0
    var weapon = Weapon.blaster
    init(node: SKNode) { self.node = node }
}

final class Particle: Poolable {
    let node: SKNode
    var isAlive = false
    var x: CGFloat = 0
    var y: CGFloat = 0
    var vx: CGFloat = 0
    var vy: CGFloat = 0
    var life: CGFloat = 0
    var maxLife: CGFloat = 1
    var startScale: CGFloat = 1
    var endScale: CGFloat = 0
    init(node: SKNode) { self.node = node }
}

@MainActor
final class FloatText: Poolable {
    let visual: FloatTextVisual
    var node: SKNode { visual.node }
    var isAlive = false
    var life: CGFloat = 0
    /// Bumped on every spawn, so a held reference can tell its label from a pooled reuse.
    var serial = 0
    init(visual: FloatTextVisual) { self.visual = visual }
}

final class BossShot: Poolable {
    let node: SKNode
    var isAlive = false
    var x: CGFloat = 0
    var y: CGFloat = 0
    var vx: CGFloat = 0
    var vy: CGFloat = 0
    init(node: SKNode) { self.node = node }
}

/// A gate (unit lane) or crate (power lane) rolling down a side lane.
@MainActor
final class SideEntity: Poolable {
    let visual: SideItemVisual
    var node: SKNode { visual.node }
    var isAlive = false
    var item = SideItem.add(1)
    var side: CGFloat = -1       // -1 left lane, +1 right lane
    var y: CGFloat = 0
    var sx: CGFloat = 0
    var halfWidth: CGFloat = 30
    var hp: Double = 1
    var maxHP: Double = 1
    var pendingDamage: Double = 0
    var damageTextTimer: CGFloat = 0
    /// Filler tiles are picked up by marching through them; shots pass over them.
    var contactOnly = false
    init(visual: SideItemVisual) { self.visual = visual }
}

/// Deterministic RNG so each level's horde layout is curated and repeatable.
struct SeededRNG: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &* 0x2545F4914F6CDD1D | 1 }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
