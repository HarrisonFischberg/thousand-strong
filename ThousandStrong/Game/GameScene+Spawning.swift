import SpriteKit

extension GameScene {
    // MARK: Horde

    func updateSpawning(_ dt: Double) {
        let level = config.level
        updateHordeSpawning()

        spawnSideItems()

        // The boss follows the last block of the horde onto the bridge (or comes anyway once the
        // level's horde time is up), so there is never an empty road while waiting for it.
        if level.isBossLevel, !bossSpawned, hordeSpawned >= level.enemyCount || elapsed >= level.spawnDuration * 0.8 {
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
        let hold = hordeHoldY
        for e in enemies.active where e.isAlive {
            let sc = p.scale(e.y)
            let before = e.y
            e.y -= e.speed * sc * dt
            // Brutes and minions behind the gate wait there with the horde, inside the middle lane
            // (a runner homing on a squad in a side lane must not slip round the gate's end).
            // Held is exactly what the gate shields (`isBehindGate`): anything the volleys can't
            // reach can't walk through it either; one already past the hold line stops where it is.
            let held = hold != nil && isBehindGate(wx: e.wx, y: before)
            if held, let hold { e.y = max(e.y, min(before, hold)) }
            e.phase += dt * 3
            // Ranks hold formation; only boss minions (spawned off-grid) drift toward the squad.
            if e.kind == .runner, e.y < homeStart, !held {
                e.wx += (squadX - e.wx) * 0.25 * dt
            }
            if held { e.wx = min(max(e.wx, -(Perspective.laneEdge - 0.06)), Perspective.laneEdge - 0.06) }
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
        if e.kind == .tank { cleared += 1 }
        if reward {
            kills += 1
            coinsRaw += e.kind == .tank ? 3 : 1
            emitSparks(at: e.node.position, count: e.kind == .tank ? 10 : 4,
                       tone: e.kind == .tank ? .armored : .enemy, speed: 140)
        }
    }

    // MARK: Side lanes

    /// The tile a lane falls back to once its scripted items run out.
    static let unitFiller = SideItem.add(1)
    static let powerFiller = SideItem.coins(5)

    /// Lanes are packed: each item follows the previous one by its own depth, so the columns
    /// read as continuous stacks of tiles from the squad's feet to the horizon. The level opens
    /// with both columns already filled; afterwards a new tile enters at the horizon as soon as
    /// the last one has moved a tile's depth down the road.
    func spawnSideItems() {
        guard finishAt == nil else { return }
        let level = config.level
        let entry = p.horizonY + 20
        if unitLaneNextY == nil {
            let start = squadY + (p.horizonY - squadY) * 0.3
            unitLaneNextY = start
            powerLaneNextY = start
        }
        while let y = unitLaneNextY, y <= entry {
            let scripted = unitItemIndex < level.unitLane.count
            let item = scripted ? level.unitLane[unitItemIndex] : Self.unitFiller
            guard spawnSide(item, side: unitSide, y: y, contactOnly: !scripted) else { break }
            unitItemIndex += 1
            unitLaneNextY = y + Self.spacing(item)
        }
        while let y = powerLaneNextY, y <= entry {
            let scripted = powerItemIndex < powerLane.count
            let item = scripted ? powerLane[powerItemIndex] : Self.powerFiller
            guard spawnSide(item, side: -unitSide, y: y, contactOnly: !scripted) else { break }
            powerItemIndex += 1
            powerLaneNextY = y + Self.spacing(item)
        }
    }

    /// The lanes' spawn cursors ride down the road with the tiles (and wait with them behind a wall).
    func advanceLaneCursors(by step: CGFloat, held: (CGFloat) -> Bool) {
        if let y = unitLaneNextY, !held(unitSide) { unitLaneNextY = y - step * p.scale(y) }
        if let y = powerLaneNextY, !held(-unitSide) { powerLaneNextY = y - step * p.scale(y) }
    }

    /// Where each side lane's column is held this frame (nil = it flows). A standing panel holds
    /// every tile at or behind the wall line once the first of them has reached the gap behind
    /// it; a panel waiting to be rebuilt holds only the tiles behind that gap, so the ones
    /// crossing the line clear it. Tiles in front of the hold line keep moving.
    func laneHolds(step: CGFloat) -> (left: CGFloat?, right: CGFloat?) {
        guard !gates.isEmpty else { return (nil, nil) }
        let y = wallY
        let queue = y + Self.wallGap
        func hold(_ side: CGFloat) -> CGFloat? {
            let line: CGFloat
            if standingWall(side: side) != nil { line = y } else if rebuildPending(side: side) { line = queue - 1 } else { return nil }
            var front = CGFloat.infinity
            for s in sideItems.active where s.isAlive && s.side == side && s.y >= line { front = min(front, s.y) }
            return front < queue + step ? line : nil
        }
        return (hold(-1), hold(1))
    }

    /// Lane-space depth each item occupies (tiles pack tightly, barrels and barricades need room).
    static func spacing(_ item: SideItem) -> CGFloat {
        switch item {
        case .add(let n) where n == 1: return 27
        case .coins: return 27
        case .power, .weapon, .airStrike: return 56
        default: return 38
        }
    }

    /// Returns false (and places nothing) when the pool is full; the caller retries next frame
    /// instead of skipping the item.
    @discardableResult
    func spawnSide(_ item: SideItem, side: CGFloat, y: CGFloat, contactOnly: Bool = false) -> Bool {
        guard let s = sideItems.spawn() else { sideDropped += 1; return false }
        sideSpawned += 1
        let n = Double(config.level.number)
        s.item = item
        s.side = side
        s.y = y
        s.contactOnly = contactOnly
        switch item {
        case .add(let k): s.maxHP = (2 + Double(k) * 0.8) * (1 + n * 0.3)
        case .multiply(let k): s.maxHP = 25 * Double(k) * (1 + n * 0.4)
        case .subtract: s.maxHP = 6 * (1 + n * 0.3)
        case .power, .airStrike: s.maxHP = 12 * (1 + n * 0.4)
        case .weapon: s.maxHP = 18 * (1 + n * 0.4)
        case .coins(let c): s.maxHP = (3 + Double(c) * 0.15) * (1 + n * 0.3)
        }
        s.hp = s.maxHP
        s.visual.configure(item: item)
        s.node.isHidden = false
        layoutSide(s)
        return true
    }

    func layoutSide(_ s: SideEntity) {
        let laneW = p.laneWidth(s.y)
        s.sx = p.x(s.side * (1 + Perspective.laneEdge) / 2, s.y)
        s.halfWidth = laneW * 0.46
        s.node.position = CGPoint(x: s.sx, y: s.y)
        s.node.zPosition = 14 + (1 - p.t(s.y))
        s.visual.update(hp: Double(config.level.displayHP(s.hp)), maxHP: Double(config.level.displayHP(s.maxHP)),
                        laneWidth: laneW, depthScale: p.scale(s.y))
    }

    func updateSideItems(_ dt: CGFloat) {
        let squadScreenX = p.x(squadX, squadY)
        let step = CGFloat(config.level.enemySpeed) * 0.95 * dt
        let holds = laneHolds(step: step)
        let telegraph = Experiments.isOn(.hazardTelegraph)
        let lookAhead = CGFloat(config.level.enemySpeed) * 0.95 * Self.telegraphSeconds
        advanceLaneCursors(by: step) { ($0 < 0 ? holds.left : holds.right) != nil }
        for s in sideItems.active where s.isAlive {
            if let line = s.side < 0 ? holds.left : holds.right, s.y >= line {
                // Held in the queue.
            } else {
                s.y -= step * p.scale(s.y)
            }
            // No floating damage readouts over the columns: numbered tiles show their own count
            // and pickups their HP plate, so nothing piles text onto the tiles.
            layoutSide(s)
            if telegraph, s.item.isHarmful {
                let on = Self.isThreatened(side: s.side, y: s.y, squadX: squadX, squadY: squadY, lookAhead: lookAhead)
                s.visual.setWarning(on, time: elapsed, steady: config.reduceMotion)
            }
            if s.y < squadY + 22, s.y > squadY - 14, abs(s.sx - squadScreenX) < s.halfWidth + 22 {
                collect(s, byShooting: false)
            } else if s.y < squadY - 50 {
                removeSide(s)
            }
        }
    }

    /// Seconds of travel before the squad reaches a minus tile when it starts to warn.
    static let telegraphSeconds: CGFloat = 1.5

    /// True when a minus tile is ahead of the squad, within `lookAhead`, in the lane the squad is in.
    /// `side` is -1 / +1 like `SideEntity.side`; `squadX` is in the same -1...1 lane units.
    static func isThreatened(side: CGFloat, y: CGFloat, squadX: CGFloat, squadY: CGFloat, lookAhead: CGFloat) -> Bool {
        guard y > squadY, y - squadY <= lookAhead else { return false }
        return abs(squadX - side * 0.75) < 0.6
    }

    func damageSide(_ s: SideEntity, _ amount: Double) {
        s.hp -= amount
        if s.hp <= 0 { collect(s, byShooting: true) }
    }

    /// Gains rise in pitch with their size and running into a minus tile thuds; everything else
    /// (power-ups, weapons, coins, shot tiles) keeps the original chime.
    private func playPickupFeedback(_ item: SideItem, byShooting: Bool) {
        var sound = SFX.gateBreak
        var haptic = HapticEvent.gateBreak
        if finishAt == nil {
            // Pick the sound from what the squad will really gain: a full squad or a decided run gets the old chime.
            let room = max(Self.squadCap - squadCount, 0)
            switch item {
            case .add(let n) where min(n, room) > 0: sound = .squadGain(min(n, room))
            case .multiply(let k) where min(squadCount * (k - 1), room) > 0: sound = .squadGain(min(squadCount * (k - 1), room))
            case .subtract where !byShooting: sound = .squadLoss; haptic = .squadLoss
            case .airStrike: sound = .bossHit; haptic = .airStrike
            default: break
            }
        }
        AudioManager.shared.play(sound)
        Haptics.shared.play(haptic)
    }

    func collect(_ s: SideEntity, byShooting: Bool) {
        guard s.isAlive else { return }
        let pos = CGPoint(x: s.sx, y: s.y)
        let squadPos = squadLabelSpot
        let burst: Tone = s.item.isHarmful ? .danger : (s.item.isUnitItem ? .squad : .reward)
        emitSparks(at: pos, count: 18, tone: burst, speed: 220)
        playPickupFeedback(s.item, byShooting: byShooting)
        switch s.item {
        case .add(let n):
            changeSquad(by: n, at: squadPos)
        case .multiply(let k):
            changeSquad(by: squadCount * (k - 1), at: squadPos, prefix: "x\(k) ")
        case .subtract(let n):
            if byShooting {
                floatText("CLEARED", at: squadPos, tone: .reward, size: 14)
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
            if rank.firstIndex(of: w)! > rank.firstIndex(of: currentWeapon)! {
                tempWeapon = w
                tempWeaponTimer = config.powerDuration
                floatText(w.title.uppercased(), at: squadPos, tone: .weapon, size: 18)
            } else {
                powerTimers[.overcharge] = config.powerDuration
                floatText(PowerUp.overcharge.title.uppercased(), at: squadPos, tone: .reward, size: 18)
            }
        case .coins(let c):
            coinsRaw += Double(c)
            // The tile already showed its value; the running total pops up beside the squad,
            // not over the column where the next tiles' numerals stand.
            mergeCoinText(c, side: s.side, at: squadPos)
        case .airStrike:
            callAirStrike()
        }
        removeSide(s)
    }

    /// Where text about the squad pops up: just above it, pulled into the middle lane so it
    /// never lies over a tile column (tiles slide down through a label that rises up).
    var squadLabelSpot: CGPoint {
        let span = Perspective.laneEdge - 0.22
        return CGPoint(x: p.x(min(max(squadX, -span), span), squadY), y: squadY + 40)
    }

    private func removeSide(_ s: SideEntity) {
        s.isAlive = false
        s.node.isHidden = true
    }

    func changeSquad(by delta: Int, at pos: CGPoint, prefix: String = "") {
        // Once the run is decided (victory or defeat) the squad count is final.
        guard finishAt == nil else { return }
        let before = squadCount
        squadCount = min(max(squadCount + delta, 0), Self.squadCap)
        peakSquad = max(peakSquad, squadCount)
        let d = squadCount - before
        guard d != 0 else { return }
        if !prefix.isEmpty {
            floatText(prefix + (d > 0 ? "+\(d)" : "\(d)"), at: pos, tone: d > 0 ? .squad : .danger, size: 22)
            return
        }
        if squadTextDelta != 0, (squadTextDelta > 0) != (d > 0) { flushSquadText(force: true) }
        if squadTextDelta == 0 { squadTextPos = pos }
        squadTextDelta += d
        flushSquadText(force: false)
    }

    /// Shows the pending squad change at most every 0.3 s. While the last "+N" is still up, a
    /// change of the same sign adds into it (one growing "+N" instead of a stack of "+1"s).
    func flushSquadText(force: Bool) {
        guard squadTextDelta != 0, force || elapsed - squadTextAt >= 0.3 else { return }
        let d = squadTextDelta
        squadTextDelta = 0
        squadTextAt = elapsed
        if let l = live(squadLabel), (squadLabelTotal > 0) == (d > 0) {
            squadLabelTotal += d
            refresh(l, text: squadLabelTotal > 0 ? "+\(squadLabelTotal)" : "\(squadLabelTotal)",
                    tone: d > 0 ? .squad : .danger, size: 22)
        } else {
            squadLabelTotal = d
            squadLabel = floatText(d > 0 ? "+\(d)" : "\(d)", at: squadTextPos, tone: d > 0 ? .squad : .danger, size: 22).map { ($0, $0.serial, elapsed) }
        }
    }

    /// Coin tiles from one lane shot or walked through in quick succession share one growing "+N".
    func mergeCoinText(_ c: Int, side: CGFloat, at pos: CGPoint) {
        if let l = live(coinLabel), elapsed - coinLabelAt < 0.6, side == coinLabelSide {
            coinLabelTotal += c
            refresh(l, text: "+\(coinLabelTotal)", tone: .reward, size: 18)
        } else {
            coinLabelTotal = c
            coinLabel = floatText("+\(c)", at: pos, tone: .reward, size: 18).map { ($0, $0.serial, elapsed) }
            coinLabelSide = side
        }
        coinLabelAt = elapsed
    }

    /// The held label if it is still the one we spawned, still has a moment left, and popped up
    /// recently (it stays where it was placed, clear of other text, so it isn't kept up long
    /// enough for the squad to wander under it).
    private func live(_ held: (text: FloatText, serial: Int, at: Double)?) -> FloatText? {
        guard let held, held.text.isAlive, held.text.serial == held.serial, held.text.life > 0.2,
              elapsed - held.at < 1.2 else { return nil }
        return held.text
    }

    /// Restarts a live label with new text, where it stands.
    private func refresh(_ l: FloatText, text: String, tone: Tone, size: CGFloat) {
        l.visual.set(text: text, tone: tone, size: size)
        l.life = 0.9
        l.node.alpha = 1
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
