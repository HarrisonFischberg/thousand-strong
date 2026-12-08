import SpriteKit

extension GameScene {
    var renderedUnits: Int { min(squadCount, Self.renderCap) }

    /// Spread the formation a bit as it grows so big squads read as big.
    var formationSpread: CGFloat { 1 + min(CGFloat(max(squadCount, 0)) / 300, 0.2) }

    /// Lane points from the squad's centre to its outermost rendered soldier, sideways.
    var formationReach: CGFloat {
        unitSlots.prefix(renderedUnits).reduce(0) { max($0, abs($1.x)) } * formationSpread
    }

    // MARK: Squad

    /// How fast (lane units per second) the squad's edge limit may move inward: a new ring of
    /// soldiers (about 0.07 of the lane) is absorbed over a quarter of a second.
    static let squadLimitEase: CGFloat = 0.3

    func updateSquad(_ dt: CGFloat) {
        // A squad that grew at the bridge edge slides in so its outer soldiers stay on the deck.
        let target = squadLimit
        easedSquadLimit = target >= easedSquadLimit ? target : max(target, easedSquadLimit - Self.squadLimitEase * dt)
        let limit = easedSquadLimit
        squadX = min(max(squadX, -limit), limit)
        let cx = p.x(squadX, squadY)
        let shown = renderedUnits
        let spread = formationSpread
        for (i, n) in unitNodes.enumerated() {
            if i < shown {
                let slot = unitSlots[i]
                let target = CGPoint(x: cx + slot.x * spread, y: squadY + slot.y * spread + sin(CGFloat(elapsed) * 8 + CGFloat(i)) * 1.2)
                if n.isHidden {
                    n.isHidden = false
                    n.position = CGPoint(x: cx, y: squadY)
                }
                let k = min(1, dt * 14)
                n.position = CGPoint(x: n.position.x + (target.x - n.position.x) * k,
                                     y: n.position.y + (target.y - n.position.y) * k)
                n.zPosition = 30 - slot.y * 0.01
            } else if !n.isHidden {
                n.isHidden = true
            }
        }
        if squadCount != shownSquadCount {
            shownSquadCount = squadCount
            squadBadge.set(count: squadCount)
        }
        let ringRadius = unitSlots[max(shown - 1, 0)].x.magnitude * spread
        squadBadge.node.position = CGPoint(x: cx, y: squadY + 30 + min(ringRadius, 60) * 0.55)
        squadBadge.node.isHidden = squadCount <= 0
        shield.update(active: (powerTimers[.shield] ?? 0) > 0, center: CGPoint(x: cx, y: squadY), spread: spread, time: elapsed)
    }

    func damageSquad(_ amount: Double, fromBoss: Bool) {
        guard squadCount > 0, finishAt == nil, !config.stress else { return }
        if (powerTimers[.shield] ?? 0) > 0 {
            emitSparks(at: CGPoint(x: p.x(squadX, squadY), y: squadY + 20), count: 3, tone: .squad, speed: 100)
            return
        }
        squadDamage += amount
        let lost = Int(squadDamage / config.unitHP)
        if lost > 0 {
            squadDamage -= Double(lost) * config.unitHP
            changeSquad(by: -lost, at: squadLabelSpot)
        }
        if fromBoss, elapsed - lastBossHitFX > 0.25 {
            lastBossHitFX = elapsed
            flashScreen()
            addShake(9)
            AudioManager.shared.play(.bossHit)
            Haptics.shared.play(.bossHit)
        }
    }

    // MARK: Firing

    func updateFiring(_ dt: Double) {
        guard squadCount > 0, finishAt == nil else { return }
        let weapon = currentWeapon
        let shown = renderedUnits
        let rapid = (powerTimers[.rapid] ?? 0) > 0 ? 1.6 : 1
        let over = (powerTimers[.overcharge] ?? 0) > 0 ? 1.5 : 1
        let perUnitRate = 2.8 * config.fireRate * weapon.rateMultiplier * rapid
        // Each rendered unit stands in for squadCount/shown real units.
        let damage = config.damage * weapon.damageMultiplier * over * Double(squadCount) / Double(shown)
        fireAccumulator += Double(shown) * perUnitRate * dt
        var firedThisFrame = 0
        let spread = (powerTimers[.spread] ?? 0) > 0
        // In the middle lane the squad's volleys fan toward the front ranks; in a side lane
        // they fly straight so they break the tiles and crates there.
        guard fireAccumulator >= 1 else { return }
        aimBuffer.removeAll(keepingCapacity: true)
        if abs(squadX) < Perspective.laneEdge {
            if standingWall(side: 0) != nil {
                // Everything behind a standing gate is out of reach: volleys pound the gate
                // (and anything already in front of it) until it falls.
                frontRanks(into: &aimBuffer)
                gateAimPoints(into: &aimBuffer)
            } else {
                hordeFront(into: &aimBuffer)
                frontRanks(into: &aimBuffer)
                // Volleys converge on the boss once it has stepped onto the bridge.
                if let boss, boss.entered, boss.hp > 0 {
                    aimBuffer.append(contentsOf: repeatElement(CGPoint(x: boss.node.position.x, y: boss.y), count: max(2, aimBuffer.count / 2)))
                }
            }
        }
        let front = aimBuffer
        while fireAccumulator >= 1 {
            fireAccumulator -= 1
            guard firedThisFrame < 14, let b = bullets.spawn() else { fireAccumulator = 0; break }
            firedThisFrame += 1
            fireIndex += 1
            let unit = unitNodes[fireIndex % shown]
            b.x = unit.position.x
            b.y = unit.position.y + 10
            b.vy = CGFloat(weapon.bulletSpeed)
            b.vx = spread ? CGFloat(fireIndex % 5 - 2) * 85 : CGFloat(fireIndex % 3 - 1) * 6
            if !front.isEmpty {
                let t = front[fireIndex % front.count]
                let dy = max(t.y - b.y, 40)
                b.vx += min(max((t.x - b.x) / dy, -0.7), 0.7) * b.vy
            }
            b.damage = damage
            b.pierce = weapon.pierce
            b.splash = CGFloat(weapon.splashRadius)
            b.weapon = weapon
            b.smokeTimer = 0
            art.skinBullet(b.node, weapon: weapon)
            b.node.zRotation = -atan2(b.vx, b.vy)
            b.node.position = CGPoint(x: b.x, y: b.y)
            b.node.isHidden = false
        }
        if firedThisFrame > 0 { AudioManager.shared.play(.shot) }
    }

    /// Points spread along the middle gate, around the squad's line of fire.
    func gateAimPoints(into out: inout [CGPoint]) {
        let y = wallY
        let span = Perspective.laneEdge - 0.1
        for k in 0..<7 {
            let wx = min(max(squadX + CGFloat(k - 3) * 0.08, -span), span)
            out.append(CGPoint(x: p.x(wx, y), y: y))
        }
    }

    /// True for a point the standing middle gate hides: in the middle lane, at or behind the wall line.
    func isBehindGate(wx: CGFloat, y: CGFloat) -> Bool {
        y >= wallY && abs(wx) < Perspective.laneEdge && standingWall(side: 0) != nil
    }

    /// Appends screen positions of up to 12 of the closest enemies ahead of the squad.
    func frontRanks(into out: inout [CGPoint]) {
        let base = out.count
        for e in enemies.active where e.isAlive && e.y > squadY + 20 && !isBehindGate(wx: e.wx, y: e.y) {
            let pt = CGPoint(x: p.x(e.wx, e.y), y: e.y)
            if out.count - base < 12 {
                out.append(pt)
            } else if let i = (base..<out.count).max(by: { out[$0].y < out[$1].y }), out[i].y > e.y {
                out[i] = pt
            }
        }
    }

    // MARK: Bullets and collisions

    func rebuildBins() {
        for i in bins.indices { bins[i].removeAll(keepingCapacity: true) }
        let last = bins.count - 1
        for (i, e) in enemies.active.enumerated() where e.isAlive {
            e.sx = p.x(e.wx, e.y)
            let row = min(max(Int(e.y / binHeight), 0), last)
            bins[row].append(i)
        }
    }

    func updateBullets(_ dt: CGFloat) {
        let top = p.horizonY + 30
        for b in bullets.active where b.isAlive {
            let prevY = b.y
            b.x += b.vx * dt
            b.y += b.vy * dt
            b.node.position = CGPoint(x: b.x, y: b.y)
            b.node.setScale(p.scale(b.y))
            if b.weapon == .rocket {
                b.smokeTimer += dt
                if b.smokeTimer > 0.03 {
                    b.smokeTimer = 0
                    emitSmoke(at: CGPoint(x: b.x, y: b.y - 10))
                }
            }
            if b.y > top || b.x < -20 || b.x > size.width + 20 {
                despawn(b)
                continue
            }
            // A standing wall panel shields the tiles queued behind it, and the middle gate
            // shields the horde, its brutes and the boss: it is resolved before anything else.
            if hitGate(b, prevY: prevY) { despawn(b); continue }
            if hitSideItem(b) || hitBoss(b) { continue }
            hitEnemies(b)
            if b.isAlive, hitHorde(b, prevY: prevY) { despawn(b) }
        }
    }

    private func despawn(_ b: Bullet) {
        b.isAlive = false
        b.node.isHidden = true
    }

    private func hitSideItem(_ b: Bullet) -> Bool {
        // Tiles only stand in the side lanes; most volleys fly up the middle.
        guard abs(p.wx(screenX: b.x, y: b.y)) > Perspective.laneEdge - 0.05 else { return false }
        for s in sideItems.active where s.isAlive && !s.contactOnly {
            if abs(s.y - b.y) < 22 * p.scale(s.y), abs(s.sx - b.x) < s.halfWidth {
                damageSide(s, b.damage)
                emitSparks(at: CGPoint(x: b.x, y: b.y), count: 1, tone: s.item.isHarmful ? .danger : .reward, speed: 80)
                despawn(b)
                return true
            }
        }
        return false
    }

    private func hitBoss(_ b: Bullet) -> Bool {
        guard let boss, boss.hp > 0 else { return false }
        // Waiting behind the standing gate, the boss can't be hit at all (shots pass to the gate).
        if standingWall(side: 0) != nil, boss.y >= wallY { return false }
        let dx = (b.x - boss.node.position.x) / boss.hitRadius
        let dy = (b.y - boss.node.position.y) / (boss.hitRadius * 0.8)
        guard dx * dx + dy * dy < 1 else { return false }
        damageBoss(b.damage * Double(b.pierce > 1 ? 2 : 1), at: CGPoint(x: b.x, y: b.y))
        if b.splash > 0 { emitSparks(at: CGPoint(x: b.x, y: b.y), count: 6, tone: .explosive, speed: 160) }
        despawn(b)
        return true
    }

    private func hitEnemies(_ b: Bullet) {
        let row = Int(b.y / binHeight)
        let list = enemies.active
        for r in max(row - 1, 0)...min(row + 1, bins.count - 1) {
            for idx in bins[r] {
                let e = list[idx]
                guard e.isAlive, !isBehindGate(wx: e.wx, y: e.y) else { continue }
                let rad = e.radius * p.scale(e.y)
                guard abs(e.sx - b.x) < rad + 4, abs(e.y - b.y) < rad + 10 else { continue }
                if b.splash > 0 {
                    explode(at: CGPoint(x: b.x, y: b.y), radius: b.splash, damage: b.damage)
                    despawn(b)
                    return
                }
                e.hp -= b.damage
                if e.hp <= 0 {
                    killEnemy(e, reward: true)
                    AudioManager.shared.play(.hit)
                }
                b.pierce -= 1
                if b.pierce <= 0 {
                    despawn(b)
                    return
                }
            }
        }
    }

    /// `fromAir` blasts (the air strike) land behind a standing middle gate too.
    func explode(at pt: CGPoint, radius: CGFloat, damage: Double, fromAir: Bool = false) {
        emitSparks(at: pt, count: 8, tone: .explosive, speed: 180)
        explodeHorde(at: pt, radius: radius, damage: damage, fromAir: fromAir)
        let last = bins.count - 1
        let list = enemies.active
        let r0 = max(Int((pt.y - radius) / binHeight), 0), r1 = min(Int((pt.y + radius) / binHeight), last)
        guard r0 <= r1 else { return }
        for r in r0...r1 {
            for idx in bins[r] {
                let e = list[idx]
                guard e.isAlive, fromAir || !isBehindGate(wx: e.wx, y: e.y) else { continue }
                let dx = e.sx - pt.x, dy = e.y - pt.y
                if dx * dx + dy * dy < radius * radius {
                    e.hp -= damage
                    if e.hp <= 0 { killEnemy(e, reward: true) }
                }
            }
        }
        AudioManager.shared.play(.hit)
    }
}
