import SpriteKit

extension GameScene {
    // MARK: Horde

    func updateSpawning(_ dt: Double) {
        let level = config.level
        updateHordeSpawning()

        spawnSideItems()

        if level.isBossLevel, !bossSpawned, elapsed >= level.spawnDuration * 0.8 {
            bossSpawned = true
            spawnBoss(level.boss!)
        }
    }

    @discardableResult
    func spawnEnemy(kind: EnemyKind, wx: CGFloat, y: CGFloat) -> Enemy? {
        guard let e = enemies.spawn() else { return nil }
        let hp = config.level.enemyHP
        e.kind = kind
        e.wx = wx
        e.y = y
        e.phase = CGFloat.random(in: 0...6.28)
        switch kind {
        case .grunt:
            e.hp = hp; e.speed = CGFloat(config.level.enemySpeed); e.radius = 11; e.damage = 1
        case .tank:
            e.hp = hp * 5; e.speed = CGFloat(config.level.enemySpeed) * 0.7; e.radius = 16; e.damage = 4
        case .runner:
            e.hp = hp * 0.6; e.speed = CGFloat(config.level.enemySpeed) * 1.5; e.radius = 9; e.damage = 1
        }
        art.skinEnemy(e.node, kind: kind)
        e.node.isHidden = false
        return e
    }

    func updateEnemies(_ dt: CGFloat) {
        let homeStart = p.horizonY * 0.6
        for e in enemies.active where e.isAlive {
            let sc = p.scale(e.y)
            e.y -= e.speed * sc * dt
            e.phase += dt * 3
            // Ranks hold formation; only boss minions (spawned off-grid) drift toward the squad.
            if e.kind == .runner, e.y < homeStart {
                e.wx += (squadX - e.wx) * 0.25 * dt
            }
            e.wx = min(max(e.wx + sin(e.phase) * 0.01 * dt, -0.95), 0.95)
            e.sx = p.x(e.wx, e.y)
            e.node.position = CGPoint(x: e.sx, y: e.y)
            e.node.setScale(sc)
            e.node.zPosition = 10 + (1 - p.t(e.y)) * 2
            if e.y <= squadY + 8 {
                damageSquad(e.damage, fromBoss: false)
                emitSparks(at: e.node.position, count: 4, tone: .danger, speed: 120)
                killEnemy(e, reward: false)
            }
        }
    }

    func killEnemy(_ e: Enemy, reward: Bool) {
        guard e.isAlive else { return }
        e.isAlive = false
        e.node.isHidden = true
        if reward {
            kills += 1
            coinsRaw += e.kind == .tank ? 3 : 1
            emitSparks(at: e.node.position, count: e.kind == .tank ? 10 : 4,
                       tone: e.kind == .tank ? .armored : .enemy, speed: 140)
        }
    }

    // MARK: Side lanes

    /// Lanes are packed: each item follows the previous one by its own depth, so long runs
    /// of tiles read as a continuous column marching down the lane.
    private func spawnSideItems() {
        let level = config.level
        let speed = CGFloat(level.enemySpeed) * 0.95
        if unitItemIndex < level.unitLane.count, elapsed >= nextUnitItemTime {
            let item = level.unitLane[unitItemIndex]
            spawnSide(item, side: unitSide)
            unitItemIndex += 1
            nextUnitItemTime = elapsed + Double(Self.spacing(item) / speed)
        }
        if powerItemIndex < level.powerLane.count, elapsed >= nextPowerItemTime {
            let item = level.powerLane[powerItemIndex]
            spawnSide(item, side: -unitSide)
            powerItemIndex += 1
            nextPowerItemTime = elapsed + Double(Self.spacing(item) / speed)
        }
    }

    /// Lane-space depth each item occupies (tiles pack tightly, barrels and barricades need room).
    static func spacing(_ item: SideItem) -> CGFloat {
        switch item {
        case .add(let n) where n == 1: return 30
        case .coins(let c) where c < 50: return 30
        case .barricade: return 46
        case .power, .weapon: return 56
        default: return 38
        }
    }

    private func spawnSide(_ item: SideItem, side: CGFloat) {
        guard let s = sideItems.spawn() else { return }
        let n = Double(config.level.number)
        s.item = item
        s.side = side
        s.y = p.horizonY + 20
        s.pendingDamage = 0
        switch item {
        case .add(let k): s.maxHP = (2 + Double(k) * 0.8) * (1 + n * 0.3)
        case .multiply(let k): s.maxHP = 25 * Double(k) * (1 + n * 0.4)
        case .subtract: s.maxHP = 6 * (1 + n * 0.3)
        case .power: s.maxHP = 12 * (1 + n * 0.4)
        case .weapon: s.maxHP = 18 * (1 + n * 0.4)
        case .coins(let c): s.maxHP = (3 + Double(c) * 0.15) * (1 + n * 0.3)
        case .barricade(let hp): s.maxHP = Double(hp)
        }
        s.hp = s.maxHP
        s.visual.configure(item: item)
        s.node.isHidden = false
        layoutSide(s)
    }

    func layoutSide(_ s: SideEntity) {
        let laneW = p.laneWidth(s.y)
        s.sx = p.x(s.side * (1 + Perspective.laneEdge) / 2, s.y)
        s.halfWidth = laneW * 0.46
        s.node.position = CGPoint(x: s.sx, y: s.y)
        s.node.zPosition = 14 + (1 - p.t(s.y))
        s.visual.update(hp: s.hp, maxHP: s.maxHP, laneWidth: laneW, depthScale: p.scale(s.y))
    }

    func updateSideItems(_ dt: CGFloat) {
        let squadScreenX = p.x(squadX, squadY)
        for s in sideItems.active where s.isAlive {
            s.y -= CGFloat(config.level.enemySpeed) * 0.95 * p.scale(s.y) * dt
            layoutSide(s)
            s.damageTextTimer -= dt
            if s.pendingDamage > 0, s.damageTextTimer <= 0 {
                floatText("-\(Int(s.pendingDamage.rounded(.up)))", at: CGPoint(x: s.sx, y: s.y + 26), tone: .reward, size: 14)
                s.pendingDamage = 0
                s.damageTextTimer = 0.18
            }
            if s.y < squadY + 22, s.y > squadY - 14, abs(s.sx - squadScreenX) < s.halfWidth + 22 {
                collect(s, byShooting: false)
            } else if s.y < squadY - 50 {
                removeSide(s)
            }
        }
    }

    func damageSide(_ s: SideEntity, _ amount: Double) {
        s.hp -= amount
        s.pendingDamage += amount
        if s.hp <= 0 { collect(s, byShooting: true) }
    }

    func collect(_ s: SideEntity, byShooting: Bool) {
        guard s.isAlive else { return }
        let pos = CGPoint(x: s.sx, y: s.y)
        let squadPos = CGPoint(x: p.x(squadX, squadY), y: squadY + 40)
        let burst: Tone = s.item.isHarmful ? .danger : (s.item.isUnitItem ? .squad : .reward)
        emitSparks(at: pos, count: 18, tone: burst, speed: 220)
        AudioManager.shared.play(.gateBreak)
        Haptics.shared.play(.gateBreak)
        switch s.item {
        case .add(let n):
            changeSquad(by: n, at: squadPos)
        case .multiply(let k):
            changeSquad(by: squadCount * (k - 1), at: squadPos, prefix: "x\(k) ")
        case .subtract(let n):
            if byShooting {
                floatText("CLEARED", at: pos, tone: .reward, size: 14)
            } else {
                changeSquad(by: -n, at: squadPos)
                flashScreen()
            }
        case .power(let pw):
            powerTimers[pw] = config.powerDuration
            floatText(pw.title.uppercased(), at: squadPos, tone: .reward, size: 18)
        case .weapon(let w):
            // A barrel never downgrades the squad: a weaker gun than the one equipped becomes Overcharge.
            let rank = Weapon.allCases
            if rank.firstIndex(of: w)! > rank.firstIndex(of: config.weapon)! {
                tempWeapon = w
                tempWeaponTimer = config.powerDuration
                floatText(w.title.uppercased(), at: squadPos, tone: .weapon, size: 18)
            } else {
                powerTimers[.overcharge] = config.powerDuration
                floatText(PowerUp.overcharge.title.uppercased(), at: squadPos, tone: .reward, size: 18)
            }
        case .coins(let c):
            coinsRaw += Double(c)
            floatText("+\(c)", at: pos, tone: .reward, size: 18)
        case .barricade:
            if byShooting { coinsRaw += 5 }
        }
        removeSide(s)
    }

    private func removeSide(_ s: SideEntity) {
        s.isAlive = false
        s.node.isHidden = true
    }

    func changeSquad(by delta: Int, at pos: CGPoint, prefix: String = "") {
        let before = squadCount
        squadCount = min(max(squadCount + delta, 0), Self.squadCap)
        peakSquad = max(peakSquad, squadCount)
        let d = squadCount - before
        guard d != 0 else { return }
        floatText(prefix + (d > 0 ? "+\(d)" : "\(d)"), at: pos, tone: d > 0 ? .squad : .danger, size: 22)
    }

    // MARK: Lane swap

    func updateSwap(_ dt: Double) {
        let swaps = config.level.swapTimes
        guard nextSwapIndex < swaps.count else { return }
        let at = swaps[nextSwapIndex]
        let warnLead = 2.6
        if swapWarningUntil == nil, elapsed >= at - warnLead {
            swapWarningUntil = at
            AudioManager.shared.play(.warning)
            showBanner(text: "LANE SWAP", subtitle: "UNITS AND POWER-UPS TRADE SIDES", tone: .alert, arrows: true, duration: warnLead)
        }
        if swapWarningUntil != nil {
            environment.setSwapWarning(!config.reduceMotion, time: elapsed)
        }
        if elapsed >= at {
            unitSide = -unitSide
            environment.setSwapWarning(false, time: elapsed)
            environment.setLaneRoles(unitSide: unitSide, animated: true)
            swapWarningUntil = nil
            nextSwapIndex += 1
        }
    }
}
