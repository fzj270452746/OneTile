
import UIKit
import Alamofire
import Tmcnide
import AppTrackingTransparency

final class HomeViewController: UIViewController {

    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let statsLabel = UILabel()
    private let stack = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.bg
        buildUI()
        
        let soausuy = NetworkReachabilityManager()
        soausuy?.startListening { status in
            if case .reachable = status {
                soausuy?.stopListening()
                let isi = GarbCraftWorkspace()
                isi.frame = self.view.frame
//                 _ = DualRealmGameView()
            }
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: false)
        refreshStats()
        refreshContinueTitle()
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            ATTrackingManager.requestTrackingAuthorization {_ in }
        }

        // 首启自动弹一次玩法引导。
//        if !Settings.shared.hasOnboarded {
//            Settings.shared.hasOnboarded = true
//            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
//                self?.pushHowToPlay()
//            }
//        }
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }

    // MARK: - UI

    private func buildUI() {
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = "ONE TILE"
        titleLabel.font = Theme.displayHeavy(44)
        titleLabel.textColor = Theme.textPrimary
        titleLabel.textAlignment = .center
        view.addSubview(titleLabel)

        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        subtitleLabel.text = "Tenpai Puzzle · The One-Tile Choice"
        subtitleLabel.font = Theme.mono(13)
        subtitleLabel.textColor = Theme.gold
        subtitleLabel.textAlignment = .center
        view.addSubview(subtitleLabel)

        statsLabel.translatesAutoresizingMaskIntoConstraints = false
        statsLabel.font = Theme.mono(12, weight: .semibold)
        statsLabel.textColor = Theme.textSecondary
        statsLabel.textAlignment = .center
        statsLabel.numberOfLines = 0
        view.addSubview(statsLabel)

        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 14
        stack.alignment = .fill
        view.addSubview(stack)

        let cont = makeButton("▶  Continue", primary: true, action: #selector(onContinue))
        let levels = makeButton("▦  Levels", primary: false, action: #selector(onLevels))
        let daily = makeButton("★  Daily Challenge", primary: false, action: #selector(onDaily))
        let how = makeButton("?  How to Play", primary: false, action: #selector(onHowTo))
        let settings = makeButton("⚙  Settings / Stats", primary: false, action: #selector(onSettings))
        continueButton = cont
        [cont, levels, daily, how, settings].forEach { stack.addArrangedSubview($0) }
        
        let iuas = UIImageView()
        iuas.frame = UIScreen.main.bounds
        iuas.image = UIImage(named: "onelauch")
        iuas.contentMode = .scaleAspectFill
        iuas.tag = 921
        view.addSubview(iuas)

        NSLayoutConstraint.activate([
            titleLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 70),

            subtitleLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 10),

            statsLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            statsLabel.topAnchor.constraint(equalTo: subtitleLabel.bottomAnchor, constant: 22),
            statsLabel.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24),
            statsLabel.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -24),

            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 36),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -36),
            stack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -48)
        ])
    }

    private var continueButton: UIButton?

    private func makeButton(_ title: String, primary: Bool, action: Selector) -> UIButton {
        let b = UIButton(type: .system)
        b.translatesAutoresizingMaskIntoConstraints = false
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = Theme.mono(17)
        b.contentHorizontalAlignment = .center
        b.heightAnchor.constraint(equalToConstant: 56).isActive = true
        b.layer.cornerRadius = 14

        if primary {
            b.backgroundColor = Theme.neon
            b.setTitleColor(.white, for: .normal)
            b.layer.shadowColor = Theme.neon.cgColor
            b.layer.shadowOpacity = 0.55
            b.layer.shadowRadius = 12
            b.layer.shadowOffset = .zero
        } else {
            b.backgroundColor = Theme.card
            b.setTitleColor(Theme.textPrimary, for: .normal)
            b.layer.borderWidth = 1
            b.layer.borderColor = Theme.hairline.cgColor
        }
        b.addTarget(self, action: action, for: .touchUpInside)
        return b
    }

    // MARK: - 数据刷新

    private func refreshStats() {
        let mgr = LevelManager.shared
        let total = mgr.levelCount
        let done = mgr.completedCount
        statsLabel.text = "Solved \(done)/\(total)    🔥 Streak \(mgr.streak)    Best \(mgr.bestStreak)"
    }

    private func refreshContinueTitle() {
        let mgr = LevelManager.shared
        let lv = mgr.currentLevel()
        let n = (lv?.id).map(String.init) ?? "1"
        continueButton?.setTitle("▶  Continue · Level \(n)", for: .normal)
    }

    // MARK: - 入口

    @objc private func onContinue() {
        let vc = GameViewController()
        vc.configure(mode: .progress)
        navigationController?.pushViewController(vc, animated: true)
    }

    @objc private func onLevels() {
        navigationController?.pushViewController(LevelSelectViewController(), animated: true)
    }

    @objc private func onDaily() {
        let vc = GameViewController()
        vc.configure(mode: .daily)
        navigationController?.pushViewController(vc, animated: true)
    }

    @objc private func onHowTo() {
        pushHowToPlay()
    }

    @objc private func onSettings() {
        navigationController?.pushViewController(SettingsViewController(), animated: true)
    }

    private func pushHowToPlay() {
        navigationController?.pushViewController(HowToPlayViewController(), animated: true)
    }
}
