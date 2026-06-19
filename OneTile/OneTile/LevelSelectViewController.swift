//
//  LevelSelectViewController.swift
//  OneTile
//
//  选关页：网格列出全部关卡。每格显示关号、难度色描边、已通关勾。
//  点击进入该关（single 模式）。
//

import UIKit

final class LevelSelectViewController: UIViewController {

    private var collectionView: UICollectionView!
    private let headerLabel = UILabel()
    private let backButton = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.bg
        buildUI()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: false)
        collectionView.reloadData()      // 回来时刷新完成态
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
        headerLabel.text = "Select Level"
        headerLabel.font = Theme.display(22)
        headerLabel.textColor = Theme.textPrimary
        view.addSubview(headerLabel)

        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = 12
        layout.minimumLineSpacing = 12
        layout.sectionInset = UIEdgeInsets(top: 8, left: 20, bottom: 24, right: 20)

        collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.backgroundColor = .clear
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(LevelCell.self, forCellWithReuseIdentifier: LevelCell.reuseId)
        collectionView.alwaysBounceVertical = true
        view.addSubview(collectionView)

        NSLayoutConstraint.activate([
            backButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            backButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),

            headerLabel.topAnchor.constraint(equalTo: backButton.bottomAnchor, constant: 8),
            headerLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),

            collectionView.topAnchor.constraint(equalTo: headerLabel.bottomAnchor, constant: 12),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    @objc private func onBack() {
        navigationController?.popViewController(animated: true)
    }
}

// MARK: - 数据源 / 委托

extension LevelSelectViewController: UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return LevelManager.shared.levelCount
    }

    func collectionView(_ collectionView: UICollectionView,
                        cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: LevelCell.reuseId, for: indexPath) as! LevelCell
        if let lv = LevelManager.shared.level(at: indexPath.item) {
            let done = LevelManager.shared.isCompleted(levelId: lv.id)
            cell.configure(number: lv.id, difficulty: lv.difficulty, completed: done)
        }
        return cell
    }

    func collectionView(_ collectionView: UICollectionView,
                        layout collectionViewLayout: UICollectionViewLayout,
                        sizeForItemAt indexPath: IndexPath) -> CGSize {
        // 每行 5 个，左右各 20 边距、间距 12。
        let columns: CGFloat = 5
        let totalSpacing: CGFloat = 40 + (columns - 1) * 12
        let side = floor((view.bounds.width - totalSpacing) / columns)
        return CGSize(width: side, height: side)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let vc = GameViewController()
        vc.configure(mode: .single(indexPath.item))
        navigationController?.pushViewController(vc, animated: true)
    }
}

// MARK: - 单元格

private final class LevelCell: UICollectionViewCell {

    static let reuseId = "LevelCell"

    private let numberLabel = UILabel()
    private let checkLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)

        contentView.backgroundColor = Theme.card
        contentView.layer.cornerRadius = 12
        contentView.layer.borderWidth = 2

        numberLabel.translatesAutoresizingMaskIntoConstraints = false
        numberLabel.font = Theme.mono(18)
        numberLabel.textColor = Theme.textPrimary
        numberLabel.textAlignment = .center
        contentView.addSubview(numberLabel)

        checkLabel.translatesAutoresizingMaskIntoConstraints = false
        checkLabel.font = .systemFont(ofSize: 13, weight: .bold)
        checkLabel.text = "✓"
        checkLabel.textColor = Theme.green
        checkLabel.isHidden = true
        contentView.addSubview(checkLabel)

        NSLayoutConstraint.activate([
            numberLabel.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            numberLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            checkLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 5),
            checkLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -6)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(number: Int, difficulty: Int, completed: Bool) {
        numberLabel.text = "\(number)"
        let color = Theme.difficultyColor(difficulty)
        contentView.layer.borderColor = color.withAlphaComponent(completed ? 1.0 : 0.45).cgColor
        contentView.backgroundColor = completed
            ? color.withAlphaComponent(0.18)
            : Theme.card
        checkLabel.isHidden = !completed
    }
}
