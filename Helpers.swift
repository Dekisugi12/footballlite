import SpriteKit

// MARK: - Vector helpers

func vlen(_ v: CGVector) -> CGFloat { hypot(v.dx, v.dy) }

func vnorm(_ v: CGVector) -> CGVector {
    let l = vlen(v)
    return l > 0.0001 ? CGVector(dx: v.dx / l, dy: v.dy / l) : .zero
}

func vdot(_ a: CGVector, _ b: CGVector) -> CGFloat { a.dx * b.dx + a.dy * b.dy }

func delta(_ a: CGPoint, _ b: CGPoint) -> CGVector { CGVector(dx: b.x - a.x, dy: b.y - a.y) }

func dist(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(b.x - a.x, b.y - a.y) }

func rotated(_ v: CGVector, by a: CGFloat) -> CGVector {
    CGVector(dx: v.dx * cos(a) - v.dy * sin(a),
             dy: v.dx * sin(a) + v.dy * cos(a))
}

func clampf(_ x: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat { min(max(x, lo), hi) }

func + (a: CGVector, b: CGVector) -> CGVector { CGVector(dx: a.dx + b.dx, dy: a.dy + b.dy) }
func - (a: CGVector, b: CGVector) -> CGVector { CGVector(dx: a.dx - b.dx, dy: a.dy - b.dy) }
func * (v: CGVector, s: CGFloat) -> CGVector { CGVector(dx: v.dx * s, dy: v.dy * s) }
func + (p: CGPoint, v: CGVector) -> CGPoint { CGPoint(x: p.x + v.dx, y: p.y + v.dy) }
func - (p: CGPoint, v: CGVector) -> CGPoint { CGPoint(x: p.x - v.dx, y: p.y - v.dy) }

// MARK: - Model

enum Role { case keeper, defender, midfielder, forward }

enum ButtonKind { case pass, shoot, sprint }

final class Player {
    let team: Int            // 0 = người chơi (tấn công sang phải), 1 = máy (tấn công sang trái)
    let role: Role
    let formation: CGPoint   // (0...1): từ khung thành nhà -> khung thành đối thủ, trên -> dưới
    let node = SKNode()
    private let dirDot: SKShapeNode

    var vel = CGVector.zero
    var facing = CGVector(dx: 1, dy: 0)
    var noGrab: CGFloat = 0
    var protect: CGFloat = 0
    var tackleTimer: CGFloat = 0
    var tackleCooldown: CGFloat = 0
    var lungeDir = CGVector.zero
    var think: CGFloat = 0
    var holdTime: CGFloat = 0
    var sprinting = false

    var pos: CGPoint {
        get { node.position }
        set { node.position = newValue }
    }

    init(team: Int, role: Role, formation: CGPoint, color: SKColor) {
        self.team = team
        self.role = role
        self.formation = formation
        self.dirDot = SKShapeNode(circleOfRadius: 5)

        let body = SKShapeNode(circleOfRadius: 18)
        body.fillColor = color
        body.strokeColor = .white
        body.lineWidth = 2.5
        dirDot.fillColor = .white
        dirDot.strokeColor = .clear
        node.addChild(body)
        node.addChild(dirDot)
        node.zPosition = 5
    }

    func updateVisual() {
        dirDot.position = CGPoint(x: facing.dx * 10, y: facing.dy * 10)
    }
}

final class Ball {
    let node = SKNode()
    var vel = CGVector.zero
    let radius: CGFloat = 10

    var pos: CGPoint {
        get { node.position }
        set { node.position = newValue }
    }

    init() {
        let shadow = SKShapeNode(circleOfRadius: 10)
        shadow.fillColor = .black
        shadow.strokeColor = .clear
        shadow.alpha = 0.25
        shadow.position = CGPoint(x: 3, y: -4)
        let b = SKShapeNode(circleOfRadius: 10)
        b.fillColor = .white
        b.strokeColor = .black
        b.lineWidth = 1.5
        node.addChild(shadow)
        node.addChild(b)
        node.zPosition = 6
    }
}

final class ControlButton {
    let kind: ButtonKind
    let node: SKShapeNode
    let label: SKLabelNode
    let radius: CGFloat

    init(kind: ButtonKind, center: CGPoint, radius: CGFloat, text: String) {
        self.kind = kind
        self.radius = radius
        node = SKShapeNode(circleOfRadius: radius)
        node.position = center
        node.fillColor = SKColor(white: 1, alpha: 0.16)
        node.strokeColor = SKColor(white: 1, alpha: 0.65)
        node.lineWidth = 3
        node.zPosition = 30
        label = SKLabelNode(fontNamed: "Helvetica-Bold")
        label.text = text
        label.fontSize = radius * 0.34
        label.fontColor = .white
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .center
        node.addChild(label)
    }

    func setPressed(_ pressed: Bool) {
        node.fillColor = SKColor(white: 1, alpha: pressed ? 0.40 : 0.16)
    }
}
