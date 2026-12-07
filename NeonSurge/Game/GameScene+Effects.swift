import SpriteKit

/// Effect plumbing: logic decides when and where, the art layer decides the look.
extension GameScene {
    func emitSparks(at pt: CGPoint, count: Int, tone: Tone, speed: CGFloat) {
        if art.emitBurst(at: pt, count: count, tone: tone, speed: speed) { return }
        for _ in 0..<count {
            guard let s = particles.spawn() else { return }
            let a = CGFloat.random(in: 0...(2 * .pi))
            let v = speed * CGFloat.random(in: 0.4...1)
            s.x = pt.x; s.y = pt.y
            s.vx = cos(a) * v; s.vy = sin(a) * v
            s.maxLife = CGFloat.random(in: 0.25...0.5)
            s.life = s.maxLife
            s.startScale = 1; s.endScale = 0.2
            art.skinParticle(s.node, kind: .spark(tone))
            s.node.alpha = 1
            s.node.isHidden = false
        }
    }

    func emitSmoke(at pt: CGPoint) {
        if art.emitSmoke(at: pt) { return }
        guard let s = particles.spawn() else { return }
        s.x = pt.x + .random(in: -2...2); s.y = pt.y
        s.vx = .random(in: -12...12); s.vy = -30
        s.maxLife = 0.55; s.life = 0.55
        s.startScale = 0.5; s.endScale = 1.6
        art.skinParticle(s.node, kind: .smoke)
        s.node.alpha = 0.8
        s.node.isHidden = false
    }

    func bigExplosion(at pt: CGPoint, tone: Tone) {
        emitSparks(at: pt, count: 40, tone: tone, speed: 320)
    }

    @discardableResult
    func floatText(_ text: String, at pt: CGPoint, tone: Tone, size: CGFloat) -> FloatText? {
        guard let t = texts.spawn() else { return nil }
        textSerial += 1
        t.serial = textSerial
        t.visual.set(text: text, tone: tone, size: size)
        // Keep the whole label on screen (pickup names pop up beside a squad at the lane edge).
        let half = min(CGFloat(text.count) * size * 0.32 + 8, self.size.width / 2)
        t.node.position = CGPoint(x: min(max(pt.x, half), self.size.width - half), y: pt.y)
        t.node.alpha = 1
        t.node.isHidden = false
        t.life = 0.9
        return t
    }

    func flashScreen() {
        guard !config.reduceMotion else { return }
        hitFlash.flash()
    }

    func addShake(_ amount: CGFloat) {
        guard !config.reduceMotion else { return }
        shake = max(shake, amount)
    }

    func showBanner(text: String, subtitle: String = "", tone: Tone, arrows: Bool, emblem: BannerEmblem = .none, duration: Double) {
        banner.show(text: text, subtitle: subtitle, tone: tone, arrows: arrows, emblem: emblem, duration: duration,
                    reduceMotion: config.reduceMotion)
    }

    func updateEffects(_ dt: CGFloat) {
        for s in particles.active where s.isAlive {
            s.life -= dt
            if s.life <= 0 {
                s.isAlive = false
                s.node.isHidden = true
                continue
            }
            s.x += s.vx * dt; s.y += s.vy * dt
            s.vx *= 0.94; s.vy *= 0.94
            let k = s.life / s.maxLife
            s.node.position = CGPoint(x: s.x, y: s.y)
            s.node.setScale(s.endScale + (s.startScale - s.endScale) * k)
            s.node.alpha = k
        }
        particles.compact()

        for t in texts.active where t.isAlive {
            t.life -= dt
            if t.life <= 0 {
                t.isAlive = false
                t.node.isHidden = true
                continue
            }
            t.node.position.y += 40 * dt
            t.node.alpha = min(1, t.life * 2.5)
        }
        texts.compact()

        var offset = CGPoint.zero
        if shake > 0.1 {
            offset = CGPoint(x: .random(in: -shake...shake), y: .random(in: -shake...shake))
            shake *= 0.85
        } else {
            shake = 0
        }
        shakeOffset = offset
        if p.depthShrink > 0 {
            world.position = offset          // 2D: shake the whole layer
        }
        environment.setCamera(squadX: p.x(squadX, squadY), shake: offset)
    }
}
