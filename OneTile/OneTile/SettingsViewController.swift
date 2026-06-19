//
//  SettingsViewController.swift
//  OneTile
//
//  设置页：触感反馈开关、重置进度、内嵌统计入口、玩法入口、版本信息。
//

import UIKit

final class SettingsViewController: UIViewController {

    private let backButton = UIButton(type: .system)
    private let headerLabel = UILabel()
    private let stack = UIStackView()
    private let hapticsSwitch = UISwitch()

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

    // MARK: - UI

    private func buildUI() {
        backButton.translatesAutoresizingMaskIntoConstraints = false
        backButton.setTitle("‹ Back", for: .normal)
        backButton.titleLabel?.font = Theme.mono(14)
        backButton.setTitleColor(Theme.textPrimary, for: .normal)
        backButton.addTarget(self, action: #selector(onBack), for: .touchUpInside)
        view.addSubview(backButton)

        headerLabel.translatesAutoresizingMaskIntoConstraints = false
        headerLabel.text = "Settings / Stats"
        headerLabel.font = Theme.display(22)
        headerLabel.textColor = Theme.textPrimary
        view.addSubview(headerLabel)

        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 14
        stack.alignment = .fill
        view.addSubview(stack)

        // 触感开关行。
        hapticsSwitch.isOn = Settings.shared.hapticsEnabled
        hapticsSwitch.onTintColor = Theme.neon
        hapticsSwitch.addTarget(self, action: #selector(onHapticsChanged), for: .valueChanged)
        let hapticsRow = makeRow(title: "Haptics", accessory: hapticsSwitch)
        stack.addArrangedSubview(hapticsRow)

        // 统计入口。
        let statsRow = makeTappableRow(title: "View Stats", value: "›", action: #selector(onStats))
        stack.addArrangedSubview(statsRow)

        // 玩法入口。
        let howRow = makeTappableRow(title: "How to Play", value: "›", action: #selector(onHowTo))
        stack.addArrangedSubview(howRow)

        // 重置进度。
        let resetButton = UIButton(type: .system)
        resetButton.translatesAutoresizingMaskIntoConstraints = false
        resetButton.setTitle("Reset All Progress", for: .normal)
        resetButton.titleLabel?.font = Theme.mono(16)
        resetButton.setTitleColor(Theme.danger, for: .normal)
        resetButton.backgroundColor = Theme.card
        resetButton.layer.cornerRadius = 14
        resetButton.layer.borderWidth = 1
        resetButton.layer.borderColor = Theme.danger.withAlphaComponent(0.4).cgColor
        resetButton.heightAnchor.constraint(equalToConstant: 56).isActive = true
        resetButton.addTarget(self, action: #selector(onReset), for: .touchUpInside)
        stack.addArrangedSubview(resetButton)

        // 版本。
        let version = UILabel()
        version.translatesAutoresizingMaskIntoConstraints = false
        version.text = "Tenpai Puzzle · The One-Tile Choice  v1.0"
        version.font = Theme.mono(11, weight: .regular)
        version.textColor = Theme.textFaint
        version.textAlignment = .center
        view.addSubview(version)

        NSLayoutConstraint.activate([
            backButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            backButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),

            headerLabel.topAnchor.constraint(equalTo: backButton.bottomAnchor, constant: 8),
            headerLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),

            stack.topAnchor.constraint(equalTo: headerLabel.bottomAnchor, constant: 24),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),

            version.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            version.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -24)
        ])
    }

    private func makeRow(title: String, accessory: UIView) -> UIView {
        let row = UIView()
        row.translatesAutoresizingMaskIntoConstraints = false
        row.backgroundColor = Theme.card
        row.layer.cornerRadius = 14
        row.layer.borderWidth = 1
        row.layer.borderColor = Theme.hairline.cgColor
        row.heightAnchor.constraint(equalToConstant: 56).isActive = true

        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = title
        label.font = Theme.mono(16)
        label.textColor = Theme.textPrimary
        row.addSubview(label)

        accessory.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(accessory)

        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 18),
            label.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            accessory.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -18),
            accessory.centerYAnchor.constraint(equalTo: row.centerYAnchor)
        ])
        return row
    }

    private func makeTappableRow(title: String, value: String, action: Selector) -> UIView {
        let chevron = UILabel()
        chevron.text = value
        chevron.font = Theme.mono(18)
        chevron.textColor = Theme.textSecondary
        let row = makeRow(title: title, accessory: chevron)
        let tap = UITapGestureRecognizer(target: self, action: action)
        row.addGestureRecognizer(tap)
        row.isUserInteractionEnabled = true
        return row
    }

    // MARK: - 事件

    @objc private func onBack() {
        navigationController?.popViewController(animated: true)
    }

    @objc private func onHapticsChanged() {
        Settings.shared.hapticsEnabled = hapticsSwitch.isOn
        if hapticsSwitch.isOn {
            UISelectionFeedbackGenerator().selectionChanged()
        }
    }

    @objc private func onStats() {
        navigationController?.pushViewController(StatsViewController(), animated: true)
    }

    @objc private func onHowTo() {
        navigationController?.pushViewController(HowToPlayViewController(), animated: true)
    }

    @objc private func onReset() {
        let alert = UIAlertController(title: "Reset all progress?",
                                      message: "This clears completion records, streaks, hint credits and best times. This cannot be undone.",
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Reset", style: .destructive, handler: { _ in
            LevelManager.shared.resetAllProgress()
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        }))
        present(alert, animated: true)
    }
}
