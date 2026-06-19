//
//  TileNode.swift
//  OneTile
//
//  屏上的一张牌。内部是一个贴了“写实牌面位图”的 SKSpriteNode，
//  外加选中发光、抬起、提示闪烁等视图状态。
//  纹理来自 TileImageFactory（按 value 缓存），支持对象池复用。
//

import SpriteKit

final class TileNode: SKNode {

    /// 牌的显示尺寸（点）。比例 ≈ 真实麻将牌的修长感。
    static let tileSize = CGSize(width: 54, height: 74)
    /// 圆角，用于选中边框。
    static let cornerRadius: CGFloat = 9

    // MARK: - 子节点

    /// 牌面精灵（写实位图）。
    private let face: SKSpriteNode
    /// 选中时的金色发光边框。
    private let glow: SKShapeNode
    /// 牌下方的接触阴影（增强立体/悬浮感）。
    private let dropShadow: SKShapeNode

    // MARK: - 状态

    /// 当前承载的牌编码（-1 表示空闲在池中）。
    private(set) var tileValue: Int = -1
    /// 在手牌数组中的索引。
    var handIndex: Int = -1
    /// 是否选中。
    private(set) var isSelected: Bool = false
    /// 未抬起时的基准 y，用于选中抬起后复位。
    var baseY: CGFloat = 0
    /// 布局缩放：多行/窄屏时整体缩小牌，选中放大会在此基础上叠加。
    var layoutScale: CGFloat = 1.0

    // MARK: - 纹理缓存（所有 TileNode 共享）

    private static var textureCache: [Int: SKTexture] = [:]

    private static func texture(for value: Int) -> SKTexture {
        if let t = textureCache[value] {
            return t
        }
        let image = TileImageFactory.shared.image(for: value)
        let tex = SKTexture(image: image)
        tex.filteringMode = .linear
        textureCache[value] = tex
        return tex
    }

    // MARK: - 初始化

    override init() {
        let size = TileNode.tileSize

        // 接触阴影：牌正下方一片半透明深色圆角。
        let shadowRect = CGRect(x: -size.width / 2, y: -size.height / 2 - 3,
                                width: size.width, height: size.height)
        dropShadow = SKShapeNode(rect: shadowRect, cornerRadius: TileNode.cornerRadius)
        dropShadow.fillColor = SKColor(white: 0.0, alpha: 0.35)
        dropShadow.strokeColor = .clear
        dropShadow.zPosition = 0

        // 牌面精灵（纹理稍后在 configure 中替换）。
        face = SKSpriteNode(color: .clear, size: size)
        face.zPosition = 1

        // 金色发光边框（默认隐藏）。
        let glowRect = CGRect(x: -size.width / 2 - 3, y: -size.height / 2 - 3,
                              width: size.width + 6, height: size.height + 6)
        glow = SKShapeNode(rect: glowRect, cornerRadius: TileNode.cornerRadius + 2)
        glow.fillColor = .clear
        glow.strokeColor = SKColor(red: 1.0, green: 0.82, blue: 0.30, alpha: 1.0)
        glow.lineWidth = 3.0
        glow.glowWidth = 6.0
        glow.alpha = 0.0
        glow.zPosition = 2

        super.init()

        addChild(dropShadow)
        addChild(face)
        addChild(glow)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - 配置 / 回收（对象池）

    /// 用某张牌配置本节点。
    func configure(value: Int, index: Int) {
        tileValue = value
        handIndex = index
        layoutScale = 1.0
        face.texture = TileNode.texture(for: value)
        face.size = TileNode.tileSize
        setSelected(false, animated: false)
        face.zRotation = 0
        face.position = .zero
        alpha = 1.0
        setScale(1.0)
        isHidden = false
    }

    /// 回收进池。
    func recycle() {
        removeAllActions()
        tileValue = -1
        handIndex = -1
        isSelected = false
        glow.alpha = 0.0
        face.zRotation = 0
        face.position = .zero
        setScale(1.0)
        isHidden = true
        removeFromParent()
    }

    // MARK: - 选中

    /// 设置选中态：选中则金框发光 + 放大 + 抬起。
    func setSelected(_ selected: Bool, animated: Bool) {
        isSelected = selected

        let targetGlow: CGFloat = selected ? 1.0 : 0.0
        let targetScale: CGFloat = (selected ? 1.12 : 1.0) * layoutScale
        let targetY: CGFloat = selected ? baseY + 14 : baseY

        if animated {
            let glowFade = SKAction.fadeAlpha(to: targetGlow, duration: 0.12)
            glow.run(glowFade)

            let scaleAction = SKAction.scale(to: targetScale, duration: 0.12)
            scaleAction.timingMode = .easeOut
            self.run(scaleAction)

            let moveAction = SKAction.moveTo(y: targetY, duration: 0.12)
            moveAction.timingMode = .easeOut
            self.run(moveAction)
        } else {
            glow.alpha = targetGlow
            self.setScale(targetScale)
            self.position.y = targetY
        }
    }

    // MARK: - 高亮闪烁

    /// 正解高亮：金色脉冲 3 次。
    func flashWinningHighlight() {
        glow.strokeColor = SKColor(red: 1.0, green: 0.82, blue: 0.30, alpha: 1.0)
        runPulse(times: 3)
    }

    /// 提示高亮：蓝色脉冲 3 次。
    func flashHintHighlight() {
        glow.strokeColor = SKColor(red: 0.35, green: 0.70, blue: 1.0, alpha: 1.0)
        runPulse(times: 3)
    }

    private func runPulse(times: Int) {
        let up = SKAction.fadeAlpha(to: 1.0, duration: 0.18)
        let down = SKAction.fadeAlpha(to: 0.15, duration: 0.18)
        let one = SKAction.sequence([up, down])
        let repeated = SKAction.repeat(one, count: times)
        let restore = SKAction.run { [weak self] in
            guard let self = self else { return }
            self.glow.alpha = self.isSelected ? 1.0 : 0.0
            self.glow.strokeColor = SKColor(red: 1.0, green: 0.82, blue: 0.30, alpha: 1.0)
        }
        let full = SKAction.sequence([repeated, restore])
        glow.run(full)
    }
}
