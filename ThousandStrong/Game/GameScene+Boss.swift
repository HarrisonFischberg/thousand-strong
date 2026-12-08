import SpriteKit

@MainActor
final class BossBeam {
    let visual: BeamVisual
    var x: CGFloat = 0
    var timer = 0.0
    var state = BeamState.off
    var tick = 0.0
    init(visual: BeamVisual) { self.visual = visual }
}

@MainActor
final class BossState {
    let kind: BossKind
    let visual: BossVisual
    var node: SKNode { visual.node }
    var hp: Double
    let maxHP: Double
    var wx: CGFloat = 0
    var y: CGFloat
    var targetY: CGFloat
    var minY: CGFloat
    var time = 0.0
    var attackTimer = 2.5
    var secondaryTimer = 4.0
    var spiral: CGFloat = 0
    var hitRadius: CGFloat = 60
    var pendingDamage = 0.0
    var damageTextTimer = 0.0
    var flashTimer: CGFloat = 0
    var beams: [BossBeam] = []
    /// Reached its standing spot (behind the gate, or out on the bridge) and started fighting.
    var entered = false
    var attacks = 0
    /// Seconds it has stood behind the standing middle gate while the squad wasn't shooting it;
    /// past `GameScene.bossGateGrace` it attacks over the gate.
    var heldTime = 0.0
    var warnedOverGate = false
    /// `GameScene.elapsed` when the "break the gate" warning last went up.
    var warnedAt = -Double.infinity
    /// Game seconds it has stood behind the standing middle gate, fire or not; at
    /// `GameScene.bossGateHardCap` it attacks over the gate regardless.
    var gateTime = 0.0
    /// `GameScene.elapsed` of the last frame the gate counted as taking real fire.
    var lastFireAt = -Double.infinity
    /// The warning's slam and shake play once per stretch; later warnings are banner and sound only.
    var warnSlammed = false
    /// A resume has already restarted this warning's lead (see `GameScene.reshowGateWarning`).
    var warnResumed = false
    /// Times the "break the gate" banner went up / the warning slammed (what the tests count).
    var gateBanners = 0
    var gateSlams = 0

    init(kind: BossKind, hp: Double, visual: BossVisual, y: CGFloat, targetY: CGFloat, minY: CGFloat) {
        self.kind = kind
        self.hp = hp
        self.maxHP = hp
        self.visual = visual
        self.y = y
        self.targetY = targetY
        self.minY = minY
    }
}

extension GameScene {
    /// Seconds the boss waits behind a standing middle gate before it attacks over it, so a squad
    /// parked in a side lane can't farm the tiles forever.
    static let bossGateGrace = 8.0
    /// The gate counts as under fire when it took at least `bossGateFireShare` of its max HP in
    /// the last `bossGateFireWindow` seconds: the grace clock pauses (it never rewinds), and a
    /// boss already attacking over the gate stops until it has stalled again.
    static let bossGateFireWindow = 1.5
    /// 1% of the gate's max HP per window means it would fall within 150 s at that rate. Measured
    /// in the headless sim: squads that really attack the middle gate take 2% (a 6-soldier squad
    /// at L5) to 40% (a 300-soldier squad at normal damage) of it per window; a lone edge soldier
    /// grazing it at about 1 damage a hit takes about 0.1% (the 21-minute stall on L10).
    static let bossGateFireShare = 0.01
    /// Attacks over the gate start (or resume) only this long after the warning goes up.
    static let bossGateWarnLead = 1.5
    /// Fire has to stay below `bossGateFireShare` this long before the gate counts as quiet again,
    /// so a squad hovering around the threshold doesn't flip the warning on and off.
    static let bossGateFireRelease = 1.0
    /// Total game seconds the boss waits behind a standing gate; fire can't stall it past this.
    static let bossGateHardCap = 30.0
    /// How long before that the "break the gate" warning goes up.
    static let bossGateWarning = 2.5
    /// Most boss minions waiting behind the standing gate; summoning pauses at the cap.
    static let maxHeldMinions = 30

    func spawnBoss(_ kind: BossKind) {
        let visual = art.makeBoss(kind)
        visual.node.zPosition = 25
        world.addChild(visual.node)
        let b = BossState(kind: kind, hp: config.level.bossHP, visual: visual,
                          y: p.horizonY + 10, targetY: size.height * art.bossDepth.target,
                          minY: size.height * art.bossDepth.closest)
        for _ in 0..<3 {
            let beam = BossBeam(visual: art.makeBeam())
            beam.visual.node.zPosition = 44
            beam.visual.update(state: .off, x: 0, height: 0, time: 0)
            world.addChild(beam.visual.node)
            b.beams.append(beam)
        }
        boss = b
        showBanner(text: kind.displayName.uppercased(), tone: .danger, arrows: false, duration: 2.0)
        AudioManager.shared.play(.warning)
    }

    /// A menu pause freezes game time but not the overlay, so the banner may have faded while the
    /// warning was still due. On resume it goes up again and the attacks wait out a full lead.
    /// Only the first resume in a warning restarts the lead, so pausing over and over can't hold
    /// the attacks off.
    func reshowGateWarning() {
        guard let b = boss, finishAt == nil, b.warnedOverGate, standingWall(side: 0) != nil,
              elapsed - b.warnedAt < Self.bossGateWarning else { return }
        if !b.warnResumed {
            b.warnResumed = true
            b.warnedAt = elapsed
        }
        showBanner(text: "BREAK THE GATE!", subtitle: "\(b.kind.displayName.uppercased()) ATTACKS OVER IT",
                   tone: .danger, arrows: false, duration: Self.bossGateWarning)
        b.gateBanners += 1
    }

    func updateBoss(_ dt: Double) {
        guard let b = boss else { return }
        b.time += dt
        let fdt = CGFloat(dt)
        // The boss strides in, then edges slowly closer; a standing gate keeps it behind the wall
        // (it only rallies minions there), and once the gate is down it strides on to its spot.
        let stand = max(b.targetY, (hordeHoldY ?? 0) + 8)
        if b.y > stand + 0.5 {
            b.y = max(stand, b.y - 110 * fdt)
        } else {
            b.y = stand
            b.entered = true
            b.targetY = max(b.minY, b.targetY - 2.5 * fdt)
        }
        b.wx = sin(CGFloat(b.time) * 0.45) * 0.38
        let sc = p.scale(b.y)
        b.hitRadius = b.visual.hitRadius(depthScale: sc)
        b.node.position = CGPoint(x: p.x(b.wx, b.y), y: b.y)
        b.node.setScale(sc)
        if b.flashTimer > 0 { b.flashTimer -= fdt }
        // The bar and its number both run on display HP (see LevelDef.displayScale).
        let level = config.level
        b.visual.update(dt: fdt, time: b.time, depthScale: sc, hitFlash: b.flashTimer > 0,
                        health: Double(level.displayHP(b.hp)), maxHealth: Double(level.displayHP(b.maxHP)))

        b.damageTextTimer -= dt
        if b.pendingDamage > 0, b.damageTextTimer <= 0 {
            // Low on the boss's body and spaced out, so the rising numbers stay clear of its HP
            // bar and of each other.
            floatText("-\(max(1, Int((b.pendingDamage * level.displayScale).rounded())))",
                      at: CGPoint(x: b.node.position.x + .random(in: -24...24), y: b.y - b.hitRadius * 0.6),
                      tone: .reward, size: 17)
            b.pendingDamage = 0
            b.damageTextTimer = 0.45
        }

        updateBeams(b, dt)
        guard b.entered, finishAt == nil else { return }
        if let gate = standingWall(side: 0) {
            b.gateTime += dt
            if gate.damage(inLast: Self.bossGateFireWindow, now: elapsed) >= Self.bossGateFireShare * gate.maxHP {
                b.lastFireAt = elapsed
            }
            let underFire = elapsed - b.lastFireAt < Self.bossGateFireRelease
            let warnAt = Self.bossGateHardCap - Self.bossGateWarning
            if underFire {
                // Real fire pauses the clock where it is (no rewind to cheat with); attacks it had
                // started stop, and the warning goes up again before they can resume. Once the
                // hard cap's warning is due, fire no longer takes it down.
                if b.heldTime >= Self.bossGateGrace - Self.bossGateWarning, b.gateTime < warnAt { b.warnedOverGate = false }
            } else {
                b.heldTime += dt
            }
            if !b.warnedOverGate, !underFire && b.heldTime >= Self.bossGateGrace - Self.bossGateWarning || b.gateTime >= warnAt {
                // Telegraph: the banner tells the player what to do, and the first one in a
                // stretch has the boss roar and shake the screen too.
                b.warnedOverGate = true
                b.warnedAt = elapsed
                b.warnResumed = false
                showBanner(text: "BREAK THE GATE!", subtitle: "\(b.kind.displayName.uppercased()) ATTACKS OVER IT",
                           tone: .danger, arrows: false, duration: Self.bossGateWarning)
                b.gateBanners += 1
                if !b.warnSlammed {
                    b.warnSlammed = true
                    b.gateSlams += 1
                    slam(b)
                }
                AudioManager.shared.play(.warning)
            }
            if (b.heldTime < Self.bossGateGrace && b.gateTime < Self.bossGateHardCap) || !b.warnedOverGate || elapsed - b.warnedAt < Self.bossGateWarnLead {
                // Behind a standing gate the boss can't be hurt, and for a while it doesn't attack
                // over it either; summoners still rally minions, which wait behind the gate.
                b.attackTimer -= dt
                if b.attackTimer <= 0 {
                    switch b.kind {
                    case .hiveMother: b.attackTimer = 3.2; spawnMinions(around: b, count: 7, kind: .runner)
                    case .nullCore: b.attackTimer = 4.5; spawnMinions(around: b, count: 6, kind: .grunt)
                    default: b.attackTimer = 0.8
                    }
                }
                return
            }
            // The grace (or the hard cap) is over: it attacks over the gate (it still can't be hurt until it falls).
        }
        b.attackTimer -= dt
        b.secondaryTimer -= dt
        let origin = CGPoint(x: b.node.position.x, y: b.y - b.hitRadius * 0.7)
        switch b.kind {
        case .prismWarden:
            // The ogre throws a fan of rocks, and every third swing slams the bridge: a shockwave
            // ring and a telegraphed beam (red ground warning, then the blue strike) at the squad.
            if b.attackTimer <= 0 {
                b.attackTimer = 2.0
                b.attacks += 1
                if b.attacks % 3 == 0 {
                    slam(b)
                    startBeam(b, x: p.x(squadX, squadY))
                } else {
                    fireFan(from: origin, count: 5, spread: 0.55, speed: 230)
                }
            }
        case .hiveMother:
            if b.attackTimer <= 0 {
                b.attackTimer = 3.2
                b.attacks += 1
                spawnMinions(around: b, count: 7, kind: .runner)
                if b.attacks % 2 == 0 {
                    slam(b)
                    startBeam(b, x: p.x(squadX, squadY))
                }
            }
            if b.secondaryTimer <= 0 { b.secondaryTimer = 2.2; fireFan(from: origin, count: 3, spread: 0.25, speed: 250) }
        case .lancerArray:
            if b.attackTimer <= 0 {
                b.attackTimer = 2.8
                slam(b)
                startBeam(b, x: p.x(squadX, squadY))
                startBeam(b, x: p.x(CGFloat.random(in: -0.8...0.8), squadY))
            }
            if b.secondaryTimer <= 0 { b.secondaryTimer = 1.7; fireFan(from: origin, count: 2, spread: 0.4, speed: 260) }
        case .nullCore:
            b.spiral += fdt * 2.6
            if b.secondaryTimer <= 0 {
                b.secondaryTimer = 0.16
                for k in 0..<2 {
                    // Spiral arms only sweep the lower half so shots always head toward the squad.
                    let a = -CGFloat.pi / 2 + sin(b.spiral + CGFloat(k) * .pi) * 1.1
                    fireShot(from: origin, angle: a, speed: 200)
                }
            }
            if b.attackTimer <= 0 {
                b.attackTimer = 4.5
                startBeam(b, x: p.x(squadX, squadY))
                spawnMinions(around: b, count: 6, kind: .grunt)
            }
        }
    }

    /// Ground slam: shockwave ring at the boss's feet and a jolt of camera shake.
    private func slam(_ b: BossState) {
        b.visual.slam()
        addShake(6)
        AudioManager.shared.play(.bossHit)
    }

    func damageBoss(_ amount: Double, at pt: CGPoint) {
        guard let b = boss, b.hp > 0 else { return }
        b.hp -= amount
        b.pendingDamage += amount
        b.flashTimer = 0.06
        if Int.random(in: 0..<3) == 0 { emitSparks(at: pt, count: 1, tone: .reward, speed: 120) }
        if b.hp <= 0 { killBoss(b) }
    }

    private func killBoss(_ b: BossState) {
        bigExplosion(at: b.node.position, tone: .enemy)
        bigExplosion(at: b.node.position, tone: .reward)
        addShake(16)
        AudioManager.shared.play(.bossHit)
        Haptics.shared.play(.bossHit)
        b.node.removeFromParent()
        for beam in b.beams { beam.visual.node.removeFromParent() }
        for s in shots.active { s.isAlive = false; s.node.isHidden = true }
        shots.compact()
        kills += 1
        boss = nil
    }

    private func fireFan(from origin: CGPoint, count: Int, spread: CGFloat, speed: CGFloat) {
        let target = CGPoint(x: p.x(squadX, squadY), y: squadY)
        let base = atan2(target.y - origin.y, target.x - origin.x)
        for i in 0..<count {
            let off = count == 1 ? 0 : (CGFloat(i) / CGFloat(count - 1) - 0.5) * spread * 2
            fireShot(from: origin, angle: base + off, speed: speed)
        }
    }

    private func fireShot(from origin: CGPoint, angle: CGFloat, speed: CGFloat) {
        guard let s = shots.spawn() else { return }
        s.x = origin.x
        s.y = origin.y
        s.vx = cos(angle) * speed
        s.vy = sin(angle) * speed
        s.node.isHidden = false
        s.node.position = origin
    }

    private func spawnMinions(around b: BossState, count: Int, kind: EnemyKind) {
        // While the gate stands the minions crowd in behind it with the horde, not in front of it.
        let hold = hordeHoldY
        let span = Perspective.laneEdge - 0.06
        // Only so many wait there: summoning pauses at the cap (they'd fill the enemy pool).
        let room = hold == nil ? count : min(count, Self.maxHeldMinions - heldMinions)
        let n = max(room, 0)
        for i in 0..<n {
            var wx = b.wx + (n > 1 ? CGFloat(i) / CGFloat(n - 1) - 0.5 : 0) * 0.6
            var y = b.y - b.hitRadius * 0.5
            if let hold {
                y = max(y, hold)
                wx = min(max(wx, -span), span)
            }
            spawnEnemy(kind: kind, wx: wx, y: y)
        }
    }

    /// Boss minions (the horde only fields brutes) waiting behind the standing middle gate.
    var heldMinions: Int {
        enemies.active.reduce(0) { $0 + ($1.isAlive && $1.kind != .tank && isBehindGate(wx: $1.wx, y: $1.y) ? 1 : 0) }
    }

    func updateBossShots(_ dt: CGFloat) {
        let sq = CGPoint(x: p.x(squadX, squadY), y: squadY)
        let reach = 26 + min(CGFloat(renderedUnits), 40) * 0.6
        let dmg = 4 + Double(config.level.number) * 0.4
        for s in shots.active where s.isAlive {
            s.x += s.vx * dt
            s.y += s.vy * dt
            s.node.position = CGPoint(x: s.x, y: s.y)
            let dx = s.x - sq.x, dy = s.y - sq.y
            if dx * dx + dy * dy < reach * reach {
                damageSquad(dmg, fromBoss: true)
                emitSparks(at: CGPoint(x: s.x, y: s.y), count: 6, tone: .danger, speed: 150)
                s.isAlive = false
                s.node.isHidden = true
            } else if s.y < -20 || s.x < -30 || s.x > size.width + 30 {
                s.isAlive = false
                s.node.isHidden = true
            }
        }
        shots.compact()
    }

    // MARK: Beams

    private func startBeam(_ b: BossState, x: CGFloat) {
        guard let beam = b.beams.first(where: { $0.state == .off }) else { return }
        beam.state = .warning
        beam.timer = 1.1
        beam.x = x
    }

    private func updateBeams(_ b: BossState, _ dt: Double) {
        let top = b.y - b.hitRadius * 0.5
        let sqX = p.x(squadX, squadY)
        for beam in b.beams where beam.state != .off {
            beam.timer -= dt
            if beam.state == .warning, beam.timer <= 0 {
                beam.state = .firing
                beam.timer = 0.5
                addShake(4)
            } else if beam.state == .firing {
                beam.tick -= dt
                if beam.tick <= 0, abs(sqX - beam.x) < 34 {
                    beam.tick = 0.2
                    damageSquad(2 + Double(config.level.number) * 0.2, fromBoss: true)
                }
                if beam.timer <= 0 { beam.state = .off }
            }
            beam.visual.update(state: beam.state, x: beam.x, height: top, time: b.time)
        }
    }

    /// Screen x positions the autoplay pilot should avoid.
    var dangerXs: [CGFloat] {
        guard let b = boss else { return [] }
        return b.beams.filter { $0.state != .off }.map(\.x)
    }
}
