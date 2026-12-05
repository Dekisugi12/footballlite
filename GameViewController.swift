import UIKit
import SpriteKit

final class GameViewController: UIViewController {
    private var presented = false

    override func loadView() {
        view = SKView(frame: UIScreen.main.bounds)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard !presented, let skView = view as? SKView else { return }
        let bw = max(view.bounds.width, view.bounds.height)
        let bh = min(view.bounds.width, view.bounds.height)
        guard bh > 0 else { return }
        presented = true

        // Chiều cao scene cố định 750, chiều rộng theo tỉ lệ màn hình
        let h: CGFloat = 750
        let w = h * bw / bh
        skView.ignoresSiblingOrder = true
        skView.isMultipleTouchEnabled = true
        let scene = MatchScene(size: CGSize(width: w, height: h))
        scene.scaleMode = .aspectFill
        skView.presentScene(scene)
    }

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }
}
