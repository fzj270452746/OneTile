//
//  GameViewController.swift
//  OneTile
//
//  承载 SKView + GameScene，并提供 UIKit 外壳：
//    · 顶栏：关卡号 / 连胜 / 提示按钮 / 每日按钮
//    · 底部：出牌按钮、听牌实验室入口、认输按钮（连错 3 次后出现）
//  负责计分、推进关卡、每日模式、听牌分析弹层、Toast 提示。
//
//  关键修复（旧版牌与控件不显示）：
//    · 在 viewDidLoad 里先建 SKView 并加约束；GameScene 在 viewDidLayoutSubviews
//      里用最终 bounds 创建/呈现，避免 0 尺寸。
//    · UIKit 控件 addSubview 在 SKView 之后，确保盖在最上层。
//

import UIKit
import SpriteKit

final class GameViewController: UIViewController {

    // MARK: - 视图

    private var skView: SKView!
    private var scene: GameScene?
    private var scenePresented = false

    // 顶栏
    private let topBar = UIView()
    private let backButton = UIButton(type: .system)
    private let levelLabel = UILabel()
    private let streakLabel = UILabel()
    private let hintButton = UIButton(type: .system)

    // 底部
    private let discardButton = UIButton(type: .system)
    private let analysisButton = UIButton(type: .system)
    private let concedeButton = UIButton(type: .system)

    // Toast
    private let toastLabel = PaddingLabel()

    // MARK: - 状态

    /// 对局模式。
    enum GameMode {
        case progress          // 闯关：从当前进度开始，答对推进并循环
        case single(Int)       // 单关：从选关页进入指定索引，答对后停留并提示返回
        case daily             // 每日挑战
    }

    private var mode: GameMode = .progress
    private var activeLevel: Level?
    private var isDailyMode = false
    private var wrongCountThisLevel = 0
    private var levelStartTime: Date = Date()
    private var levelScored = false
    private var lastWaits: [Int] = []

    private let mono = "Menlo-Bold"

    /// 由上层（首页 / 选关）在 push 前调用，决定本页对局模式。
    func configure(mode: GameMode) {
        self.mode = mode
    }

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.05, green: 0.06, blue: 0.09, alpha: 1.0)

        // 预生成牌面纹理，避免运行时卡顿。
        TileImageFactory.shared.preloadAll()

        setupSKView()
        setupTopBar()
        setupBottomControls()
        setupToast()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        presentSceneIfNeeded()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: false)
    }

    override var preferredStatusBarStyle: UIStatusBarStyle {
        return .lightContent
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        return .portrait
    }

    // MARK: - 搭建 SKView

    private func setupSKView() {
        skView = SKView(frame: view.bounds)
        skView.translatesAutoresizingMaskIntoConstraints = false
        skView.ignoresSiblingOrder = true
        skView.backgroundColor = .clear
        view.addSubview(skView)

        NSLayoutConstraint.activate([
            skView.topAnchor.constraint(equalTo: view.topAnchor),
            skView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            skView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            skView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }

    /// 在拿到最终 bounds 后才创建并呈现场景，避免 0 尺寸导致空白。
    private func presentSceneIfNeeded() {
        guard !scenePresented, skView.bounds.width > 0, skView.bounds.height > 0 else {
            return
        }
        scenePresented = true

        let newScene = GameScene(size: skView.bounds.size)
        newScene.scaleMode = .resizeFill
        newScene.gameDelegate = self
        skView.presentScene(newScene)
        self.scene = newScene

        loadCurrentLevel()
    }

    // MARK: - 顶栏

    private func setupTopBar() {
        topBar.translatesAutoresizingMaskIntoConstraints = false
        topBar.backgroundColor = .clear
        view.addSubview(topBar)

        // 返回首页。
        backButton.translatesAutoresizingMaskIntoConstraints = false
        backButton.setTitle("‹ Back", for: .normal)
        backButton.titleLabel?.font = UIFont(name: mono, size: 14) ?? UIFont.monospacedSystemFont(ofSize: 14, weight: .semibold)
        backButton.setTitleColor(UIColor(white: 0.92, alpha: 1.0), for: .normal)
        backButton.addTarget(self, action: #selector(onBackTapped), for: .touchUpInside)
        topBar.addSubview(backButton)

        levelLabel.translatesAutoresizingMaskIntoConstraints = false
        levelLabel.font = UIFont(name: mono, size: 15) ?? UIFont.monospacedSystemFont(ofSize: 15, weight: .bold)
        levelLabel.textColor = UIColor(white: 0.92, alpha: 1.0)
        levelLabel.textAlignment = .center
        levelLabel.text = "LV —"
        topBar.addSubview(levelLabel)

        streakLabel.translatesAutoresizingMaskIntoConstraints = false
        streakLabel.font = UIFont(name: mono, size: 13) ?? UIFont.monospacedSystemFont(ofSize: 13, weight: .semibold)
        streakLabel.textColor = UIColor(red: 1.0, green: 0.82, blue: 0.3, alpha: 1.0)
        streakLabel.textAlignment = .center
        streakLabel.text = "🔥 0"
        topBar.addSubview(streakLabel)

        styleChipButton(hintButton, title: "🔍 Hint")
        hintButton.addTarget(self, action: #selector(onHintTapped), for: .touchUpInside)
        topBar.addSubview(hintButton)

        NSLayoutConstraint.activate([
            topBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            topBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            topBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            topBar.heightAnchor.constraint(equalToConstant: 40),

            backButton.leadingAnchor.constraint(equalTo: topBar.leadingAnchor),
            backButton.centerYAnchor.constraint(equalTo: topBar.centerYAnchor),

            levelLabel.centerXAnchor.constraint(equalTo: topBar.centerXAnchor),
            levelLabel.centerYAnchor.constraint(equalTo: topBar.centerYAnchor),

            streakLabel.centerXAnchor.constraint(equalTo: topBar.centerXAnchor),
            streakLabel.topAnchor.constraint(equalTo: levelLabel.bottomAnchor, constant: -2),

            hintButton.trailingAnchor.constraint(equalTo: topBar.trailingAnchor),
            hintButton.centerYAnchor.constraint(equalTo: topBar.centerYAnchor)
        ])
    }

    private func styleChipButton(_ button: UIButton, title: String) {
        button.translatesAutoresizingMaskIntoConstraints = false
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = UIFont(name: mono, size: 12) ?? UIFont.monospacedSystemFont(ofSize: 12, weight: .semibold)
        button.setTitleColor(UIColor(white: 0.95, alpha: 1.0), for: .normal)
        button.backgroundColor = UIColor(red: 0.14, green: 0.16, blue: 0.22, alpha: 1.0)
        button.layer.cornerRadius = 10
        button.contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
        button.layer.borderWidth = 1
        button.layer.borderColor = UIColor(white: 1.0, alpha: 0.12).cgColor
    }

    // MARK: - 底部控件

    private func setupBottomControls() {
        // 出牌按钮（霓虹蓝大按钮）。
        discardButton.translatesAutoresizingMaskIntoConstraints = false
        discardButton.setTitle("DISCARD & CHECK", for: .normal)
        discardButton.titleLabel?.font = UIFont(name: mono, size: 17) ?? UIFont.monospacedSystemFont(ofSize: 17, weight: .bold)
        discardButton.setTitleColor(.white, for: .normal)
        discardButton.backgroundColor = UIColor(red: 0.12, green: 0.45, blue: 0.95, alpha: 1.0)
        discardButton.layer.cornerRadius = 14
        discardButton.layer.shadowColor = UIColor(red: 0.12, green: 0.45, blue: 0.95, alpha: 1.0).cgColor
        discardButton.layer.shadowOpacity = 0.6
        discardButton.layer.shadowRadius = 12
        discardButton.layer.shadowOffset = .zero
        discardButton.addTarget(self, action: #selector(onDiscardTapped), for: .touchUpInside)
        view.addSubview(discardButton)

        // 听牌实验室。
        analysisButton.translatesAutoresizingMaskIntoConstraints = false
        analysisButton.setTitle("🀄 Tenpai Lab", for: .normal)
        analysisButton.titleLabel?.font = UIFont(name: mono, size: 13) ?? UIFont.monospacedSystemFont(ofSize: 13, weight: .semibold)
        analysisButton.setTitleColor(UIColor(white: 0.85, alpha: 1.0), for: .normal)
        analysisButton.addTarget(self, action: #selector(onAnalysisTapped), for: .touchUpInside)
        view.addSubview(analysisButton)

        // 认输按钮（默认隐藏）。
        concedeButton.translatesAutoresizingMaskIntoConstraints = false
        concedeButton.setTitle("Reveal answer (concede)", for: .normal)
        concedeButton.titleLabel?.font = UIFont(name: mono, size: 13) ?? UIFont.monospacedSystemFont(ofSize: 13, weight: .semibold)
        concedeButton.setTitleColor(UIColor(red: 1.0, green: 0.5, blue: 0.4, alpha: 1.0), for: .normal)
        concedeButton.addTarget(self, action: #selector(onConcedeTapped), for: .touchUpInside)
        concedeButton.isHidden = true
        view.addSubview(concedeButton)

        NSLayoutConstraint.activate([
            discardButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 28),
            discardButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -28),
            discardButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -64),
            discardButton.heightAnchor.constraint(equalToConstant: 56),

            analysisButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            analysisButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -20),

            concedeButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            concedeButton.bottomAnchor.constraint(equalTo: discardButton.topAnchor, constant: -14)
        ])
    }

    private func setupToast() {
        toastLabel.translatesAutoresizingMaskIntoConstraints = false
        toastLabel.font = UIFont(name: mono, size: 14) ?? UIFont.monospacedSystemFont(ofSize: 14, weight: .semibold)
        toastLabel.textColor = .white
        toastLabel.backgroundColor = UIColor(white: 0.0, alpha: 0.82)
        toastLabel.textAlignment = .center
        toastLabel.numberOfLines = 0
        toastLabel.layer.cornerRadius = 12
        toastLabel.layer.masksToBounds = true
        toastLabel.alpha = 0.0
        view.addSubview(toastLabel)

        NSLayoutConstraint.activate([
            toastLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            toastLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: 120),
            toastLabel.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 40),
            toastLabel.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -40)
        ])
    }

    // MARK: - 关卡装载

    /// 在场景呈现后，根据模式装载第一关。
    private func loadCurrentLevel() {
        switch mode {
        case .progress:
            isDailyMode = false
            guard let level = LevelManager.shared.currentLevel() else {
                showToast("No levels loaded.\nCheck levels.json in bundle.")
                return
            }
            startLevel(level)

        case .single(let index):
            isDailyMode = false
            LevelManager.shared.setCurrentIndex(index)
            guard let level = LevelManager.shared.level(at: index) else {
                showToast("Level not found.")
                return
            }
            startLevel(level)

        case .daily:
            startDaily()
        }
    }

    private func startLevel(_ level: Level) {
        activeLevel = level
        wrongCountThisLevel = 0
        levelScored = false
        levelStartTime = Date()
        concedeButton.isHidden = true

        lastWaits = level.waitTiles

        scene?.loadHand(level.hand14, correctDiscard: level.correctDiscard)
        updateTopBar()
    }

    private func startDaily() {
        let mgr = LevelManager.shared
        guard let daily = mgr.dailyLevel(for: Date()) else {
            showToast("Daily puzzle unavailable.")
            return
        }
        isDailyMode = true
        activeLevel = daily
        wrongCountThisLevel = 0
        levelScored = false
        levelStartTime = Date()
        concedeButton.isHidden = true
        lastWaits = daily.waitTiles
        scene?.loadHand(daily.hand14, correctDiscard: daily.correctDiscard)
        updateTopBar()

        let done = mgr.dailyCompletedToday ? " (already solved today)" : ""
        showToast("Daily Challenge\(done)")
    }

    private func updateTopBar() {
        let mgr = LevelManager.shared
        if isDailyMode {
            levelLabel.text = "DAILY  ★\(mgr.dailyStreak)"
        } else if let lv = activeLevel {
            let stars = String(repeating: "★", count: lv.difficulty)
            levelLabel.text = "LV \(lv.id)  \(stars)"
        }
        streakLabel.text = "🔥 \(mgr.streak)"
        hintButton.setTitle("🔍 Hint(\(mgr.hintCreditsRemaining))", for: .normal)
    }

    // MARK: - 按钮事件

    @objc private func onBackTapped() {
        navigationController?.popViewController(animated: true)
    }

    @objc private func onDiscardTapped() {
        guard let scene = scene else { return }
        if !scene.hasSelection {
            showToast("Tap a tile first, then discard.")
            return
        }
        scene.discardSelected()
    }

    @objc private func onHintTapped() {
        let mgr = LevelManager.shared
        if mgr.consumeHint() {
            scene?.revealCorrectDiscard()
            haptic(selection: true)
            updateTopBar()
        } else {
            showToast("No hint credits.\nSolve 3 puzzles to earn one.")
        }
    }

    @objc private func onAnalysisTapped() {
        presentAnalysis()
    }

    @objc private func onConcedeTapped() {
        scene?.revealCorrectDiscard()
        LevelManager.shared.registerWrong()
        updateTopBar()
        showToast("The glowing tile is the answer.")
    }

    // MARK: - 听牌分析弹层

    private func presentAnalysis() {
        guard let level = activeLevel else { return }

        var lines: [String] = []
        lines.append("Hand (14):")
        lines.append(formatTiles(level.hand14))
        lines.append("")

        if LevelManager.shared.hintCreditsRemaining > 0 || wrongCountThisLevel >= 1 {
            lines.append("Discard: \(Tile(level.correctDiscard).longName)")
            lines.append("Waits: \(level.waitTiles.map { Tile($0).longName }.joined(separator: ", "))")
        } else {
            lines.append("Discard one tile to reach tenpai.")
            lines.append("(Use a hint or make an attempt to see the full waits.)")
        }

        let alert = UIAlertController(title: "Tenpai Lab",
                                      message: lines.joined(separator: "\n"),
                                      preferredStyle: .actionSheet)
        alert.addAction(UIAlertAction(title: "Close", style: .cancel))

        if let pop = alert.popoverPresentationController {
            pop.sourceView = analysisButton
            pop.sourceRect = analysisButton.bounds
        }
        present(alert, animated: true)
    }

    // MARK: - 触感

    private func haptic(selection: Bool) {
        guard Settings.shared.hapticsEnabled else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    private func haptic(notification type: UINotificationFeedbackGenerator.FeedbackType) {
        guard Settings.shared.hapticsEnabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(type)
    }

    // MARK: - Toast

    private func showToast(_ text: String) {
        toastLabel.text = text
        toastLabel.layoutIfNeeded()

        toastLabel.layer.removeAllAnimations()
        UIView.animate(withDuration: 0.2, animations: {
            self.toastLabel.alpha = 1.0
        }, completion: { _ in
            UIView.animate(withDuration: 0.3, delay: 1.6, options: [], animations: {
                self.toastLabel.alpha = 0.0
            }, completion: nil)
        })
    }
}

// MARK: - GameSceneDelegate

extension GameViewController: GameSceneDelegate {

    func gameScene(_ scene: GameScene, didSelectTileValue value: Int, index: Int) {
        haptic(selection: true)
    }

    func gameSceneDidDiscardCorrectly(_ scene: GameScene, discardedValue: Int) {
        guard !levelScored else { return }
        levelScored = true

        let mgr = LevelManager.shared
        mgr.registerCorrect()
        if let lv = activeLevel {
            mgr.markCompleted(levelId: lv.id)
        }

        // 用时统计。
        let ms = Int(Date().timeIntervalSince(levelStartTime) * 1000)
        if let lv = activeLevel {
            mgr.recordTime(levelId: lv.id, ms: ms)
        }

        if isDailyMode {
            mgr.markDailyCompleted()
        }

        haptic(notification: .success)
        updateTopBar()

        let waitsText = lastWaits.map { Tile($0).shortLabel }.joined(separator: " ")
        showToast("✓ Tenpai!  Waits: \(waitsText)")

        // 2 秒后按模式推进。
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            guard let self = self else { return }
            switch self.mode {
            case .daily:
                self.navigationController?.popViewController(animated: true)
            case .single:
                // 单关：答对后回选关页（已刷新完成态）。
                self.navigationController?.popViewController(animated: true)
            case .progress:
                LevelManager.shared.advance()
                self.loadCurrentLevel()
            }
        }
    }

    func gameSceneDidDiscardWrong(_ scene: GameScene, discardedValue: Int) {
        wrongCountThisLevel += 1
        LevelManager.shared.registerWrong()
        haptic(notification: .error)
        updateTopBar()

        if wrongCountThisLevel >= 3 {
            concedeButton.isHidden = false
            showToast("Not tenpai. Try another tile,\nor concede to see the answer.")
        } else {
            showToast("Not tenpai. \(3 - wrongCountThisLevel) tries left before concede.")
        }
    }

    func gameScene(_ scene: GameScene, didLongPressTileValue value: Int) {
        // 长按某张牌：展示“弃这张会怎样”。
        guard let level = activeLevel else { return }
        var remaining = level.hand14
        if let idx = remaining.firstIndex(of: value) {
            remaining.remove(at: idx)
        }
        let result = MahjongAnalyzer.tenpai(hand13: remaining)
        if result.isTenpai {
            let waits = result.waits.sorted().map { Tile($0).shortLabel }.joined(separator: " ")
            showToast("Discard \(Tile(value).longName) → Tenpai\nWaits: \(waits)")
        } else {
            showToast("Discard \(Tile(value).longName) → NOT tenpai")
        }
    }

    func gameSceneDidRequestReset(_ scene: GameScene) {
        // 预留：双击空白复位选中等。
    }
}

// MARK: - 带内边距的 Label（给 Toast 用）

final class PaddingLabel: UILabel {
    private let inset = UIEdgeInsets(top: 12, left: 18, bottom: 12, right: 18)

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: inset))
    }

    override var intrinsicContentSize: CGSize {
        let base = super.intrinsicContentSize
        return CGSize(width: base.width + inset.left + inset.right,
                      height: base.height + inset.top + inset.bottom)
    }
}
