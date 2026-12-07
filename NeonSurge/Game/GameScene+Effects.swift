import SpriteKit

extension GameScene {
    func emitSparks(at pt: CGPoint, count: Int, color: UIColor, speed: CGFloat) {
        let tex = Textures.shared.spark
        for _ in 0..<count {
            guard let s = particles.spawn() else { return }
            let a = CGFloat.random(in: 0...(2 * .pi))
            let v = speed * CGFloat.random(in: 0.4...1)
            s.x = pt.x; s.y = pt.y
            s.vx = cos(a) * v; s.vy = sin(a) * v
            s.maxLife = CGFloat.random(in: 0.25...0.5)
            s.life = s.maxLife
            s.startScale = 1; s.endScale = 0.2
            s.node.texture = tex
            s.node.size = CGSize(width: 9, height: 9)
            s.node.color = color
            s.node.colorBlendFactor = 1
            s.node.blendMode = .add
            s.node.alpha = 1
            s.node.isHidden = false
        }
    }

    func emitSmoke(at pt: CGPoint) {
        guard let s = particles.spawn() else { return }
        s.x = pt.x + .random(in: -2...2); s.y = pt.y
        s.vx = .random(in: -12...12); s.vy = -30
        s.maxLife = 0.55; s.life = 0.55
        s.startScale = 0.5; s.endScale = 1.6
        s.node.texture = Textures.shared.smoke
        s.node.size = CGSize(width: 16, height: 16)
        s.node.colorBlendFactor = 0
        s.node.blendMode = .alpha
        s.node.alpha = 0.8
        s.node.isHidden = false
    }

    func bigExplosion(at pt: CGPoint, color: UIColor) {
        emitSparks(at: pt, count: 40, color: color, speed: 320)
    }

    func floatText(_ text: String, at pt: CGPoint, color: UIColor, size: CGFloat) {
        guard let t = texts.spawn() else { return }
        t.node.text = text
        t.node.fontColor = color
        t.node.fontSize = size
        t.node.position = pt
        t.node.alpha = 1
        t.node.setScale(1)
        t.node.isHidden = false
        t.life = 0.9
    }

    func flashScreen() {
        guard !config.reduceMotion else { return }
        flash.removeAllActions()
        flash.alpha = 0.35
        flash.run(.fadeOut(withDuration: 0.3))
    }

    func addShake(_ amount: CGFloat) {
        guard !config.reduceMotion else { return }
        shake = max(shake, amount)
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

        if shake > 0.1 {
            world.position = CGPoint(x: .random(in: -shake...shake), y: .random(in: -shake...shake))
            shake *= 0.85
        } else if world.position != .zero {
            shake = 0
            world.position = .zero
        }
    }

    // MARK: Banner

    func buildBanner() {
        banner.removeAllChildren()
        let bar = SKSpriteNode(texture: Textures.shared.pixel, size: CGSize(width: size.width, height: 76))
        bar.name = "bar"
        bar.colorBlendFactor = 1
        bar.alpha = 0.55
        banner.addChild(bar)
        for (name, y) in [("edgeTop", CGFloat(38)), ("edgeBottom", -38)] {
            let edge = SKSpriteNode(texture: Textures.shared.pixel, size: CGSize(width: size.width, height: 2))
            edge.name = name
            edge.position.y = y
            edge.colorBlendFactor = 1
            banner.addChild(edge)
        }
        let title = SKLabelNode(fontNamed: "AvenirNext-HeavyItalic")
        title.name = "title"
        title.fontSize = 30
        title.verticalAlignmentMode = .center
        title.position.y = 8
        banner.addChild(title)
        let sub = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
        sub.name = "sub"
        sub.fontSize = 13
        sub.verticalAlignmentMode = .center
        sub.position.y = -20
        banner.addChild(sub)
        for (name, x) in [("left", -size.width * 0.38), ("right", size.width * 0.38)] {
            let arrow = SKLabelNode(fontNamed: "AvenirNext-Heavy")
            arrow.name = name
            arrow.fontSize = 26
            arrow.verticalAlignmentMode = .center
            arrow.text = name == "left" ? "<<" : ">>"
            arrow.position = CGPoint(x: x, y: 8)
            banner.addChild(arrow)
        }
        banner.position = CGPoint(x: size.width / 2, y: size.height * 0.55)
    }

    func showBanner(text: String, color: UIColor, arrows: Bool, duration: Double) {
        guard let bar = banner.childNode(withName: "bar") as? SKSpriteNode,
              let title = banner.childNode(withName: "title") as? SKLabelNode,
              let sub = banner.childNode(withName: "sub") as? SKLabelNode else { return }
        banner.removeAllActions()
        bar.color = color.withAlphaComponent(1).blended(with: .black, amount: 0.55)
        for name in ["edgeTop", "edgeBottom"] { (banner.childNode(withName: name) as? SKSpriteNode)?.color = color }
        title.text = text
        title.fontColor = .white
        sub.text = arrows ? "UNITS AND POWER-UPS TRADE SIDES" : ""
        sub.fontColor = color
        for name in ["left", "right"] {
            guard let a = banner.childNode(withName: name) as? SKLabelNode else { continue }
            a.isHidden = !arrows
            a.fontColor = color
            a.removeAllActions()
            if arrows && !config.reduceMotion {
                let dir: CGFloat = name == "left" ? -1 : 1
                let base = dir * size.width * 0.38
                a.run(.repeatForever(.sequence([
                    .moveTo(x: base + dir * 10, duration: 0.25),
                    .moveTo(x: base, duration: 0.25),
                ])))
            }
        }
        banner.isHidden = false
        banner.alpha = 0
        banner.setScale(config.reduceMotion ? 1 : 1.3)
        var steps: [SKAction] = [.group([.fadeIn(withDuration: 0.2), .scale(to: 1, duration: 0.2)])]
        if arrows && !config.reduceMotion {
            steps.append(.repeat(.sequence([.fadeAlpha(to: 0.55, duration: 0.2), .fadeAlpha(to: 1, duration: 0.2)]),
                                 count: max(1, Int((duration - 0.5) / 0.4))))
        } else {
            steps.append(.wait(forDuration: max(0.1, duration - 0.5)))
        }
        steps.append(.fadeOut(withDuration: 0.3))
        steps.append(.hide())
        banner.run(.sequence(steps))
    }
}

extension UIColor {
    func blended(with other: UIColor, amount: CGFloat) -> UIColor {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        other.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        return UIColor(red: r1 + (r2 - r1) * amount, green: g1 + (g2 - g1) * amount,
                       blue: b1 + (b2 - b1) * amount, alpha: a1 + (a2 - a1) * amount)
    }
}
