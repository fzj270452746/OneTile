//
//  StatsViewController.swift
//  OneTile
//
//  统计页：通关进度、当前/最佳连胜、答对总数、提示余量、最快三次用时、近期平均。
//

import UIKit

final class StatsViewController: UIViewController {

    private let backButton = UIButton(type: .system)
    private let headerLabel = UILabel()
    private let stack = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.bg
        buildUI()
        populate()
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
        headerLabel.text = "Stats"
        headerLabel.font = Theme.display(22)
        headerLabel.textColor = Theme.textPrimary
        view.addSubview(headerLabel)

        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 12
        stack.alignment = .fill
        view.addSubview(stack)

        NSLayoutConstraint.activate([
            backButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            backButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),

            headerLabel.topAnchor.constraint(equalTo: backButton.bottomAnchor, constant: 8),
            headerLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),

            stack.topAnchor.constraint(equalTo: headerLabel.bottomAnchor, constant: 24),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24)
        ])
    }

    private func populate() {
        let mgr = LevelManager.shared

        stack.addArrangedSubview(statRow("Progress", "\(mgr.completedCount) / \(mgr.levelCount)"))
        stack.addArrangedSubview(statRow("Current streak", "🔥 \(mgr.streak)"))
        stack.addArrangedSubview(statRow("Best streak", "\(mgr.bestStreak)"))
        stack.addArrangedSubview(statRow("Total solved", "\(mgr.totalCorrect)"))
        stack.addArrangedSubview(statRow("Hint credits", "\(mgr.hintCreditsRemaining)"))

        if let avg = mgr.recentAverageMs() {
            stack.addArrangedSubview(statRow("Recent avg time", fmt(avg)))
        }

        let fastest = mgr.fastestThree()
        if !fastest.isEmpty {
            let text = fastest.map { fmt($0) }.joined(separator: "  ·  ")
            stack.addArrangedSubview(statRow("Fastest", text))
        }
    }

    /// 毫秒格式化为 “12.3s”。
    private func fmt(_ ms: Int) -> String {
        let s = Double(ms) / 1000.0
        return String(format: "%.1fs", s)
    }

    private func statRow(_ title: String, _ value: String) -> UIView {
        let row = UIView()
        row.translatesAutoresizingMaskIntoConstraints = false
        row.backgroundColor = Theme.card
        row.layer.cornerRadius = 14
        row.layer.borderWidth = 1
        row.layer.borderColor = Theme.hairline.cgColor
        row.heightAnchor.constraint(equalToConstant: 52).isActive = true

        let t = UILabel()
        t.translatesAutoresizingMaskIntoConstraints = false
        t.text = title
        t.font = Theme.mono(15, weight: .semibold)
        t.textColor = Theme.textSecondary
        row.addSubview(t)

        let v = UILabel()
        v.translatesAutoresizingMaskIntoConstraints = false
        v.text = value
        v.font = Theme.mono(16)
        v.textColor = Theme.textPrimary
        v.textAlignment = .right
        row.addSubview(v)

        NSLayoutConstraint.activate([
            t.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 18),
            t.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            v.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -18),
            v.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            v.leadingAnchor.constraint(greaterThanOrEqualTo: t.trailingAnchor, constant: 8)
        ])
        return row
    }

    @objc private func onBack() {
        navigationController?.popViewController(animated: true)
    }
}
