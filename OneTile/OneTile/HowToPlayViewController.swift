//
//  HowToPlayViewController.swift
//  OneTile
//
//  玩法说明：用滚动文本讲清规则、操作、提示与每日挑战。中文。
//

import UIKit

final class HowToPlayViewController: UIViewController {

    private let backButton = UIButton(type: .system)
    private let headerLabel = UILabel()
    private let scrollView = UIScrollView()
    private let bodyLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.bg
        buildUI()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: false)
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }

    private func buildUI() {
        backButton.translatesAutoresizingMaskIntoConstraints = false
        backButton.setTitle("‹ Back", for: .normal)
        backButton.titleLabel?.font = Theme.mono(14)
        backButton.setTitleColor(Theme.textPrimary, for: .normal)
        backButton.addTarget(self, action: #selector(onBack), for: .touchUpInside)
        view.addSubview(backButton)

        headerLabel.translatesAutoresizingMaskIntoConstraints = false
        headerLabel.text = "How to Play"
        headerLabel.font = Theme.display(22)
        headerLabel.textColor = Theme.textPrimary
        view.addSubview(headerLabel)

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        bodyLabel.translatesAutoresizingMaskIntoConstraints = false
        bodyLabel.numberOfLines = 0
        bodyLabel.attributedText = makeBody()
        scrollView.addSubview(bodyLabel)

        NSLayoutConstraint.activate([
            backButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            backButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),

            headerLabel.topAnchor.constraint(equalTo: backButton.bottomAnchor, constant: 8),
            headerLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),

            scrollView.topAnchor.constraint(equalTo: headerLabel.bottomAnchor, constant: 16),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            bodyLabel.topAnchor.constraint(equalTo: scrollView.topAnchor),
            bodyLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            bodyLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            bodyLabel.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -40),
            bodyLabel.widthAnchor.constraint(equalTo: view.widthAnchor, constant: -48)
        ])
    }

    private func makeBody() -> NSAttributedString {
        let sections: [(String, String)] = [
            ("Goal",
             "You hold 14 tiles. Exactly one of them, when discarded, leaves the remaining 13 in tenpai — one tile away from a winning hand. Find and discard that tile."),
            ("What is tenpai",
             "A winning hand is 4 melds (runs or triplets) + 1 pair (or seven pairs). When 13 tiles need just one more tile to complete a winning hand, you are in tenpai, and the tiles you wait on are your \"waits\"."),
            ("Controls",
             "· Tap a tile: select it (gold frame, lifted). Tap again to deselect.\n· \"DISCARD & CHECK\": discard the selected tile and check whether you reached tenpai.\n· Long-press a tile: preview whether discarding it gives tenpai, and on what waits."),
            ("Hints & concede",
             "· 🔍 Hint: highlights the correct tile. Earn 1 for every 3 puzzles solved; you start with 1.\n· After 3 wrong tries on a level, a \"Reveal answer (concede)\" option appears."),
            ("Difficulty & streak",
             "Levels are marked ★ 1–3 for difficulty. Consecutive correct answers build your streak (🔥); a wrong answer resets it. Your best streak is recorded in Stats."),
            ("Daily Challenge",
             "Each day has one fixed hard puzzle (determined by the date). Completing it builds your daily streak."),
            ("Tenpai Lab",
             "During a game, tap \"🀄 Tenpai Lab\" to analyze the current hand. After using a hint or making an attempt, it reveals the full set of waits.")
        ]

        let result = NSMutableAttributedString()
        let titleAttr: [NSAttributedString.Key: Any] = [
            .font: Theme.mono(16),
            .foregroundColor: Theme.gold
        ]
        let bodyAttr: [NSAttributedString.Key: Any] = [
            .font: UIFont(name: "AvenirNext-Regular", size: 15) ?? .systemFont(ofSize: 15),
            .foregroundColor: Theme.textSecondary
        ]

        for (i, sec) in sections.enumerated() {
            if i > 0 { result.append(NSAttributedString(string: "\n\n")) }
            result.append(NSAttributedString(string: sec.0 + "\n", attributes: titleAttr))

            let para = NSMutableParagraphStyle()
            para.lineSpacing = 5
            para.paragraphSpacingBefore = 4
            var ba = bodyAttr
            ba[.paragraphStyle] = para
            result.append(NSAttributedString(string: sec.1, attributes: ba))
        }
        return result
    }

    @objc private func onBack() {
        navigationController?.popViewController(animated: true)
    }
}
