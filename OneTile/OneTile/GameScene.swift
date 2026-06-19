//
//  GameScene.swift
//  OneTile
//
//  游戏主场景：手牌的布局、选牌、出牌判定、弃牌入河动画、成功粒子、提示高亮。
//  纯 SpriteKit。与外部（UIViewController）通过 GameSceneDelegate 通信。
//
//  布局策略（修复“牌不显示”的关键）：
//    · 不在 didMove 里依赖外部尺寸；用 self.size（resizeFill 会持续更新）。
//    · 真正布局发生在 layoutHand()，它在每次 loadHand 和 didChangeSize 时调用，
//      保证视图尺寸最终确定后牌一定会重新摆放到正确位置。
//

import SpriteKit

protocol GameSceneDelegate: AnyObject {
    func gameScene(_ scene: GameScene, didSelectTileValue value: Int, index: Int)
    func gameSceneDidDiscardCorrectly(_ scene: GameScene, discardedValue: Int)
    func gameSceneDidDiscardWrong(_ scene: GameScene, discardedValue: Int)
    func gameScene(_ scene: GameScene, didLongPressTileValue value: Int)
    func gameSceneDidRequestReset(_ scene: GameScene)
}

final class GameScene: SKScene {

    weak var gameDelegate: GameSceneDelegate?

    // MARK: - 节点

    /// 手牌容器（所有 TileNode 挂在此下，便于整体定位）。
    private let handContainer = SKNode()
    /// 弃牌河容器。
    private let riverContainer = SKNode()
    /// 顶部标题文字（场景内的氛围标题，非 UIKit 控件）。
    private var titleLabel: SKLabelNode!

    // MARK: - 数据

    /// 当前手牌（14 张编码）。
    private var hand: [Int] = []
    /// 正解弃牌编码。
    private var correctDiscard: Int = -1
    /// 当前所有牌节点。
    private var tileNodes: [TileNode] = []
    /// 对象池。
    private var pool: [TileNode] = []
    /// 当前选中的牌节点。
    private var selectedNode: TileNode?
    /// 出牌锁：动画播放期间禁止再操作。
    private var isLocked = false

    // MARK: - 布局参数

    private var handCenterY: CGFloat = 0
    private let tileGap: CGFloat = 6

    // MARK: - 触摸

    private var touchBeganTime: TimeInterval = 0
    private var touchBeganNode: TileNode?
    private var longPressFired = false
    private let longPressThreshold: TimeInterval = 0.45

    // MARK: - 生命周期

    override func didMove(to view: SKView) {
        backgroundColor = SKColor(red: 0.05, green: 0.06, blue: 0.09, alpha: 1.0)
        scaleMode = .resizeFill

        // 先确定手牌中心高度，避免在 didChangeSize 之前布局时牌落到 y=0（屏幕底部）。
        handCenterY = size.height * 0.46

        drawBackgroundDecor()

        handContainer.zPosition = 10
        addChild(handContainer)

        riverContainer.zPosition = 5
        addChild(riverContainer)

        setupTitle()
        positionRiver()

        // 若数据已先于 didMove 设置好，这里补一次布局。
        if !hand.isEmpty {
            rebuildTiles(slideIn: true)
        }
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        // 尺寸最终确定后重新布局，避免初次 0 尺寸导致牌堆叠在角落看不见。
        handCenterY = size.height * 0.46
        layoutHand(animated: false)
        repositionTitle()
        positionRiver()
    }

    // MARK: - 背景装饰

    private func drawBackgroundDecor() {
        // 顶部到底部的深色渐变用一个全屏精灵实现。
        let grad = SKShapeNode(rect: CGRect(x: 0, y: 0, width: 2000, height: 3000))
        grad.fillColor = SKColor(red: 0.07, green: 0.09, blue: 0.13, alpha: 1.0)
        grad.strokeColor = .clear
        grad.zPosition = -10
        grad.position = CGPoint(x: -100, y: -100)
        addChild(grad)

        // 手牌承托台：屏幕中部一条略亮的圆角“牌桌”。两行牌约 150pt 高，留余量。
        let mat = SKShapeNode(rectOf: CGSize(width: 4000, height: 196), cornerRadius: 0)
        mat.fillColor = SKColor(red: 0.10, green: 0.16, blue: 0.14, alpha: 1.0)
        mat.strokeColor = .clear
        mat.zPosition = -5
        mat.name = "feltMat"
        addChild(mat)
    }

    private func setupTitle() {
        titleLabel = SKLabelNode(text: "Discard the one tile that leaves you tenpai")
        titleLabel.fontName = "AvenirNext-Medium"
        titleLabel.fontSize = 13
        titleLabel.fontColor = SKColor(white: 0.65, alpha: 1.0)
        titleLabel.horizontalAlignmentMode = .center
        titleLabel.verticalAlignmentMode = .center
        titleLabel.zPosition = 20
        addChild(titleLabel)
        repositionTitle()
    }

    private func repositionTitle() {
        guard titleLabel != nil else { return }
        titleLabel.position = CGPoint(x: size.width / 2, y: handCenterY + 118)
    }

    private func positionRiver() {
        riverContainer.position = CGPoint(x: size.width / 2, y: handCenterY - 150)
        if let mat = childNode(withName: "feltMat") {
            mat.position = CGPoint(x: size.width / 2, y: handCenterY)
        }
    }

    // MARK: - 加载手牌

    /// 载入一手新牌。
    func loadHand(_ newHand: [Int], correctDiscard: Int) {
        self.hand = newHand
        self.correctDiscard = correctDiscard
        self.selectedNode = nil
        self.isLocked = false

        clearRiver()

        if handContainer.parent != nil {
            rebuildTiles(slideIn: true)
        }
        // 若 didMove 尚未跑（极少见），didMove 末尾会补建。
    }

    /// 销毁旧牌、按手牌重建节点。
    private func rebuildTiles(slideIn: Bool) {
        for node in tileNodes {
            node.recycle()
            pool.append(node)
        }
        tileNodes.removeAll()

        var index = 0
        while index < hand.count {
            let node = dequeueTile()
            node.configure(value: hand[index], index: index)
            handContainer.addChild(node)
            tileNodes.append(node)
            index += 1
        }

        layoutHand(animated: false)

        if slideIn {
            playDealAnimation()
        }
    }

    /// 从池中取一个 TileNode；没有则新建。
    private func dequeueTile() -> TileNode {
        if let reused = pool.popLast() {
            reused.isHidden = false
            return reused
        }
        return TileNode()
    }

    // MARK: - 布局

    /// 把所有牌按“自适应分行 + 按屏宽整体缩放”摆好。
    ///
    /// 旧实现把 14 张排成单行（≈834pt）远超屏宽被切掉。现在：
    ///   · 14 张分两行（7+7），其它张数也按 ≤7/行 自动分行；
    ///   · 计算每行所需宽度，若超过可用宽度则整体缩放（layoutScale）到刚好放下；
    ///   · 两行之间留出行距，整组在 handCenterY 上下对称排布。
    private func layoutHand(animated: Bool) {
        guard !tileNodes.isEmpty else { return }

        let count = tileNodes.count
        let rows = rowSplit(for: count)              // 每行牌数，如 [7,7]
        let maxPerRow = rows.max() ?? count

        let baseW = TileNode.tileSize.width
        let baseH = TileNode.tileSize.height

        // 可用宽度（留左右边距），据此决定整体缩放。
        let available = size.width - 36
        let neededAtScale1 = CGFloat(maxPerRow) * baseW + CGFloat(maxPerRow - 1) * tileGap
        let scale = min(1.0, available / neededAtScale1)

        let tileW = baseW * scale
        let tileH = baseH * scale
        let gap = tileGap * scale
        let rowGap = tileH * 0.34                     // 行距

        handContainer.position = CGPoint(x: size.width / 2, y: handCenterY)

        // 整组竖直方向居中：总高度 = 行数*行高 + (行数-1)*行距。
        let rowCount = rows.count
        let blockHeight = CGFloat(rowCount) * tileH + CGFloat(rowCount - 1) * rowGap
        let topRowCenterY = blockHeight / 2 - tileH / 2

        var nodeIndex = 0
        for (r, perRow) in rows.enumerated() {
            let rowWidth = CGFloat(perRow) * tileW + CGFloat(perRow - 1) * gap
            let startX = -rowWidth / 2 + tileW / 2
            let rowY = topRowCenterY - CGFloat(r) * (tileH + rowGap)

            var c = 0
            while c < perRow {
                let node = tileNodes[nodeIndex]
                node.layoutScale = scale
                node.baseY = rowY
                let x = startX + CGFloat(c) * (tileW + gap)
                let target = CGPoint(x: x, y: node.isSelected ? rowY + 14 : rowY)
                let targetScale = (node.isSelected ? 1.12 : 1.0) * scale

                if animated {
                    let move = SKAction.move(to: target, duration: 0.18)
                    move.timingMode = .easeOut
                    let sc = SKAction.scale(to: targetScale, duration: 0.18)
                    sc.timingMode = .easeOut
                    node.run(SKAction.group([move, sc]))
                } else {
                    node.position = target
                    node.setScale(targetScale)
                }

                nodeIndex += 1
                c += 1
            }
        }
    }

    /// 决定 count 张牌如何分行：尽量每行 ≤7 且两行尽量均衡。
    private func rowSplit(for count: Int) -> [Int] {
        if count <= 7 {
            return [count]
        }
        // 8...14 分两行，均衡（向上取整在第一行）。
        let top = (count + 1) / 2
        let bottom = count - top
        return [top, bottom]
    }

    /// 发牌动画：依次从下方滑入。
    private func playDealAnimation() {
        var i = 0
        while i < tileNodes.count {
            let node = tileNodes[i]
            let finalPos = node.position
            node.position = CGPoint(x: finalPos.x, y: finalPos.y - 180)
            node.alpha = 0.0

            let delay = SKAction.wait(forDuration: Double(i) * 0.035)
            let fade = SKAction.fadeIn(withDuration: 0.18)
            let move = SKAction.move(to: finalPos, duration: 0.22)
            move.timingMode = .easeOut
            let group = SKAction.group([fade, move])
            let seq = SKAction.sequence([delay, group])
            node.run(seq)
            i += 1
        }
    }

    // MARK: - 弃牌河

    private func clearRiver() {
        riverContainer.removeAllChildren()
    }

    /// 在河里放一张缩小的弃牌。
    private func addToRiver(value: Int) {
        let node = TileNode()
        node.configure(value: value, index: -1)
        node.setScale(0.5)
        node.position = .zero
        riverContainer.addChild(node)
    }

    // MARK: - 选牌

    private func selectTile(_ node: TileNode) {
        if isLocked { return }

        if selectedNode === node {
            // 再次点击 → 取消选中。
            node.setSelected(false, animated: true)
            selectedNode = nil
            return
        }

        selectedNode?.setSelected(false, animated: true)
        node.setSelected(true, animated: true)
        selectedNode = node

        gameDelegate?.gameScene(self, didSelectTileValue: node.tileValue, index: node.handIndex)
    }

    /// 是否已选中某张牌。
    var hasSelection: Bool {
        return selectedNode != nil
    }

    /// 当前选中牌的编码（无则 -1）。
    var selectedValue: Int {
        return selectedNode?.tileValue ?? -1
    }

    // MARK: - 出牌判定

    /// 对当前选中的牌执行“出牌并检查”。
    func discardSelected() {
        guard !isLocked, let node = selectedNode else { return }
        isLocked = true

        if node.tileValue == correctDiscard {
            performCorrectDiscard(node)
        } else {
            performWrongDiscard(node)
        }
    }

    private func performCorrectDiscard(_ node: TileNode) {
        let discarded = node.tileValue
        node.flashWinningHighlight()

        // 飞入弃牌河。
        let riverWorldPos = riverContainer.position
        let targetInContainer = convert(riverWorldPos, to: handContainer)

        let lift = SKAction.moveBy(x: 0, y: 18, duration: 0.12)
        lift.timingMode = .easeOut
        let fly = SKAction.move(to: targetInContainer, duration: 0.34)
        fly.timingMode = .easeIn
        let shrink = SKAction.scale(to: 0.5, duration: 0.34)
        let flyGroup = SKAction.group([fly, shrink])
        let fadeOut = SKAction.fadeOut(withDuration: 0.12)

        let placeInRiver = SKAction.run { [weak self] in
            guard let self = self else { return }
            self.addToRiver(value: discarded)
            self.spawnSuccessParticles()
        }

        let notify = SKAction.run { [weak self] in
            guard let self = self else { return }
            self.gameDelegate?.gameSceneDidDiscardCorrectly(self, discardedValue: discarded)
        }

        let seq = SKAction.sequence([lift, flyGroup, placeInRiver, fadeOut, notify])
        node.run(seq)

        // 其余牌轻微聚拢 + 整体微微高亮，暗示“听牌成立”。
        highlightRemainingAsTenpai(except: node)
    }

    private func performWrongDiscard(_ node: TileNode) {
        let discarded = node.tileValue

        // 红色错误闪烁 + 左右摇晃。
        let originalX = node.position.x
        let shakeLeft = SKAction.moveTo(x: originalX - 8, duration: 0.05)
        let shakeRight = SKAction.moveTo(x: originalX + 8, duration: 0.05)
        let shakeBack = SKAction.moveTo(x: originalX, duration: 0.05)
        let shake = SKAction.sequence([shakeLeft, shakeRight, shakeLeft, shakeRight, shakeBack])

        let redFlash = SKAction.run {
            let overlay = SKShapeNode(rectOf: TileNode.tileSize, cornerRadius: TileNode.cornerRadius)
            overlay.fillColor = SKColor(red: 1.0, green: 0.2, blue: 0.2, alpha: 0.5)
            overlay.strokeColor = .clear
            overlay.zPosition = 50
            overlay.name = "redFlash"
            node.addChild(overlay)
            let fade = SKAction.fadeOut(withDuration: 0.4)
            let remove = SKAction.removeFromParent()
            overlay.run(SKAction.sequence([fade, remove]))
        }

        let unselect = SKAction.run { [weak self] in
            guard let self = self else { return }
            node.setSelected(false, animated: true)
            self.selectedNode = nil
            self.isLocked = false
        }

        let notify = SKAction.run { [weak self] in
            guard let self = self else { return }
            self.gameDelegate?.gameSceneDidDiscardWrong(self, discardedValue: discarded)
        }

        let group = SKAction.group([shake, redFlash])
        let seq = SKAction.sequence([group, unselect, notify])
        node.run(seq)
    }

    /// 把除弃牌外的其它牌做一个轻微的金色脉冲，表示听牌成立。
    private func highlightRemainingAsTenpai(except discarded: TileNode) {
        for node in tileNodes where node !== discarded {
            let base = node.layoutScale
            let wait = SKAction.wait(forDuration: 0.3)
            let scaleUp = SKAction.scale(to: base * 1.06, duration: 0.15)
            let scaleDown = SKAction.scale(to: base, duration: 0.15)
            let pulse = SKAction.sequence([wait, scaleUp, scaleDown])
            node.run(pulse)
        }
    }

    // MARK: - 成功粒子

    private func spawnSuccessParticles() {
        let emitter = SKEmitterNode()
        emitter.particleTexture = makeSparkTexture()
        emitter.particleBirthRate = 600
        emitter.numParticlesToEmit = 90
        emitter.particleLifetime = 0.9
        emitter.particleLifetimeRange = 0.3
        emitter.emissionAngle = 0
        emitter.emissionAngleRange = CGFloat.pi * 2
        emitter.particleSpeed = 180
        emitter.particleSpeedRange = 80
        emitter.particleAlpha = 0.9
        emitter.particleAlphaSpeed = -1.0
        emitter.particleScale = 0.35
        emitter.particleScaleRange = 0.2
        emitter.particleScaleSpeed = -0.2
        emitter.particleColor = SKColor(red: 1.0, green: 0.82, blue: 0.3, alpha: 1.0)
        emitter.particleColorBlendFactor = 1.0
        emitter.position = riverContainer.position
        emitter.zPosition = 100
        addChild(emitter)

        let wait = SKAction.wait(forDuration: 1.4)
        let remove = SKAction.removeFromParent()
        emitter.run(SKAction.sequence([wait, remove]))
    }

    /// 生成一个小圆点纹理给粒子用。
    private func makeSparkTexture() -> SKTexture {
        let size = CGSize(width: 16, height: 16)
        let renderer = UIGraphicsImageRenderer(size: size)
        let img = renderer.image { ctx in
            let rect = CGRect(origin: .zero, size: size)
            UIColor.white.setFill()
            ctx.cgContext.fillEllipse(in: rect)
        }
        return SKTexture(image: img)
    }

    // MARK: - 提示

    /// 高亮正解牌（蓝色脉冲）。
    func revealCorrectDiscard() {
        for node in tileNodes where node.tileValue == correctDiscard {
            node.flashHintHighlight()
            break
        }
    }

    /// 取一个“可疑提示”——返回正解牌的简短名字（不直接高亮）。
    func suspiciousHintText() -> String {
        return "Think about which tile is most isolated."
    }

    // MARK: - 触摸处理

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let location = touch.location(in: self)

        touchBeganTime = touch.timestamp
        longPressFired = false
        touchBeganNode = tileNode(at: location)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let location = touch.location(in: self)
        let elapsed = touch.timestamp - touchBeganTime

        // 长按：触发分析回放。
        if let node = tileNode(at: location),
           node === touchBeganNode,
           elapsed >= longPressThreshold {
            gameDelegate?.gameScene(self, didLongPressTileValue: node.tileValue)
            return
        }

        // 普通点击在牌上 → 选牌。
        if let node = tileNode(at: location), node === touchBeganNode {
            selectTile(node)
            return
        }

        // 点击空白处 → 取消选中。
        if touchBeganNode == nil {
            selectedNode?.setSelected(false, animated: true)
            selectedNode = nil
        }
    }

    /// 命中测试：找到 location 下最上层的 TileNode。
    private func tileNode(at location: CGPoint) -> TileNode? {
        let nodes = self.nodes(at: location)
        for n in nodes {
            var current: SKNode? = n
            while let c = current {
                if let tile = c as? TileNode, tile.tileValue >= 0 {
                    return tile
                }
                current = c.parent
            }
        }
        return nil
    }
}
