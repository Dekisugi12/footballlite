import SpriteKit

final class MatchScene: SKScene {
    enum State { case kickoff, playing, goalScored, fullTime }

    // MARK: Cấu hình
    private let matchLength: CGFloat = 120      // giây thật cho 90 phút
    private let goalWidth: CGFloat = 190
    private let userSpeed: CGFloat = 205
    private let mateSpeed: CGFloat = 185
    private let aiSpeed: CGFloat = 178
    private let aiTackleRate: CGFloat = 1.1

    // MARK: Trạng thái
    private var pitch = CGRect.zero
    private var players: [Player] = []
    private let ball = Ball()
    private var holder: Player?
    private var controlled: Player!
    private var score = [0, 0]
    private var state: State = .kickoff
    private var stateTimer: CGFloat = 0
    private var matchClock: CGFloat = 0
    private var lastUpdate: TimeInterval = 0
    private var switchLock: CGFloat = 0
    private var lastConceded = 1

    // MARK: Điều khiển
    private var joyTouch: UITouch?
    private var joyCenter = CGPoint.zero
    private var joyVec = CGVector.zero
    private var buttonTouches: [UITouch: ButtonKind] = [:]
    private var buttons: [ButtonKind: ControlButton] = [:]
    private var sprintHeld = false
    private var shootCharging = false
    private var shootCharge: CGFloat = 0

    // MARK: Node giao diện
    private let joyBase = SKShapeNode(circleOfRadius: 70)
    private let joyKnob = SKShapeNode(circleOfRadius: 30)
    private let shootRing = SKShapeNode(circleOfRadius: 62)
    private let indicator = SKShapeNode()
    private let scoreLabel = SKLabelNode(fontNamed: "Helvetica-Bold")
    private let timeLabel = SKLabelNode(fontNamed: "Helvetica-Bold")
    private let banner = SKLabelNode(fontNamed: "Helvetica-Bold")
    private let hintLabel = SKLabelNode(fontNamed: "Helvetica-Bold")
    private let overlay = SKNode()
    private let overlayTitle = SKLabelNode(fontNamed: "Helvetica-Bold")
    private let overlayResult = SKLabelNode(fontNamed: "Helvetica-Bold")
    private let overlayHint = SKLabelNode(fontNamed: "Helvetica-Bold")

    // MARK: - Khởi tạo

    override func didMove(to view: SKView) {
        backgroundColor = SKColor(red: 0.09, green: 0.34, blue: 0.14, alpha: 1)
        pitch = CGRect(x: 110, y: 70, width: size.width - 220, height: size.height - 140)
        buildPitch()
        buildPlayers()
        addChild(ball.node)
        buildHUD()
        buildControls()
        resetKickoff(receiving: 0)
    }

    private func buildPitch() {
        let stripes = 14
        let sw = pitch.width / CGFloat(stripes)
        for i in 0..<stripes where i % 2 == 0 {
            let s = SKSpriteNode(color: SKColor(white: 1, alpha: 0.04),
                                 size: CGSize(width: sw, height: pitch.height))
            s.anchorPoint = .zero
            s.position = CGPoint(x: pitch.minX + CGFloat(i) * sw, y: pitch.minY)
            s.zPosition = -9
            addChild(s)
        }

        func line(_ n: SKShapeNode) {
            n.strokeColor = SKColor(white: 1, alpha: 0.85)
            n.lineWidth = 3
            n.fillColor = .clear
            n.zPosition = -8
            addChild(n)
        }

        line(SKShapeNode(rect: pitch))

        let mid = CGMutablePath()
        mid.move(to: CGPoint(x: pitch.midX, y: pitch.minY))
        mid.addLine(to: CGPoint(x: pitch.midX, y: pitch.maxY))
        line(SKShapeNode(path: mid))

        let circle = SKShapeNode(circleOfRadius: 75)
        circle.position = CGPoint(x: pitch.midX, y: pitch.midY)
        line(circle)

        let spot = SKShapeNode(circleOfRadius: 5)
        spot.fillColor = .white
        spot.strokeColor = .clear
        spot.position = CGPoint(x: pitch.midX, y: pitch.midY)
        spot.zPosition = -8
        addChild(spot)

        let boxW = pitch.width * 0.14
        let boxH = pitch.height * 0.52
        let sixW = pitch.width * 0.055
        let sixH = goalWidth + 40
        for left in [true, false] {
            let bx = left ? pitch.minX : pitch.maxX - boxW
            line(SKShapeNode(rect: CGRect(x: bx, y: pitch.midY - boxH / 2, width: boxW, height: boxH)))
            let sx = left ? pitch.minX : pitch.maxX - sixW
            line(SKShapeNode(rect: CGRect(x: sx, y: pitch.midY - sixH / 2, width: sixW, height: sixH)))
            let nx = left ? pitch.minX - 40 : pitch.maxX
            let net = SKShapeNode(rect: CGRect(x: nx, y: pitch.midY - goalWidth / 2, width: 40, height: goalWidth))
            line(net)
            net.fillColor = SKColor(white: 1, alpha: 0.18)
        }
    }

    private func buildPlayers() {
        let formation: [(Role, CGPoint)] = [
            (.keeper, CGPoint(x: 0.035, y: 0.5)),
            (.defender, CGPoint(x: 0.22, y: 0.27)),
            (.defender, CGPoint(x: 0.22, y: 0.73)),
            (.midfielder, CGPoint(x: 0.45, y: 0.5)),
            (.forward, CGPoint(x: 0.68, y: 0.3)),
            (.forward, CGPoint(x: 0.68, y: 0.7))
        ]
        for team in 0..<2 {
            for (role, f) in formation {
                let color: SKColor
                if role == .keeper {
                    color = team == 0 ? SKColor(red: 1, green: 0.65, blue: 0.1, alpha: 1)
                                      : SKColor(red: 0.6, green: 0.3, blue: 0.85, alpha: 1)
                } else {
                    color = team == 0 ? SKColor(red: 0.12, green: 0.45, blue: 1, alpha: 1)
                                      : SKColor(red: 0.92, green: 0.2, blue: 0.2, alpha: 1)
                }
                let p = Player(team: team, role: role, formation: f, color: color)
                players.append(p)
                addChild(p.node)
            }
        }
        controlled = players[3]

        let path = CGMutablePath()
        path.move(to: CGPoint(x: -10, y: 8))
        path.addLine(to: CGPoint(x: 10, y: 8))
        path.addLine(to: CGPoint(x: 0, y: -7))
        path.closeSubpath()
        indicator.path = path
        indicator.fillColor = SKColor(red: 1, green: 0.9, blue: 0.1, alpha: 1)
        indicator.strokeColor = .black
        indicator.lineWidth = 1.5
        indicator.zPosition = 7
        addChild(indicator)
    }

    private func buildHUD() {
        let w = size.width
        let h = size.height

        let bg = SKShapeNode(rect: CGRect(x: -150, y: -36, width: 300, height: 72), cornerRadius: 16)
        bg.fillColor = SKColor(white: 0, alpha: 0.5)
        bg.strokeColor = .clear
        bg.position = CGPoint(x: w / 2, y: h - 40)
        bg.zPosition = 20
        addChild(bg)

        scoreLabel.fontSize = 30
        scoreLabel.fontColor = .white
        scoreLabel.verticalAlignmentMode = .center
        scoreLabel.position = CGPoint(x: w / 2, y: h - 28)
        scoreLabel.zPosition = 21
        addChild(scoreLabel)

        timeLabel.fontSize = 18
        timeLabel.fontColor = SKColor(white: 1, alpha: 0.85)
        timeLabel.verticalAlignmentMode = .center
        timeLabel.position = CGPoint(x: w / 2, y: h - 58)
        timeLabel.zPosition = 21
        addChild(timeLabel)
        refreshScore()

        banner.fontSize = 84
        banner.fontColor = SKColor(red: 1, green: 0.92, blue: 0.2, alpha: 1)
        banner.verticalAlignmentMode = .center
        banner.position = CGPoint(x: w / 2, y: h / 2 + 30)
        banner.zPosition = 40
        banner.alpha = 0
        addChild(banner)

        hintLabel.text = "Kéo ngón tay ở nửa trái màn hình để di chuyển"
        hintLabel.fontSize = 24
        hintLabel.fontColor = SKColor(white: 1, alpha: 0.9)
        hintLabel.position = CGPoint(x: w / 2, y: 30)
        hintLabel.zPosition = 25
        addChild(hintLabel)
        hintLabel.run(.sequence([.wait(forDuration: 6), .fadeOut(withDuration: 1)]))

        // Màn hình kết thúc trận
        let dim = SKSpriteNode(color: SKColor(white: 0, alpha: 0.65), size: size)
        dim.anchorPoint = .zero
        overlay.addChild(dim)
        overlayTitle.text = "FULL TIME"
        overlayTitle.fontSize = 70
        overlayTitle.fontColor = .white
        overlayTitle.position = CGPoint(x: w / 2, y: h / 2 + 70)
        overlayResult.fontSize = 44
        overlayResult.fontColor = SKColor(red: 1, green: 0.92, blue: 0.2, alpha: 1)
        overlayResult.position = CGPoint(x: w / 2, y: h / 2 - 10)
        overlayHint.text = "Chạm màn hình để chơi lại"
        overlayHint.fontSize = 26
        overlayHint.fontColor = SKColor(white: 1, alpha: 0.85)
        overlayHint.position = CGPoint(x: w / 2, y: h / 2 - 80)
        overlay.addChild(overlayTitle)
        overlay.addChild(overlayResult)
        overlay.addChild(overlayHint)
        overlay.zPosition = 50
        overlay.isHidden = true
        addChild(overlay)
    }

    private func buildControls() {
        let w = size.width
        let defs: [(ButtonKind, CGPoint, CGFloat, String)] = [
            (.shoot, CGPoint(x: w - 150, y: 150), 62, "SHOOT"),
            (.pass, CGPoint(x: w - 320, y: 110), 50, "PASS"),
            (.sprint, CGPoint(x: w - 270, y: 270), 44, "RUN")
        ]
        for (kind, c, r, t) in defs {
            let b = ControlButton(kind: kind, center: c, radius: r, text: t)
            addChild(b.node)
            buttons[kind] = b
        }

        shootRing.position = CGPoint(x: w - 150, y: 150)
        shootRing.strokeColor = SKColor(red: 1, green: 0.9, blue: 0.1, alpha: 1)
        shootRing.fillColor = .clear
        shootRing.lineWidth = 6
        shootRing.zPosition = 31
        shootRing.isHidden = true
        addChild(shootRing)

        joyBase.fillColor = SKColor(white: 1, alpha: 0.12)
        joyBase.strokeColor = SKColor(white: 1, alpha: 0.5)
        joyBase.lineWidth = 3
        joyBase.zPosition = 30
        joyBase.isHidden = true
        addChild(joyBase)

        joyKnob.fillColor = SKColor(white: 1, alpha: 0.4)
        joyKnob.strokeColor = .clear
        joyKnob.zPosition = 31
        joyKnob.isHidden = true
        addChild(joyKnob)
    }

    // MARK: - Hình học sân

    private func attackDir(_ team: Int) -> CGFloat { team == 0 ? 1 : -1 }

    private func goalCenter(attacking team: Int) -> CGPoint {
        team == 0 ? CGPoint(x: pitch.maxX, y: pitch.midY) : CGPoint(x: pitch.minX, y: pitch.midY)
    }

    private func ownGoalCenter(_ team: Int) -> CGPoint { goalCenter(attacking: 1 - team) }

    private func homePosition(_ p: Player) -> CGPoint {
        let dir = attackDir(p.team)
        let hasBall = holder?.team == p.team
        var nx = p.formation.x
        switch p.role {
        case .defender: nx += hasBall ? 0.07 : -0.02
        case .midfielder: nx += hasBall ? 0.12 : -0.04
        case .forward: nx += hasBall ? 0.12 : -0.08
        case .keeper: break
        }
        var x = (p.team == 0 ? pitch.minX : pitch.maxX) + dir * nx * pitch.width
        x += (ball.pos.x - pitch.midX) * 0.22
        var y = pitch.minY + p.formation.y * pitch.height
        y += (ball.pos.y - pitch.midY) * 0.18
        x = clampf(x, pitch.minX + 30, pitch.maxX - 30)
        y = clampf(y, pitch.minY + 30, pitch.maxY - 30)
        return CGPoint(x: x, y: y)
    }

    // MARK: - Luồng trận đấu

    private func resetKickoff(receiving team: Int) {
        holder = nil
        ball.vel = .zero
        switchLock = 0
        shootCharging = false
        shootCharge = 0
        for p in players {
            p.vel = .zero
            p.noGrab = 0
            p.protect = 0
            p.tackleTimer = 0
            p.tackleCooldown = 0
            p.holdTime = 0
            p.think = CGFloat.random(in: 0.2...0.5)
            let dir = attackDir(p.team)
            p.facing = CGVector(dx: dir, dy: 0)
            let nx = min(p.formation.x, 0.44)
            let x = (p.team == 0 ? pitch.minX : pitch.maxX) + dir * nx * pitch.width
            let y = pitch.minY + p.formation.y * pitch.height
            p.pos = CGPoint(x: x, y: y)
        }
        let taker = players[team * 6 + 3]
        taker.pos = CGPoint(x: pitch.midX - attackDir(team) * 16, y: pitch.midY)
        taker.protect = 0.8
        holder = taker
        ball.pos = taker.pos + taker.facing * 24
        controlled = players[3]
        updateControlled()

        state = .kickoff
        stateTimer = 0
        banner.removeAllActions()
        banner.text = "KICK OFF"
        banner.setScale(1)
        banner.alpha = 1
    }

    private func restart() {
        score = [0, 0]
        matchClock = 0
        refreshScore()
        overlay.isHidden = true
        resetKickoff(receiving: 0)
    }

    private func endMatch() {
        state = .fullTime
        stateTimer = 0
        holder = nil
        shootCharging = false
        sprintHeld = false
        overlayResult.text = "YOU \(score[0]) - \(score[1]) CPU"
        if score[0] > score[1] {
            overlayTitle.text = "BẠN THẮNG!"
        } else if score[0] < score[1] {
            overlayTitle.text = "BẠN THUA"
        } else {
            overlayTitle.text = "HÒA"
        }
        overlay.isHidden = false
    }

    private func goalScored(by team: Int) {
        score[team] += 1
        lastConceded = 1 - team
        holder = nil
        ball.vel = ball.vel * 0.25
        state = .goalScored
        stateTimer = 0
        shootCharging = false
        shootCharge = 0
        banner.removeAllActions()
        banner.text = "GOAL!"
        banner.alpha = 1
        banner.setScale(0.4)
        banner.run(.scale(to: 1, duration: 0.25))
        refreshScore()
    }

    private func refreshScore() {
        scoreLabel.text = "YOU  \(score[0]) - \(score[1])  CPU"
    }

    // MARK: - Vòng lặp

    override func update(_ currentTime: TimeInterval) {
        var dt: CGFloat = 1.0 / 60.0
        if lastUpdate > 0 { dt = CGFloat(currentTime - lastUpdate) }
        lastUpdate = currentTime
        dt = min(max(dt, 0.001), 1.0 / 20.0)
        stateTimer += dt

        switch state {
        case .kickoff:
            if stateTimer > 1.4 {
                state = .playing
                stateTimer = 0
                banner.removeAllActions()
                banner.run(.fadeOut(withDuration: 0.3))
            }
        case .playing:
            stepPlaying(dt)
        case .goalScored:
            stepGoal(dt)
            if stateTimer > 2.8 {
                banner.removeAllActions()
                resetKickoff(receiving: lastConceded)
            }
        case .fullTime:
            break
        }
        syncVisuals()
    }

    private func stepPlaying(_ dt: CGFloat) {
        matchClock += dt
        if matchClock >= matchLength {
            endMatch()
            return
        }
        if switchLock > 0 { switchLock -= dt }
        for p in players {
            p.noGrab = max(0, p.noGrab - dt)
            p.protect = max(0, p.protect - dt)
            p.tackleTimer = max(0, p.tackleTimer - dt)
            p.tackleCooldown = max(0, p.tackleCooldown - dt)
        }
        updateControlled()
        if shootCharging { shootCharge = min(1, shootCharge + dt / 0.8) }

        for p in players {
            let desired: CGVector
            if p === controlled {
                desired = userDesired(p)
            } else {
                desired = aiDesired(p, dt)
            }
            move(p, desired: desired, dt: dt)
        }
        separate()
        updateBall(dt)
        if state != .playing { return }
        tryGrabs()
        tryTackles(dt)
    }

    private func stepGoal(_ dt: CGFloat) {
        ball.pos = ball.pos + ball.vel * dt
        ball.vel = ball.vel * exp(-3 * dt)
        let r = ball.radius
        if ball.pos.x < pitch.midX {
            let netX = pitch.minX - 40 + r
            if ball.pos.x < netX { ball.pos.x = netX; ball.vel.dx = abs(ball.vel.dx) * 0.2 }
        } else {
            let netX = pitch.maxX + 40 - r
            if ball.pos.x > netX { ball.pos.x = netX; ball.vel.dx = -abs(ball.vel.dx) * 0.2 }
        }
        ball.pos.y = clampf(ball.pos.y, pitch.midY - goalWidth / 2 + r, pitch.midY + goalWidth / 2 - r)
        for p in players { move(p, desired: .zero, dt: dt) }
    }

    // MARK: - Chọn cầu thủ điều khiển

    private func updateControlled() {
        if let h = holder, h.team == 0, h.role != .keeper {
            controlled = h
            return
        }
        if switchLock > 0 { return }
        var best: Player = controlled
        var bestD = dist(controlled.pos, ball.pos) - 40
        for p in players where p.team == 0 && p.role != .keeper {
            let d = dist(p.pos, ball.pos)
            if d < bestD {
                best = p
                bestD = d
            }
        }
        controlled = best
    }

    private func manualSwitch() {
        var best: Player?
        var bestD: CGFloat = .greatestFiniteMagnitude
        for p in players where p.team == 0 && p.role != .keeper && p !== controlled {
            let d = dist(p.pos, ball.pos)
            if d < bestD {
                best = p
                bestD = d
            }
        }
        if let b = best {
            controlled = b
            switchLock = 1.0
        }
    }

    // MARK: - Chuyển động

    private func userDesired(_ p: Player) -> CGVector {
        if p.tackleTimer > 0 { return p.lungeDir * 400 }
        let l = vlen(joyVec)
        p.sprinting = sprintHeld && l > 0.2
        if l < 0.12 { return .zero }
        var s = userSpeed * (p.sprinting ? 1.32 : 1.0)
        if holder === p { s *= 0.94 }
        return vnorm(joyVec) * (s * min(1, l * 1.15))
    }

    private func move(_ p: Player, desired: CGVector, dt: CGFloat) {
        let k = 1 - exp(-9 * dt)
        p.vel = p.vel + (desired - p.vel) * k
        var np = p.pos + p.vel * dt
        np.x = clampf(np.x, pitch.minX + 20, pitch.maxX - 20)
        np.y = clampf(np.y, pitch.minY + 20, pitch.maxY - 20)
        p.pos = np

        if vlen(p.vel) > 25 {
            let target = atan2(p.vel.dy, p.vel.dx)
            var cur = atan2(p.facing.dy, p.facing.dx)
            var diff = target - cur
            while diff > CGFloat.pi { diff -= 2 * CGFloat.pi }
            while diff < -CGFloat.pi { diff += 2 * CGFloat.pi }
            let maxTurn = 14 * dt
            cur += clampf(diff, -maxTurn, maxTurn)
            p.facing = CGVector(dx: cos(cur), dy: sin(cur))
        }
    }

    private func separate() {
        for i in 0..<players.count {
            for j in (i + 1)..<players.count {
                let a = players[i]
                let b = players[j]
                let d = delta(a.pos, b.pos)
                let l = vlen(d)
                if l < 34 && l > 0.01 {
                    let push = vnorm(d) * ((34 - l) * 0.5)
                    a.pos = a.pos - push
                    b.pos = b.pos + push
                }
            }
        }
    }

    // MARK: - Bóng

    private func updateBall(_ dt: CGFloat) {
        if let h = holder {
            h.holdTime += dt
            ball.pos = h.pos + h.facing * 24
            ball.vel = h.vel
            return
        }
        ball.pos = ball.pos + ball.vel * dt
        ball.vel = ball.vel * exp(-1.1 * dt)
        if vlen(ball.vel) < 6 { ball.vel = .zero }

        let r = ball.radius
        if ball.pos.y < pitch.minY + r {
            ball.pos.y = pitch.minY + r
            ball.vel.dy = abs(ball.vel.dy) * 0.7
        }
        if ball.pos.y > pitch.maxY - r {
            ball.pos.y = pitch.maxY - r
            ball.vel.dy = -abs(ball.vel.dy) * 0.7
        }

        let inGoalMouth = abs(ball.pos.y - pitch.midY) < goalWidth / 2 - 2
        if ball.pos.x < pitch.minX + r {
            if inGoalMouth {
                if ball.pos.x < pitch.minX {
                    goalScored(by: 1)
                    return
                }
            } else {
                ball.pos.x = pitch.minX + r
                ball.vel.dx = abs(ball.vel.dx) * 0.7
            }
        }
        if ball.pos.x > pitch.maxX - r {
            if inGoalMouth {
                if ball.pos.x > pitch.maxX {
                    goalScored(by: 0)
                    return
                }
            } else {
                ball.pos.x = pitch.maxX - r
                ball.vel.dx = -abs(ball.vel.dx) * 0.7
            }
        }
    }

    private func give(_ p: Player) {
        holder = p
        p.holdTime = 0
        ball.vel = .zero
    }

    private func tryGrabs() {
        guard holder == nil else { return }
        var best: Player?
        var bestD: CGFloat = .greatestFiniteMagnitude
        for p in players where p.noGrab <= 0 {
            let reach: CGFloat = p.role == .keeper ? 34 : 27
            let d = dist(p.pos, ball.pos)
            if d < reach && d < bestD {
                best = p
                bestD = d
            }
        }
        guard let p = best else { return }
        let speed = vlen(ball.vel)
        if p.role == .keeper {
            if speed > 650 && CGFloat.random(in: 0...1) < 0.45 {
                ball.vel = rotated(ball.vel * -0.35, by: CGFloat.random(in: -0.8...0.8))
                p.noGrab = 0.4
                return
            }
        } else if speed > 880 {
            ball.vel = ball.vel * 0.55
            p.noGrab = 0.25
            return
        }
        give(p)
    }

    private func tryTackles(_ dt: CGFloat) {
        guard let h = holder, h.protect <= 0, h.role != .keeper else { return }
        for q in players where q.team != h.team && q.role != .keeper {
            let d = dist(q.pos, h.pos)
            var steal = false
            if q.tackleTimer > 0 && d < 42 {
                steal = true
            } else if d < 34 && q.tackleCooldown <= 0 && q.tackleTimer <= 0 {
                var rate: CGFloat = (q === controlled) ? 1.0 : aiTackleRate
                if h.sprinting { rate *= 0.6 }
                if CGFloat.random(in: 0...1) < 1 - exp(-rate * dt) { steal = true }
            }
            if steal {
                h.noGrab = 0.6
                holder = q
                q.holdTime = 0
                q.protect = 0.6
                q.tackleCooldown = 0.5
                q.tackleTimer = 0
                ball.vel = .zero
                break
            }
        }
    }

    private func kick(_ p: Player, dir: CGVector, speed: CGFloat) {
        guard holder === p else { return }
        let d = vnorm(dir)
        if vlen(d) < 0.1 { return }
        holder = nil
        ball.pos = p.pos + d * 28
        ball.vel = d * min(speed, 1150) + p.vel * 0.25
        p.noGrab = 0.35
        p.facing = d
    }

    private func doPass(_ p: Player, to m: Player) {
        let lead = m.pos + m.vel * 0.35
        let d = delta(p.pos, lead)
        let speed = clampf(vlen(d) * 1.45 + 220, 380, 820)
        kick(p, dir: d, speed: speed)
    }

    // MARK: - Hành động của người chơi

    private func press(_ kind: ButtonKind) {
        guard state == .playing, let c = controlled else { return }
        buttons[kind]?.setPressed(true)
        switch kind {
        case .pass:
            if holder === c { userPass(c) } else { manualSwitch() }
        case .shoot:
            if holder === c {
                shootCharging = true
                shootCharge = 0
            } else {
                userTackle(c)
            }
        case .sprint:
            sprintHeld = true
        }
    }

    private func release(_ kind: ButtonKind) {
        buttons[kind]?.setPressed(false)
        switch kind {
        case .shoot:
            if shootCharging {
                shootCharging = false
                if state == .playing, let c = controlled, holder === c {
                    userShoot(c, charge: shootCharge)
                }
                shootCharge = 0
            }
        case .sprint:
            sprintHeld = false
        case .pass:
            break
        }
    }

    private func userPass(_ p: Player) {
        let aim = vlen(joyVec) > 0.25 ? vnorm(joyVec) : p.facing
        if let m = bestPassTarget(from: p, aim: aim) {
            doPass(p, to: m)
        } else {
            kick(p, dir: aim, speed: 520)
        }
    }

    private func userShoot(_ p: Player, charge: CGFloat) {
        let g = goalCenter(attacking: 0)
        let toGoal = vnorm(delta(p.pos, g))
        let stick = vlen(joyVec) > 0.25 ? vnorm(joyVec) : p.facing
        var dir = stick
        if vdot(stick, toGoal) > 0.35 {
            // Tự ngắm vào khung thành, cần gạt lên/xuống để chọn góc
            var yOff: CGFloat
            if abs(joyVec.dy) > 0.2 {
                yOff = (joyVec.dy > 0 ? 1 : -1) * goalWidth * 0.34
            } else {
                yOff = (Bool.random() ? 1 : -1) * goalWidth * 0.32
            }
            yOff += CGFloat.random(in: -8...8)
            dir = vnorm(delta(p.pos, CGPoint(x: g.x, y: g.y + yOff)))
        }
        let err: CGFloat = charge > 0.85 ? CGFloat.random(in: -0.10...0.10)
                                         : CGFloat.random(in: -0.03...0.03)
        dir = rotated(dir, by: err)
        kick(p, dir: dir, speed: 620 + charge * 480)
    }

    private func userTackle(_ p: Player) {
        guard p.tackleCooldown <= 0 else { return }
        p.tackleTimer = 0.28
        p.tackleCooldown = 1.1
        p.lungeDir = vlen(joyVec) > 0.25 ? vnorm(joyVec) : p.facing
    }

    // MARK: - AI

    private func aiDesired(_ p: Player, _ dt: CGFloat) -> CGVector {
        p.sprinting = false
        if p.tackleTimer > 0 { return p.lungeDir * 400 }
        let speed = p.team == 0 ? mateSpeed : aiSpeed
        if p.role == .keeper { return keeperDesired(p, speed: speed) }
        if holder === p { return carryDesired(p, speed: speed, dt: dt) }

        let ballFree = holder == nil
        var oppHasBall = false
        if let h = holder, h.team != p.team { oppHasBall = true }
        if ballFree || oppHasBall {
            let rank = chaseRank(p)
            let d = dist(p.pos, ball.pos)
            if rank == 0 || (rank == 1 && oppHasBall && d < 240) {
                var target = ball.pos
                if ballFree { target = ball.pos + ball.vel * 0.25 }
                return arrive(p, at: target, speed: rank == 0 ? speed : speed * 0.85)
            }
        }
        return arrive(p, at: homePosition(p), speed: speed * 0.92)
    }

    private func arrive(_ p: Player, at target: CGPoint, speed: CGFloat) -> CGVector {
        let d = delta(p.pos, target)
        let l = vlen(d)
        if l < 6 { return .zero }
        return vnorm(d) * min(speed, l * 4)
    }

    private func chaseRank(_ p: Player) -> Int {
        let d = dist(p.pos, ball.pos)
        var rank = 0
        for m in players where m.team == p.team && m !== p && m.role != .keeper {
            if dist(m.pos, ball.pos) < d { rank += 1 }
        }
        return rank
    }

    private func keeperDesired(_ p: Player, speed: CGFloat) -> CGVector {
        let own = ownGoalCenter(p.team)
        let ahead = attackDir(p.team)

        if holder === p {
            if p.holdTime > 0.8 {
                if let m = bestPassTarget(from: p, aim: nil) {
                    doPass(p, to: m)
                } else {
                    kick(p, dir: CGVector(dx: ahead, dy: CGFloat.random(in: -0.5...0.5)), speed: 720)
                }
            }
            return .zero
        }

        let dBall = dist(p.pos, ball.pos)
        let ballInBox = abs(ball.pos.x - own.x) < pitch.width * 0.17
            && abs(ball.pos.y - own.y) < pitch.height * 0.3
        if holder == nil && ballInBox && vlen(ball.vel) < 380 && dBall < 300 {
            return arrive(p, at: ball.pos, speed: speed * 1.05)
        }

        let lineX = own.x + ahead * 42
        var ty = clampf(ball.pos.y, own.y - goalWidth * 0.42, own.y + goalWidth * 0.42)
        let towardGoal = -ahead * ball.vel.dx
        if holder == nil && towardGoal > 120 {
            let t = (lineX - ball.pos.x) / ball.vel.dx
            if t > 0 && t < 1.5 {
                ty = clampf(ball.pos.y + ball.vel.dy * t,
                            own.y - goalWidth * 0.45, own.y + goalWidth * 0.45)
            }
        }
        return arrive(p, at: CGPoint(x: lineX, y: ty), speed: speed * 1.25)
    }

    private func carryDesired(_ p: Player, speed: CGFloat, dt: CGFloat) -> CGVector {
        p.think -= dt
        let goal = goalCenter(attacking: p.team)
        let toGoal = delta(p.pos, goal)
        let dGoal = vlen(toGoal)
        let pressure = nearestOpponentDistance(to: p.pos, team: p.team)

        if p.think <= 0 && p.holdTime > 0.3 {
            p.think = CGFloat.random(in: 0.25...0.5)
            if dGoal < 430 && CGFloat.random(in: 0...1) < 0.65 {
                aiShoot(p)
                return .zero
            }
            if pressure < 80 || CGFloat.random(in: 0...1) < 0.1 {
                if let m = bestPassTarget(from: p, aim: nil) {
                    doPass(p, to: m)
                    return .zero
                }
            }
        }

        var dir = vnorm(toGoal)
        for o in players where o.team != p.team {
            let d = delta(p.pos, o.pos)
            let l = vlen(d)
            if l < 130 && l > 1 && vdot(vnorm(d), dir) > 0.25 {
                let perp = CGVector(dx: -dir.dy, dy: dir.dx)
                let side: CGFloat = vdot(d, perp) > 0 ? -1 : 1
                dir = vnorm(dir + perp * (side * (1 - l / 130) * 1.8))
            }
        }
        if p.pos.y < pitch.minY + 60 { dir.dy = max(dir.dy, 0.3) }
        if p.pos.y > pitch.maxY - 60 { dir.dy = min(dir.dy, -0.3) }
        return vnorm(dir) * (speed * 0.95)
    }

    private func aiShoot(_ p: Player) {
        let g = goalCenter(attacking: p.team)
        let yOff = CGFloat.random(in: -0.36...0.36) * goalWidth
        var d = delta(p.pos, CGPoint(x: g.x, y: g.y + yOff))
        d = rotated(d, by: CGFloat.random(in: -0.07...0.07))
        kick(p, dir: d, speed: CGFloat.random(in: 600...860))
    }

    private func nearestOpponentDistance(to pt: CGPoint, team: Int) -> CGFloat {
        var m: CGFloat = 10000
        for o in players where o.team != team {
            m = min(m, dist(o.pos, pt))
        }
        return m
    }

    private func laneBlocked(from a: CGPoint, to b: CGPoint, team: Int) -> Bool {
        let ab = delta(a, b)
        let l = vlen(ab)
        if l < 1 { return false }
        let n = ab * (1 / l)
        for o in players where o.team != team {
            let ao = delta(a, o.pos)
            let t = vdot(ao, n)
            if t > 20 && t < l - 10 {
                let perp = abs(ao.dx * n.dy - ao.dy * n.dx)
                if perp < 34 { return true }
            }
        }
        return false
    }

    private func bestPassTarget(from p: Player, aim: CGVector?) -> Player? {
        var best: Player?
        var bestScore: CGFloat = -1000
        for m in players where m.team == p.team && m !== p && m.role != .keeper {
            let d = delta(p.pos, m.pos)
            let l = vlen(d)
            if l < 70 || l > 700 { continue }
            let dn = vnorm(d)
            var score: CGFloat
            if let a = aim {
                let c = vdot(a, dn)
                if c < 0.6 { continue }
                score = c * 2 - l / 800
            } else {
                let fwd = (m.pos.x - p.pos.x) * attackDir(p.team) / 450
                score = fwd - l / 1000
            }
            let open = min(nearestOpponentDistance(to: m.pos, team: p.team), 200) / 200
            score += open * 1.2
            if laneBlocked(from: p.pos, to: m.pos, team: p.team) { score -= 1.5 }
            if aim == nil && score < 0.35 { continue }
            if score > bestScore {
                best = m
                bestScore = score
            }
        }
        return best
    }

    // MARK: - Hiển thị

    private func syncVisuals() {
        for p in players { p.updateVisual() }
        ball.node.position = ball.pos

        if let c = controlled {
            indicator.position = CGPoint(x: c.pos.x,
                                         y: c.pos.y + 36 + sin(CGFloat(lastUpdate) * 8) * 3)
        }

        let minute = Int(min(1, matchClock / matchLength) * 90)
        let timeText = "\(minute)'"
        if timeLabel.text != timeText { timeLabel.text = timeText }

        let hasBall = holder != nil && holder === controlled
        let passText = hasBall ? "PASS" : "SWITCH"
        let shootText = hasBall ? "SHOOT" : "TACKLE"
        if let l = buttons[.pass]?.label, l.text != passText { l.text = passText }
        if let l = buttons[.shoot]?.label, l.text != shootText { l.text = shootText }

        shootRing.isHidden = !shootCharging
        shootRing.setScale(1 + shootCharge * 0.35)
    }

    // MARK: - Cảm ứng

    private func buttonKind(at p: CGPoint) -> ButtonKind? {
        for b in buttons.values where dist(p, b.node.position) <= b.radius * 1.25 {
            return b.kind
        }
        return nil
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            let p = t.location(in: self)
            if state == .fullTime {
                if stateTimer > 1.0 { restart() }
                continue
            }
            if let kind = buttonKind(at: p) {
                buttonTouches[t] = kind
                press(kind)
            } else if p.x < size.width * 0.55 && joyTouch == nil {
                joyTouch = t
                joyCenter = p
                joyVec = .zero
                joyBase.position = p
                joyKnob.position = p
                joyBase.isHidden = false
                joyKnob.isHidden = false
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches where t === joyTouch {
            let p = t.location(in: self)
            var d = delta(joyCenter, p)
            let maxR: CGFloat = 70
            let l = vlen(d)
            if l > maxR { d = d * (maxR / l) }
            joyVec = d * (1 / maxR)
            joyKnob.position = joyCenter + d
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        endTouches(touches)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        endTouches(touches)
    }

    private func endTouches(_ touches: Set<UITouch>) {
        for t in touches {
            if t === joyTouch {
                joyTouch = nil
                joyVec = .zero
                joyBase.isHidden = true
                joyKnob.isHidden = true
            }
            if let kind = buttonTouches.removeValue(forKey: t) {
                release(kind)
            }
        }
    }
}
