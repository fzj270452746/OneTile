//
//  TileImageFactory.swift
//  OneTile
//
//  用 CoreGraphics 离屏绘制“贴近实体”的麻将牌位图，并缓存为 UIImage。
//  GameScene 再把这些图包成 SKTexture 贴到 SKSpriteNode 上。
//
//  设计要点（尽量还原真实麻将牌的观感）：
//    · 牌身：象牙白 → 米白的竖向渐变，四角圆润。
//    · 立体感：左上高光描边 + 右下投影描边，模拟牌的厚度与打光。
//    · 牌面内嵌一块略微下陷的“刻字面”，字/图带轻微阴影，像雕刻填色。
//    · 万子：上方汉字数字（一二三…九），下方红色「萬」。
//    · 筒子：真实的圆饼排布（铜钱样式：外圈+内圈+圆心），1/5筒带花心。
//    · 索子：竖向竹节（绿身+节纹+端帽）；一索画成绿色鸟形。
//    · 字牌：東南西北（藏青），中（红）、發（绿）、白（蓝框空心）。
//
//  所有坐标在“牌面像素尺寸”内用比例计算，方便整体缩放。
//

import UIKit

final class TileImageFactory {

    /// 单例：纹理只需生成一次。
    static let shared = TileImageFactory()

    /// 离屏渲染分辨率（@1x 像素）。比实际显示尺寸大，缩小后更锐利。
    private let renderSize = CGSize(width: 150, height: 204)

    /// value(0...33) → 已渲染好的牌面图。
    private var cache: [Int: UIImage] = [:]

    private init() {}

    // MARK: - 对外

    /// 取某张牌的牌面图（带缓存）。
    func image(for value: Int) -> UIImage {
        if let cached = cache[value] {
            return cached
        }
        let img = renderTile(value: value)
        cache[value] = img
        return img
    }

    /// 预生成全部 34 种牌面（可在启动时调用，避免运行中卡顿）。
    func preloadAll() {
        var v = 0
        while v < Tile.count {
            _ = image(for: v)
            v += 1
        }
    }

    // MARK: - 配色

    // 牌身
    private let bodyTop = UIColor(red: 0.99, green: 0.98, blue: 0.94, alpha: 1.0)
    private let bodyBottom = UIColor(red: 0.93, green: 0.90, blue: 0.82, alpha: 1.0)
    private let bodyEdgeLight = UIColor(white: 1.0, alpha: 0.95)
    private let bodyEdgeDark = UIColor(red: 0.72, green: 0.67, blue: 0.55, alpha: 1.0)
    private let faceInset = UIColor(red: 0.97, green: 0.96, blue: 0.90, alpha: 1.0)

    // 刻字
    private let manNumberColor = UIColor(red: 0.10, green: 0.20, blue: 0.45, alpha: 1.0) // 藏青
    private let manWanColor = UIColor(red: 0.78, green: 0.10, blue: 0.12, alpha: 1.0)     // 红萬
    private let pinOuter = UIColor(red: 0.08, green: 0.42, blue: 0.55, alpha: 1.0)        // 青筒
    private let pinInner = UIColor(red: 0.85, green: 0.30, blue: 0.12, alpha: 1.0)        // 橙红心
    private let souGreen = UIColor(red: 0.10, green: 0.50, blue: 0.22, alpha: 1.0)        // 竹绿
    private let souGreenDark = UIColor(red: 0.06, green: 0.34, blue: 0.14, alpha: 1.0)
    private let honorNavy = UIColor(red: 0.10, green: 0.16, blue: 0.38, alpha: 1.0)
    private let honorRed = UIColor(red: 0.80, green: 0.09, blue: 0.11, alpha: 1.0)
    private let honorGreen = UIColor(red: 0.07, green: 0.45, blue: 0.20, alpha: 1.0)
    private let honorBlue = UIColor(red: 0.16, green: 0.34, blue: 0.62, alpha: 1.0)

    // MARK: - 主绘制

    private func renderTile(value: Int) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: renderSize)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let full = CGRect(origin: .zero, size: renderSize)

            drawBody(cg, in: full)

            // 计算内嵌刻字面区域。
            let faceRect = full.insetBy(dx: renderSize.width * 0.12,
                                        dy: renderSize.height * 0.10)
            drawFaceInset(cg, in: faceRect)

            let tile = Tile(value)
            switch tile.suit {
            case .man:
                drawMan(cg, number: tile.number, in: faceRect)
            case .pin:
                drawPin(cg, number: tile.number, in: faceRect)
            case .sou:
                if tile.isOneOfBamboo {
                    drawBambooBird(cg, in: faceRect)
                } else {
                    drawSou(cg, number: tile.number, in: faceRect)
                }
            case .honor:
                drawHonor(cg, index: tile.honorIndex, in: faceRect)
            }
        }
    }

    // MARK: - 牌身（渐变 + 圆角 + 立体描边）

    private func drawBody(_ cg: CGContext, in rect: CGRect) {
        let radius = rect.width * 0.16
        let path = UIBezierPath(roundedRect: rect.insetBy(dx: 3, dy: 3), cornerRadius: radius)

        // 竖向渐变填充
        cg.saveGState()
        path.addClip()
        let colors = [bodyTop.cgColor, bodyBottom.cgColor] as CFArray
        let space = CGColorSpaceCreateDeviceRGB()
        if let grad = CGGradient(colorsSpace: space, colors: colors, locations: [0.0, 1.0]) {
            cg.drawLinearGradient(grad,
                                  start: CGPoint(x: rect.midX, y: rect.minY),
                                  end: CGPoint(x: rect.midX, y: rect.maxY),
                                  options: [])
        }
        cg.restoreGState()

        // 右下深色描边（厚度阴影感）
        cg.saveGState()
        let darkPath = UIBezierPath(roundedRect: rect.insetBy(dx: 3, dy: 3), cornerRadius: radius)
        bodyEdgeDark.setStroke()
        darkPath.lineWidth = 3.5
        darkPath.stroke()
        cg.restoreGState()

        // 左上高光描边
        cg.saveGState()
        let lightPath = UIBezierPath(roundedRect: rect.insetBy(dx: 5, dy: 5), cornerRadius: radius * 0.85)
        bodyEdgeLight.setStroke()
        lightPath.lineWidth = 2.0
        lightPath.stroke()
        cg.restoreGState()
    }

    /// 内嵌的略下陷刻字面。
    private func drawFaceInset(_ cg: CGContext, in rect: CGRect) {
        let radius = rect.width * 0.10
        let path = UIBezierPath(roundedRect: rect, cornerRadius: radius)
        cg.saveGState()
        faceInset.setFill()
        path.fill()
        // 上缘一道淡阴影，强调“凹进去”。
        UIColor(white: 0.0, alpha: 0.06).setStroke()
        path.lineWidth = 1.5
        path.stroke()
        cg.restoreGState()
    }

    // MARK: - 通用：带轻微阴影地画一段文字（居中于给定矩形）

    private func drawGlyph(_ cg: CGContext,
                           text: String,
                           color: UIColor,
                           fontSize: CGFloat,
                           weight: UIFont.Weight,
                           in rect: CGRect,
                           fontName: String? = nil) {

        let font: UIFont
        if let name = fontName, let f = UIFont(name: name, size: fontSize) {
            font = f
        } else {
            font = UIFont.systemFont(ofSize: fontSize, weight: weight)
        }

        let para = NSMutableParagraphStyle()
        para.alignment = .center

        // 先画一层浅阴影，制造雕刻凹陷感。
        let shadowAttrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: UIColor(white: 0.0, alpha: 0.18),
            .paragraphStyle: para
        ]
        let mainAttrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: para
        ]

        let textSize = (text as NSString).size(withAttributes: mainAttrs)
        let baseX = rect.midX - textSize.width / 2
        let baseY = rect.midY - textSize.height / 2

        (text as NSString).draw(at: CGPoint(x: baseX + 1.2, y: baseY + 1.4), withAttributes: shadowAttrs)
        (text as NSString).draw(at: CGPoint(x: baseX, y: baseY), withAttributes: mainAttrs)
    }

    // MARK: - 万子

    private func drawMan(_ cg: CGContext, number: Int, in rect: CGRect) {
        let chinese = ["一", "二", "三", "四", "五", "六", "七", "八", "九"]
        let numeral = chinese[number - 1]

        // 上半：汉字数字（藏青）
        let topRect = CGRect(x: rect.minX, y: rect.minY + rect.height * 0.04,
                             width: rect.width, height: rect.height * 0.42)
        drawGlyph(cg, text: numeral, color: manNumberColor,
                  fontSize: rect.height * 0.40, weight: .bold, in: topRect,
                  fontName: "PingFangSC-Semibold")

        // 下半：红色「萬」
        let bottomRect = CGRect(x: rect.minX, y: rect.minY + rect.height * 0.46,
                                width: rect.width, height: rect.height * 0.50)
        drawGlyph(cg, text: "萬", color: manWanColor,
                  fontSize: rect.height * 0.42, weight: .bold, in: bottomRect,
                  fontName: "PingFangSC-Semibold")
    }

    // MARK: - 筒子（圆饼/铜钱排布）

    /// 不同点数的圆饼中心布局（归一化坐标，原点左上，0...1）。
    private func pinLayout(_ n: Int) -> [CGPoint] {
        switch n {
        case 1:
            return [CGPoint(x: 0.5, y: 0.5)]
        case 2:
            return [CGPoint(x: 0.5, y: 0.28), CGPoint(x: 0.5, y: 0.72)]
        case 3:
            return [CGPoint(x: 0.26, y: 0.24), CGPoint(x: 0.5, y: 0.5), CGPoint(x: 0.74, y: 0.76)]
        case 4:
            return [CGPoint(x: 0.30, y: 0.28), CGPoint(x: 0.70, y: 0.28),
                    CGPoint(x: 0.30, y: 0.72), CGPoint(x: 0.70, y: 0.72)]
        case 5:
            return [CGPoint(x: 0.27, y: 0.25), CGPoint(x: 0.73, y: 0.25),
                    CGPoint(x: 0.5, y: 0.5),
                    CGPoint(x: 0.27, y: 0.75), CGPoint(x: 0.73, y: 0.75)]
        case 6:
            return [CGPoint(x: 0.30, y: 0.22), CGPoint(x: 0.70, y: 0.22),
                    CGPoint(x: 0.30, y: 0.5), CGPoint(x: 0.70, y: 0.5),
                    CGPoint(x: 0.30, y: 0.78), CGPoint(x: 0.70, y: 0.78)]
        case 7:
            return [CGPoint(x: 0.26, y: 0.20), CGPoint(x: 0.5, y: 0.20), CGPoint(x: 0.74, y: 0.20),
                    CGPoint(x: 0.38, y: 0.50), CGPoint(x: 0.62, y: 0.50),
                    CGPoint(x: 0.38, y: 0.80), CGPoint(x: 0.62, y: 0.80)]
        case 8:
            return [CGPoint(x: 0.30, y: 0.18), CGPoint(x: 0.70, y: 0.18),
                    CGPoint(x: 0.30, y: 0.39), CGPoint(x: 0.70, y: 0.39),
                    CGPoint(x: 0.30, y: 0.61), CGPoint(x: 0.70, y: 0.61),
                    CGPoint(x: 0.30, y: 0.82), CGPoint(x: 0.70, y: 0.82)]
        case 9:
            var pts: [CGPoint] = []
            let xs: [CGFloat] = [0.26, 0.5, 0.74]
            let ys: [CGFloat] = [0.22, 0.5, 0.78]
            for y in ys {
                for x in xs {
                    pts.append(CGPoint(x: x, y: y))
                }
            }
            return pts
        default:
            return [CGPoint(x: 0.5, y: 0.5)]
        }
    }

    private func drawPin(_ cg: CGContext, number: Int, in rect: CGRect) {
        let layout = pinLayout(number)

        // 圆饼直径随数量自适应：牌面越多点，单个越小。
        let diameter: CGFloat
        switch number {
        case 1: diameter = rect.width * 0.42
        case 2, 3: diameter = rect.width * 0.30
        case 4, 5, 6: diameter = rect.width * 0.26
        default: diameter = rect.width * 0.22
        }

        for p in layout {
            let cx = rect.minX + p.x * rect.width
            let cy = rect.minY + p.y * rect.height
            drawCoin(cg, center: CGPoint(x: cx, y: cy), diameter: diameter, ornate: number == 1)
        }
    }

    /// 画一枚铜钱样圆饼：外环色环 + 白圈 + 实心圆心。
    private func drawCoin(_ cg: CGContext, center: CGPoint, diameter: CGFloat, ornate: Bool) {
        let r = diameter / 2
        let outerRect = CGRect(x: center.x - r, y: center.y - r, width: diameter, height: diameter)

        // 外圈实心（青）
        cg.saveGState()
        pinOuter.setFill()
        cg.fillEllipse(in: outerRect)
        cg.restoreGState()

        // 中间白圈
        let midRect = outerRect.insetBy(dx: diameter * 0.20, dy: diameter * 0.20)
        cg.saveGState()
        UIColor(red: 0.97, green: 0.96, blue: 0.90, alpha: 1.0).setFill()
        cg.fillEllipse(in: midRect)
        cg.restoreGState()

        // 圆心（橙红）
        let coreRect = outerRect.insetBy(dx: diameter * 0.34, dy: diameter * 0.34)
        cg.saveGState()
        pinInner.setFill()
        cg.fillEllipse(in: coreRect)
        cg.restoreGState()

        // 一筒额外加一圈花瓣点缀
        if ornate {
            let petalCount = 8
            let petalR = diameter * 0.06
            let ringR = r * 0.66
            var i = 0
            while i < petalCount {
                let angle = CGFloat(i) / CGFloat(petalCount) * 2 * CGFloat.pi
                let px = center.x + cos(angle) * ringR
                let py = center.y + sin(angle) * ringR
                let petalRect = CGRect(x: px - petalR, y: py - petalR,
                                       width: petalR * 2, height: petalR * 2)
                cg.saveGState()
                pinOuter.setFill()
                cg.fillEllipse(in: petalRect)
                cg.restoreGState()
                i += 1
            }
        }
    }

    // MARK: - 索子（竹节）

    /// 竹节中心布局 + 每根高度比例。
    private func souLayout(_ n: Int) -> [CGPoint] {
        switch n {
        case 2:
            return [CGPoint(x: 0.5, y: 0.28), CGPoint(x: 0.5, y: 0.72)]
        case 3:
            return [CGPoint(x: 0.5, y: 0.20),
                    CGPoint(x: 0.32, y: 0.66), CGPoint(x: 0.68, y: 0.66)]
        case 4:
            return [CGPoint(x: 0.32, y: 0.30), CGPoint(x: 0.68, y: 0.30),
                    CGPoint(x: 0.32, y: 0.70), CGPoint(x: 0.68, y: 0.70)]
        case 5:
            return [CGPoint(x: 0.28, y: 0.28), CGPoint(x: 0.72, y: 0.28),
                    CGPoint(x: 0.5, y: 0.5),
                    CGPoint(x: 0.28, y: 0.72), CGPoint(x: 0.72, y: 0.72)]
        case 6:
            return [CGPoint(x: 0.28, y: 0.30), CGPoint(x: 0.5, y: 0.30), CGPoint(x: 0.72, y: 0.30),
                    CGPoint(x: 0.28, y: 0.70), CGPoint(x: 0.5, y: 0.70), CGPoint(x: 0.72, y: 0.70)]
        case 7:
            return [CGPoint(x: 0.5, y: 0.18),
                    CGPoint(x: 0.28, y: 0.55), CGPoint(x: 0.5, y: 0.55), CGPoint(x: 0.72, y: 0.55),
                    CGPoint(x: 0.28, y: 0.84), CGPoint(x: 0.5, y: 0.84), CGPoint(x: 0.72, y: 0.84)]
        case 8:
            return [CGPoint(x: 0.28, y: 0.22), CGPoint(x: 0.5, y: 0.22), CGPoint(x: 0.72, y: 0.22),
                    CGPoint(x: 0.39, y: 0.52), CGPoint(x: 0.61, y: 0.52),
                    CGPoint(x: 0.28, y: 0.82), CGPoint(x: 0.5, y: 0.82), CGPoint(x: 0.72, y: 0.82)]
        case 9:
            var pts: [CGPoint] = []
            let xs: [CGFloat] = [0.28, 0.5, 0.72]
            let ys: [CGFloat] = [0.22, 0.5, 0.78]
            for y in ys {
                for x in xs {
                    pts.append(CGPoint(x: x, y: y))
                }
            }
            return pts
        default:
            return [CGPoint(x: 0.5, y: 0.5)]
        }
    }

    private func drawSou(_ cg: CGContext, number: Int, in rect: CGRect) {
        let layout = souLayout(number)

        // 单根竹节尺寸随数量自适应。
        let stickW: CGFloat
        let stickH: CGFloat
        switch number {
        case 2, 3:
            stickW = rect.width * 0.13
            stickH = rect.height * 0.34
        case 4, 5, 6:
            stickW = rect.width * 0.11
            stickH = rect.height * 0.30
        default:
            stickW = rect.width * 0.095
            stickH = rect.height * 0.24
        }

        for p in layout {
            let cx = rect.minX + p.x * rect.width
            let cy = rect.minY + p.y * rect.height
            drawBambooStick(cg, center: CGPoint(x: cx, y: cy), width: stickW, height: stickH)
        }
    }

    /// 画一根竖向竹节：绿色圆角条 + 上下端帽 + 中间节纹。
    private func drawBambooStick(_ cg: CGContext, center: CGPoint, width: CGFloat, height: CGFloat) {
        let rect = CGRect(x: center.x - width / 2, y: center.y - height / 2,
                          width: width, height: height)
        let radius = width * 0.45
        let path = UIBezierPath(roundedRect: rect, cornerRadius: radius)

        // 竹身渐变
        cg.saveGState()
        path.addClip()
        let colors = [souGreen.cgColor, souGreenDark.cgColor] as CFArray
        let space = CGColorSpaceCreateDeviceRGB()
        if let grad = CGGradient(colorsSpace: space, colors: colors, locations: [0.0, 1.0]) {
            cg.drawLinearGradient(grad,
                                  start: CGPoint(x: rect.minX, y: rect.midY),
                                  end: CGPoint(x: rect.maxX, y: rect.midY),
                                  options: [])
        }
        cg.restoreGState()

        // 中间节纹（一道深色横线）
        cg.saveGState()
        souGreenDark.setStroke()
        let knot = UIBezierPath()
        knot.move(to: CGPoint(x: rect.minX, y: rect.midY))
        knot.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        knot.lineWidth = max(1.0, width * 0.12)
        knot.stroke()
        cg.restoreGState()

        // 顶部高光
        cg.saveGState()
        UIColor(white: 1.0, alpha: 0.35).setStroke()
        let hi = UIBezierPath()
        hi.move(to: CGPoint(x: rect.minX + width * 0.3, y: rect.minY + height * 0.12))
        hi.addLine(to: CGPoint(x: rect.minX + width * 0.3, y: rect.maxY - height * 0.12))
        hi.lineWidth = max(1.0, width * 0.10)
        hi.stroke()
        cg.restoreGState()
    }

    // MARK: - 一索（鸟形）

    private func drawBambooBird(_ cg: CGContext, in rect: CGRect) {
        let cx = rect.midX
        let cy = rect.midY
        let s = min(rect.width, rect.height)

        // 身体（绿色椭圆）
        let bodyRect = CGRect(x: cx - s * 0.20, y: cy - s * 0.05,
                              width: s * 0.40, height: s * 0.50)
        cg.saveGState()
        souGreen.setFill()
        cg.fillEllipse(in: bodyRect)
        cg.restoreGState()

        // 头（上方小圆）
        let headR = s * 0.13
        let headRect = CGRect(x: cx - headR, y: cy - s * 0.30,
                              width: headR * 2, height: headR * 2)
        cg.saveGState()
        souGreenDark.setFill()
        cg.fillEllipse(in: headRect)
        cg.restoreGState()

        // 红色尖喙（朝右上的小三角）
        cg.saveGState()
        honorRed.setFill()
        let beak = UIBezierPath()
        beak.move(to: CGPoint(x: cx + headR * 0.6, y: cy - s * 0.22))
        beak.addLine(to: CGPoint(x: cx + headR * 1.9, y: cy - s * 0.26))
        beak.addLine(to: CGPoint(x: cx + headR * 0.6, y: cy - s * 0.12))
        beak.close()
        beak.fill()
        cg.restoreGState()

        // 眼睛（白底黑点）
        let eyeR = s * 0.035
        let eyeRect = CGRect(x: cx - eyeR, y: cy - s * 0.24, width: eyeR * 2, height: eyeR * 2)
        cg.saveGState()
        UIColor.white.setFill()
        cg.fillEllipse(in: eyeRect.insetBy(dx: -eyeR * 0.6, dy: -eyeR * 0.6))
        UIColor.black.setFill()
        cg.fillEllipse(in: eyeRect)
        cg.restoreGState()

        // 尾羽（下方两片，带红尖）
        cg.saveGState()
        souGreenDark.setFill()
        let tail = UIBezierPath()
        tail.move(to: CGPoint(x: cx - s * 0.05, y: cy + s * 0.40))
        tail.addLine(to: CGPoint(x: cx - s * 0.22, y: cy + s * 0.46))
        tail.addLine(to: CGPoint(x: cx + s * 0.02, y: cy + s * 0.30))
        tail.close()
        tail.fill()
        let tail2 = UIBezierPath()
        tail2.move(to: CGPoint(x: cx + s * 0.05, y: cy + s * 0.40))
        tail2.addLine(to: CGPoint(x: cx + s * 0.22, y: cy + s * 0.46))
        tail2.addLine(to: CGPoint(x: cx - s * 0.02, y: cy + s * 0.30))
        tail2.close()
        tail2.fill()
        cg.restoreGState()

        // 红色脚爪
        cg.saveGState()
        honorRed.setStroke()
        let legs = UIBezierPath()
        legs.move(to: CGPoint(x: cx, y: cy + s * 0.42))
        legs.addLine(to: CGPoint(x: cx, y: cy + s * 0.50))
        legs.lineWidth = max(1.5, s * 0.02)
        legs.stroke()
        cg.restoreGState()
    }

    // MARK: - 字牌

    private func drawHonor(_ cg: CGContext, index: Int, in rect: CGRect) {
        // 0东 1南 2西 3北 4白 5发 6中
        switch index {
        case 0:
            drawHonorChar(cg, big: "東", small: "East", color: honorNavy, in: rect)
        case 1:
            drawHonorChar(cg, big: "南", small: "South", color: honorNavy, in: rect)
        case 2:
            drawHonorChar(cg, big: "西", small: "West", color: honorNavy, in: rect)
        case 3:
            drawHonorChar(cg, big: "北", small: "North", color: honorNavy, in: rect)
        case 4:
            drawWhiteDragon(cg, in: rect)
        case 5:
            drawHonorChar(cg, big: "發", small: nil, color: honorGreen, in: rect)
        case 6:
            drawHonorChar(cg, big: "中", small: nil, color: honorRed, in: rect)
        default:
            break
        }
    }

    private func drawHonorChar(_ cg: CGContext, big: String, small: String?, color: UIColor, in rect: CGRect) {
        if let small = small {
            // 风牌：大汉字 + 下方英文。
            let topRect = CGRect(x: rect.minX, y: rect.minY + rect.height * 0.06,
                                 width: rect.width, height: rect.height * 0.58)
            drawGlyph(cg, text: big, color: color,
                      fontSize: rect.height * 0.52, weight: .bold, in: topRect,
                      fontName: "PingFangSC-Semibold")
            let botRect = CGRect(x: rect.minX, y: rect.minY + rect.height * 0.66,
                                 width: rect.width, height: rect.height * 0.28)
            drawGlyph(cg, text: small, color: color,
                      fontSize: rect.height * 0.16, weight: .semibold, in: botRect)
        } else {
            // 中/發：单个大字居中。
            drawGlyph(cg, text: big, color: color,
                      fontSize: rect.height * 0.60, weight: .bold, in: rect,
                      fontName: "PingFangSC-Semibold")
        }
    }

    /// 白板：一个蓝色空心矩形框。
    private func drawWhiteDragon(_ cg: CGContext, in rect: CGRect) {
        let frameRect = rect.insetBy(dx: rect.width * 0.20, dy: rect.height * 0.16)
        cg.saveGState()
        honorBlue.setStroke()
        let path = UIBezierPath(roundedRect: frameRect, cornerRadius: rect.width * 0.05)
        path.lineWidth = max(2.5, rect.width * 0.04)
        path.stroke()
        // 对角细线点缀（传统白板常见画法之一）
        let diag = UIBezierPath()
        diag.move(to: CGPoint(x: frameRect.minX, y: frameRect.minY))
        diag.addLine(to: CGPoint(x: frameRect.maxX, y: frameRect.maxY))
        diag.lineWidth = max(1.5, rect.width * 0.02)
        UIColor(red: 0.16, green: 0.34, blue: 0.62, alpha: 0.5).setStroke()
        diag.stroke()
        cg.restoreGState()
    }
}
