import SpriteKit

extension GameScene {
    // MARK: Horde

    func updateSpawning(_ dt: Double) {
        let level = config.level
        if spawnedEnemies < level.enemyCount {
            spawnAccumulator += Double(level.enemyCount) / level.spawnDuration * dt
            // Front-load a little so the road is never empty in the first seconds.
            if elapsed < 1 { spawnAccumulator = max(spawnAccumulator, 3) }
            while spawnAccumulator >= 1, spawnedEnemies < level.enemyCount, enemies.hasFree {
                spawnAccumulator -= 1
                spawnedEnemies += 1
                let kind: EnemyKind = level.tankEvery > 0 && spawnedEnemies % level.tankEvery == 0
                    ? .tank : (spawnedEnemies % 5 == 0 ? .runner : .grunt)
                let wx = CGFloat.random(in: -0.5...0.5, using: &rng)
                spawnEnemy(kind: kind, wx: wx, y: p.horizonY + CGFloat.random(in: 0...30, using: &rng))
            }
        }

        spawnSideItems()

        if level.isBossLevel, !bossSpawned, elapsed >= level.spawnDuration * 0.8 {
            bossSpawned = true
            spawnBoss(level.boss!)
        }
    }

    @discardableResult
    func spawnEnemy(kind: EnemyKind, wx: CGFloat, y: CGFloat) -> Enemy? {
        guard let e = enemies.spawn() else { return nil }
        let tex = Textures.shared
        let hp = config.level.enemyHP
        e.kind = kind
        e.wx = wx
        e.y = y
        e.phase = CGFloat.random(in: 0...6.28)
        switch kind {
        case .grunt:
            e.node.texture = tex.grunt; e.node.size = CGSize(width: 26, height: 26)
            e.hp = hp; e.speed = CGFloat(config.level.enemySpeed); e.radius = 11; e.damage = 1
        case .tank:
            e.node.texture = tex.tank; e.node.size = CGSize(width: 38, height: 38)
            e.hp = hp * 5; e.speed = CGFloat(config.level.enemySpeed) * 0.7; e.radius = 16; e.damage = 4
        case .runner:
            e.node.texture = tex.runner; e.node.size = CGSize(width: 20, height: 20)
            e.hp = hp * 0.6; e.speed = CGFloat(config.level.enemySpeed) * 1.5; e.radius = 9; e.damage = 1
        }
        e.node.isHidden = false
        return e
    }

    func updateEnemies(_ dt: CGFloat) {
        let homeStart = p.horizonY * 0.6
        for e in enemies.active where e.isAlive {
            let sc = p.scale(e.y)
            e.y -= e.speed * sc * dt
            e.phase += dt * 3
            if e.y < homeStart {
                // The horde drifts toward the squad as it closes in.
                e.wx += (squadX - e.wx) * 0.45 * dt
            }
            e.wx = min(max(e.wx + sin(e.phase) * 0.03 * dt, -0.95), 0.95)
            e.sx = p.x(e.wx, e.y)
            e.node.position = CGPoint(x: e.sx, y: e.y)
            e.node.setScale(sc)
            e.node.zPosition = 10 + (1 - p.t(e.y)) * 2
            if e.y <= squadY + 8 {
                damageSquad(e.damage, fromBoss: false)
                emitSparks(at: e.node.position, count: 4, color: Palette.red, speed: 120)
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
                       color: e.kind == .tank ? Palette.purple : Palette.magenta, speed: 140)
        }
    }

    // MARK: Side lanes

    private func spawnSideItems() {
        let level = config.level
        let window = level.spawnDuration * 0.92
        if unitItemIndex < level.unitLane.count {
            let at = window * (Double(unitItemIndex) + 0.35) / Double(level.unitLane.count)
            if elapsed >= at {
                spawnSide(level.unitLane[unitItemIndex], side: unitSide)
                unitItemIndex += 1
            }
        }
        if powerItemIndex < level.powerLane.count {
            let at = window * (Double(powerItemIndex) + 0.75) / Double(level.powerLane.count)
            if elapsed >= at {
                spawnSide(level.powerLane[powerItemIndex], side: -unitSide)
                powerItemIndex += 1
            }
        }
    }

    private func spawnSide(_ item: SideItem, side: CGFloat) {
        guard let s = sideItems.spawn() else { return }
        let tex = Textures.shared
        let n = Double(config.level.number)
        s.item = item
        s.side = side
        s.y = p.horizonY + 20
        s.pendingDamage = 0
        s.shownHP = -1
        let color: UIColor
        switch item {
        case .add(let k):
            s.maxHP = (4 + Double(k) * 0.8) * (1 + n * 0.35)
            color = Palette.cyan
        case .multiply(let k):
            s.maxHP = 25 * Double(k) * (1 + n * 0.4)
            color = Palette.green
        case .subtract:
            s.maxHP = 6 * (1 + n * 0.3)
            color = Palette.red
        case .power:
            s.maxHP = 12 * (1 + n * 0.4)
            color = Palette.gold
        case .weapon:
            s.maxHP = 18 * (1 + n * 0.4)
            color = Palette.orange
        case .coins:
            s.maxHP = 10 * (1 + n * 0.35)
            color = Palette.gold
        }
        s.hp = s.maxHP
        s.node.color = color
        s.label.fontColor = .white
        s.bar.color = color
        if item.isUnitItem {
            s.node.texture = tex.gate
            s.label.text = item.label
            s.icon.isHidden = true
            s.bar.isHidden = false
        } else {
            s.node.texture = tex.crate
            s.icon.isHidden = false
            s.icon.color = color
            s.bar.isHidden = true
            switch item {
            case .power(let pw): s.icon.texture = tex.symbol(pw.symbol)
            case .weapon(let w): s.icon.texture = tex.symbol(w.symbol)
            default: s.icon.texture = tex.symbol("dollarsign.circle.fill")
            }
        }
        s.node.isHidden = false
        layoutSide(s)
    }

    func layoutSide(_ s: SideEntity) {
        let sc = p.scale(s.y)
        let laneW = p.halfWidth(s.y) * (1 - RoadNode.laneEdge)
        s.sx = p.x(s.side * (1 + RoadNode.laneEdge) / 2, s.y)
        s.halfWidth = laneW * 0.46
        s.node.position = CGPoint(x: s.sx, y: s.y)
        s.node.zPosition = 14 + (1 - p.t(s.y))
        if s.item.isUnitItem {
            s.node.size = CGSize(width: laneW * 0.95, height: laneW * 0.56)
            s.label.fontSize = 22 * sc
            s.label.position = CGPoint(x: 0, y: 2 * sc)
            let w = laneW * 0.7
            s.bar.position = CGPoint(x: -w / 2, y: -s.node.size.height * 0.32)
            s.bar.size = CGSize(width: w * CGFloat(max(s.hp, 0) / s.maxHP), height: 3 * sc)
        } else {
            s.node.size = CGSize(width: laneW * 0.85, height: laneW * 0.88)
            s.icon.size = CGSize(width: 26 * sc, height: 26 * sc)
            s.icon.position = CGPoint(x: 0, y: 8 * sc)
            s.label.fontSize = 16 * sc
            s.label.position = CGPoint(x: 0, y: -14 * sc)
            let shown = Int(max(s.hp, 0).rounded(.up))
            if shown != s.shownHP {
                s.shownHP = shown
                if case .coins(let c) = s.item { s.label.text = "+\(c)" } else { s.label.text = "\(shown)" }
            }
        }
    }

    func updateSideItems(_ dt: CGFloat) {
        let squadScreenX = p.x(squadX, squadY)
        for s in sideItems.active where s.isAlive {
            s.y -= CGFloat(config.level.enemySpeed) * 0.95 * p.scale(s.y) * dt
            layoutSide(s)
            s.damageTextTimer -= dt
            if s.pendingDamage > 0, s.damageTextTimer <= 0 {
                floatText("-\(Int(s.pendingDamage.rounded(.up)))", at: CGPoint(x: s.sx, y: s.y + 26), color: .white, size: 14)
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
        emitSparks(at: pos, count: 18, color: s.item.isHarmful ? Palette.red : Palette.gold, speed: 220)
        AudioManager.shared.play(.gateBreak)
        Haptics.shared.play(.gateBreak)
        switch s.item {
        case .add(let n):
            changeSquad(by: n, at: squadPos)
        case .multiply(let k):
            changeSquad(by: squadCount * (k - 1), at: squadPos, prefix: "x\(k) ")
        case .subtract(let n):
            if byShooting {
                floatText("CLEARED", at: pos, color: Palette.gold, size: 14)
            } else {
                changeSquad(by: -n, at: squadPos)
                flashScreen()
            }
        case .power(let pw):
            powerTimers[pw] = config.powerDuration
            floatText(pw.title.uppercased(), at: squadPos, color: Palette.gold, size: 18)
        case .weapon(let w):
            tempWeapon = w
            tempWeaponTimer = config.powerDuration
            floatText(w.title.uppercased(), at: squadPos, color: Palette.orange, size: 18)
        case .coins(let c):
            coinsRaw += Double(c)
            floatText("+\(c) COINS", at: pos, color: Palette.gold, size: 16)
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
        floatText(prefix + (d > 0 ? "+\(d)" : "\(d)"), at: pos, color: d > 0 ? Palette.cyan : Palette.red, size: 22)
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
            showBanner(text: "LANE SWAP", color: Palette.magenta, arrows: true, duration: warnLead)
        }
        if swapWarningUntil != nil {
            road.setWarning(!config.reduceMotion, phase: CGFloat(elapsed))
        }
        if elapsed >= at {
            unitSide = -unitSide
            road.setWarning(false, phase: 0)
            road.setLaneRoles(unitSide: unitSide, animated: true)
            swapWarningUntil = nil
            nextSwapIndex += 1
        }
    }
}
