import SpriteKit
import SwiftUI
import UIKit

struct ReelBoardSnapshot: Equatable {
    var grid: [GridCellDTO]
    var bet: UInt64
    var isBonus: Bool
    var columnSpinning: [Bool]
    var anticipateCol2: Bool
    var strikes: [Int]
    var revealing: Set<Int>
    var turbo: Bool
}

/// SwiftUI host for the GPU-rendered 3x3 reel board.
struct VolcanoReelSpriteBoard: UIViewRepresentable {
    let snapshot: ReelBoardSnapshot

    func makeCoordinator() -> VolcanoReelScene {
        let scene = VolcanoReelScene(size: CGSize(width: 300, height: 300))
        scene.scaleMode = .resizeFill
        return scene
    }

    func makeUIView(context: Context) -> SKView {
        let view = SKView()
        view.allowsTransparency = true
        view.isOpaque = false
        view.backgroundColor = .clear
        view.ignoresSiblingOrder = true
        view.shouldCullNonVisibleNodes = true
        view.preferredFramesPerSecond = UIScreen.main.maximumFramesPerSecond
        view.presentScene(context.coordinator)
        context.coordinator.apply(snapshot)
        return view
    }

    func updateUIView(_ view: SKView, context: Context) {
        context.coordinator.apply(snapshot)
    }
}

// MARK: - Textures

private enum ReelArt {
    static let symbolTextures: [Int: SKTexture] = {
        let names: [Int: String] = [
            1: "vc_coin_gold", 2: "vc_coin_red", 3: "vc_coin_mini", 4: "vc_coin_minor",
            5: "vc_coin_major", 6: "vc_orb_mystery", 7: "vc_orb_mystery_jp", 8: "vc_collect"
        ]
        var out: [Int: SKTexture] = [:]
        for (id, name) in names {
            let tex = SKTexture(imageNamed: name)
            tex.filteringMode = .linear
            out[id] = tex
        }
        return out
    }()

    static let glow: SKTexture = {
        let side: CGFloat = 128
        let img = UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { ctx in
            let colors = [UIColor(red: 1, green: 0.85, blue: 0.3, alpha: 1).cgColor,
                          UIColor(red: 1, green: 0.4, blue: 0.02, alpha: 0.55).cgColor,
                          UIColor(red: 1, green: 0.2, blue: 0, alpha: 0).cgColor] as CFArray
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.45, 1])!
            let c = CGPoint(x: side / 2, y: side / 2)
            ctx.cgContext.drawRadialGradient(g, startCenter: c, startRadius: 0, endCenter: c, endRadius: side / 2, options: [])
        }
        return SKTexture(image: img)
    }()

    static func tile(size: CGSize, red: Bool) -> SKTexture {
        let img = UIGraphicsImageRenderer(size: size).image { ctx in
            let rect = CGRect(origin: .zero, size: size)
            let path = UIBezierPath(roundedRect: rect, cornerRadius: min(size.width, size.height) * 0.08)
            path.addClip()
            let colors: [CGColor] = red
                ? [UIColor(red: 0.86, green: 0.10, blue: 0.12, alpha: 1).cgColor,
                   UIColor(red: 0.62, green: 0.03, blue: 0.08, alpha: 1).cgColor,
                   UIColor(red: 0.42, green: 0.01, blue: 0.05, alpha: 1).cgColor]
                : [UIColor(red: 0.50, green: 0.10, blue: 0.62, alpha: 1).cgColor,
                   UIColor(red: 0.34, green: 0.05, blue: 0.46, alpha: 1).cgColor,
                   UIColor(red: 0.22, green: 0.02, blue: 0.32, alpha: 1).cgColor]
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 0.55, 1])!
            let center = CGPoint(x: size.width / 2, y: size.height * 0.42)
            ctx.cgContext.drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center,
                                             endRadius: max(size.width, size.height) * 0.75, options: [.drawsAfterEndLocation])
            UIColor.black.withAlphaComponent(0.35).setStroke()
            path.lineWidth = 3
            path.stroke()
        }
        return SKTexture(image: img)
    }

    static func boardBackground(size: CGSize) -> SKTexture {
        let img = UIGraphicsImageRenderer(size: size).image { ctx in
            let colors = [UIColor(red: 1.0, green: 0.90, blue: 0.42, alpha: 1).cgColor,
                          UIColor(red: 0.86, green: 0.52, blue: 0.04, alpha: 1).cgColor,
                          UIColor(red: 1.0, green: 0.80, blue: 0.26, alpha: 1).cgColor] as CFArray
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.5, 1])!
            ctx.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
        }
        return SKTexture(image: img)
    }

    static func flame(size: CGSize) -> SKTexture {
        let img = UIGraphicsImageRenderer(size: size).image { ctx in
            let colors = [UIColor(red: 1, green: 0.2, blue: 0, alpha: 0.85).cgColor,
                          UIColor(red: 1, green: 0.6, blue: 0.05, alpha: 0.5).cgColor,
                          UIColor(red: 1, green: 0.85, blue: 0.2, alpha: 0.0).cgColor] as CFArray
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.5, 1])!
            ctx.cgContext.drawLinearGradient(g, start: CGPoint(x: 0, y: size.height), end: .zero, options: [])
            UIColor(red: 1, green: 0.75, blue: 0.1, alpha: 1).setStroke()
            let border = UIBezierPath(rect: CGRect(origin: .zero, size: size).insetBy(dx: 2, dy: 2))
            border.lineWidth = 4
            border.stroke()
        }
        return SKTexture(image: img)
    }

    static func label(_ text: String, size: CGFloat, fill: UIColor, stroke: UIColor) -> NSAttributedString {
        let font = UIFont(name: "AvenirNext-Heavy", size: size) ?? .systemFont(ofSize: size, weight: .black)
        return NSAttributedString(string: text, attributes: [
            .font: font,
            .foregroundColor: fill,
            .strokeColor: stroke,
            .strokeWidth: -5.0
        ])
    }

    /// Weighted filler for blurred reel strips; purely cosmetic, outcomes come from the Rust core.
    static func randomFiller(bonus: Bool) -> Int {
        let roll = Int.random(in: 0..<100)
        if bonus {
            switch roll {
            case 0..<58: return 0
            case 58..<84: return 1
            case 84..<89: return 6
            case 89..<93: return 3
            case 93..<96: return 4
            case 96..<98: return 7
            default: return 8
            }
        }
        switch roll {
        case 0..<46: return 0
        case 46..<76: return 1
        case 76..<82: return 2
        case 82..<86: return 6
        case 86..<90: return 3
        case 90..<93: return 4
        case 93..<95: return 5
        case 95..<97: return 7
        default: return 8
        }
    }

    static func fillerMult(_ symbol: Int) -> UInt64 {
        switch symbol {
        case 1: return UInt64.random(in: 1...4)
        case 2: return UInt64.random(in: 5...9)
        default: return 0
        }
    }
}

// MARK: - Symbol node

private final class CellSymbolNode: SKNode {
    private let glowSprite = SKSpriteNode(texture: ReelArt.glow)
    private let sprite = SKSpriteNode()
    private let valueLabel = SKLabelNode()
    private let multLabel = SKLabelNode()
    private(set) var symbol = 0
    private var side: CGFloat = 0

    init(side: CGFloat) {
        self.side = side
        super.init()
        // Explicit z-order: the view sets ignoresSiblingOrder, so equal z would draw in arbitrary order.
        glowSprite.blendMode = .add
        glowSprite.isHidden = true
        glowSprite.zPosition = 0.1
        sprite.zPosition = 0.2
        addChild(glowSprite)
        addChild(sprite)
        for label in [valueLabel, multLabel] {
            label.verticalAlignmentMode = .center
            label.horizontalAlignmentMode = .center
            label.zPosition = 0.3
            addChild(label)
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    func configure(symbol: Int, coins: UInt64, volcanoMult: Int, side: CGFloat) {
        self.symbol = symbol
        self.side = side
        let symSide = side * 0.88
        if let tex = ReelArt.symbolTextures[symbol] {
            sprite.texture = tex
            sprite.size = CGSize(width: symSide, height: symSide)
            sprite.isHidden = false
        } else {
            sprite.isHidden = true
        }

        let showsValue = (symbol == 1 || symbol == 2 || (symbol == 8 && coins > 0)) && coins > 0
        if showsValue {
            let text = CoinFormatter.format(coins)
            let factor: CGFloat = text.count <= 3 ? 0.30 : (text.count <= 5 ? 0.24 : 0.19)
            valueLabel.attributedText = ReelArt.label(
                text, size: side * factor, fill: .white,
                stroke: symbol == 2 ? UIColor(red: 0.35, green: 0, blue: 0, alpha: 1) : UIColor(red: 0.55, green: 0.18, blue: 0, alpha: 1)
            )
            valueLabel.position = .zero
            valueLabel.isHidden = false
        } else {
            valueLabel.isHidden = true
        }

        if volcanoMult > 1 && symbol != 0 {
            multLabel.attributedText = ReelArt.label(
                "x\(volcanoMult)", size: side * 0.24,
                fill: UIColor(red: 1, green: 0.9, blue: 0.3, alpha: 1),
                stroke: UIColor(red: 0.5, green: 0.02, blue: 0, alpha: 1)
            )
            multLabel.position = CGPoint(x: side * 0.30, y: side * 0.32)
            multLabel.isHidden = false
            glowSprite.size = CGSize(width: side * 1.25, height: side * 1.25)
            glowSprite.isHidden = false
        } else {
            multLabel.isHidden = true
            glowSprite.isHidden = true
        }
    }
}

// MARK: - Reel column

private final class ReelColumn {
    enum Phase { case idle, windup, spinning, stopping }

    let crop = SKCropNode()
    let strip = SKNode()
    let mask = SKNode()
    var nodes: [CellSymbolNode] = []
    var phase: Phase = .idle
    var velocity: CGFloat = 0
    var spinTime: TimeInterval = 0

    init() {
        crop.maskNode = mask
        crop.addChild(strip)
    }
}

// MARK: - Scene

final class VolcanoReelScene: SKScene {
    private var snapshot: ReelBoardSnapshot?
    private var shownGrid: [GridCellDTO] = []
    private var cellW: CGFloat = 0
    private var cellH: CGFloat = 0
    private var inset: CGFloat = 2

    private let boardBg = SKSpriteNode()
    private var tiles: [SKSpriteNode] = []
    private var statics: [CellSymbolNode] = []
    private var columns: [ReelColumn] = []
    private let tileLayer = SKNode()
    private let reelLayer = SKNode()
    private let staticLayer = SKNode()
    private let fxLayer = SKNode()
    private let anticipation = SKSpriteNode()
    private var lastTime: TimeInterval = 0
    private var tileBonusState: Bool?

    override init(size: CGSize) {
        super.init(size: size)
        backgroundColor = .clear
        anchorPoint = .zero
        boardBg.anchorPoint = .zero
        boardBg.zPosition = 0
        tileLayer.zPosition = 1
        reelLayer.zPosition = 2
        staticLayer.zPosition = 3
        anticipation.zPosition = 4
        fxLayer.zPosition = 5
        anticipation.isHidden = true
        [boardBg, tileLayer, reelLayer, staticLayer, anticipation, fxLayer].forEach { addChild($0) }
    }

    required init?(coder: NSCoder) { fatalError() }

    private var symbolSide: CGFloat { min(cellW, cellH) - inset * 2 }

    private func center(row: Int, col: Int) -> CGPoint {
        CGPoint(x: (CGFloat(col) + 0.5) * cellW, y: size.height - (CGFloat(row) + 0.5) * cellH)
    }

    private func rowY(_ row: Int) -> CGFloat {
        size.height - (CGFloat(row) + 0.5) * cellH
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        guard size.width > 10, size.height > 10 else { return }
        rebuildLayout()
    }

    private func rebuildLayout() {
        cellW = size.width / 3
        cellH = size.height / 3
        inset = max(2, min(cellW, cellH) * 0.025)

        boardBg.texture = ReelArt.boardBackground(size: size)
        boardBg.size = size

        tileLayer.removeAllChildren()
        staticLayer.removeAllChildren()
        reelLayer.removeAllChildren()
        fxLayer.removeAllChildren()
        tiles = []
        statics = []
        columns = []
        tileBonusState = nil

        let tileSize = CGSize(width: cellW - inset * 2, height: cellH - inset * 2)
        for idx in 0..<9 {
            let tile = SKSpriteNode(color: .clear, size: tileSize)
            tile.position = center(row: idx / 3, col: idx % 3)
            tileLayer.addChild(tile)
            tiles.append(tile)

            let node = CellSymbolNode(side: symbolSide)
            node.position = tile.position
            staticLayer.addChild(node)
            statics.append(node)
        }

        for c in 0..<3 {
            let column = ReelColumn()
            column.crop.position = CGPoint(x: CGFloat(c) * cellW, y: 0)
            reelLayer.addChild(column.crop)
            columns.append(column)
        }

        anticipation.texture = ReelArt.flame(size: CGSize(width: cellW, height: size.height))
        anticipation.size = CGSize(width: cellW, height: size.height)
        anticipation.position = CGPoint(x: 2.5 * cellW, y: size.height / 2)

        shownGrid = []
        if let snap = snapshot {
            snapshot = nil
            apply(snap)
        }
    }

    private func refreshTiles(bonus: Bool) {
        guard tileBonusState != bonus, !tiles.isEmpty else { return }
        tileBonusState = bonus
        let tileSize = tiles[0].size
        let purple = ReelArt.tile(size: tileSize, red: false)
        let red = ReelArt.tile(size: tileSize, red: true)
        for (idx, tile) in tiles.enumerated() {
            tile.texture = (bonus || idx / 3 == 1) ? red : purple
        }
    }

    // MARK: Snapshot handling

    func apply(_ new: ReelBoardSnapshot) {
        let prev = snapshot
        snapshot = new
        guard !tiles.isEmpty, new.grid.count == 9 else { return }

        refreshTiles(bonus: new.isBonus)

        for c in 0..<3 {
            let want = new.columnSpinning.indices.contains(c) ? new.columnSpinning[c] : false
            let column = columns[c]
            switch column.phase {
            case .idle:
                if want { startSpin(c, snap: new) }
            case .windup, .spinning:
                if !want { stopSpin(c, snap: new) }
            case .stopping:
                if want {
                    finishStop(c, animated: false)
                    startSpin(c, snap: new)
                }
            }
        }

        syncIdleCells(new)

        let showFlame = new.anticipateCol2 && columns[2].phase != .idle
        if showFlame && anticipation.isHidden {
            anticipation.isHidden = false
            anticipation.alpha = 0.6
            anticipation.run(.repeatForever(.sequence([
                .fadeAlpha(to: 1.0, duration: 0.12),
                .fadeAlpha(to: 0.55, duration: 0.12)
            ])), withKey: "pulse")
        } else if !showFlame && !anticipation.isHidden {
            anticipation.removeAction(forKey: "pulse")
            anticipation.isHidden = true
        }

        let oldStrikes = Set(prev?.strikes ?? [])
        for idx in new.strikes where !oldStrikes.contains(idx) && (0..<9).contains(idx) {
            playStrike(at: idx)
        }
    }

    private func syncIdleCells(_ snap: ReelBoardSnapshot) {
        let firstSync = shownGrid.count != 9
        if firstSync { shownGrid = snap.grid }
        for idx in 0..<9 where columns[idx % 3].phase == .idle {
            let cell = snap.grid[idx]
            if !firstSync && shownGrid[idx] == cell { continue }
            let old = firstSync ? nil : shownGrid[idx]
            shownGrid[idx] = cell
            let node = statics[idx]
            node.isHidden = false
            if snap.revealing.contains(idx) || (old.map { ($0.symbol == 6 || $0.symbol == 7) && cell.symbol != $0.symbol } ?? false) {
                flip(node) { [weak self] in
                    guard let self else { return }
                    node.configure(symbol: cell.symbol, coins: cell.displayCoins, volcanoMult: cell.volcanoMult, side: self.symbolSide)
                }
            } else {
                node.configure(symbol: cell.symbol, coins: cell.displayCoins, volcanoMult: cell.volcanoMult, side: symbolSide)
                if let old, old.volcanoMult != cell.volcanoMult, cell.volcanoMult > 1 {
                    pop(node, scale: 1.22)
                }
            }
        }
    }

    // MARK: Spin lifecycle

    private func isPinned(_ cell: GridCellDTO, bonus: Bool) -> Bool {
        bonus ? (cell.locked || cell.symbol != 0) : cell.symbol == 2
    }

    private func startSpin(_ c: Int, snap: ReelBoardSnapshot) {
        let column = columns[c]
        column.strip.removeAllActions()
        column.strip.removeAllChildren()
        column.mask.removeAllChildren()
        column.nodes = []
        column.strip.position = .zero
        column.velocity = 0
        column.spinTime = 0

        let holeSize = CGSize(width: cellW - inset * 2, height: cellH - inset * 2)
        for row in 0..<3 {
            let idx = row * 3 + c
            let cell = shownGrid.count == 9 ? shownGrid[idx] : snap.grid[idx]
            guard !isPinned(cell, bonus: snap.isBonus) else { continue }
            let hole = SKSpriteNode(color: .white, size: holeSize)
            hole.position = CGPoint(x: cellW / 2, y: rowY(row))
            column.mask.addChild(hole)
            statics[idx].isHidden = true
        }

        for k in -1...3 {
            let node = CellSymbolNode(side: symbolSide)
            node.position = CGPoint(x: cellW / 2, y: rowY(k))
            if (0..<3).contains(k), shownGrid.count == 9 {
                let cell = shownGrid[k * 3 + c]
                node.configure(symbol: cell.symbol, coins: cell.displayCoins, volcanoMult: 1, side: symbolSide)
            } else {
                randomize(node, bonus: snap.isBonus, bet: snap)
            }
            column.strip.addChild(node)
            column.nodes.append(node)
        }

        column.phase = .windup
        let windup = SKAction.moveBy(x: 0, y: cellH * 0.14, duration: 0.09)
        windup.timingMode = .easeOut
        column.strip.run(windup) { [weak column] in
            guard let column, column.phase == .windup else { return }
            column.phase = .spinning
        }
    }

    private func randomize(_ node: CellSymbolNode, bonus: Bool, bet snap: ReelBoardSnapshot) {
        let sym = ReelArt.randomFiller(bonus: bonus)
        node.configure(symbol: sym, coins: snap.bet * ReelArt.fillerMult(sym), volcanoMult: 1, side: symbolSide)
    }

    private func maxSpeed(turbo: Bool) -> CGFloat {
        cellH * (turbo ? 26 : 18)
    }

    private func stopSpin(_ c: Int, snap: ReelBoardSnapshot) {
        let column = columns[c]
        column.strip.removeAllActions()
        if column.velocity < 1 { column.velocity = maxSpeed(turbo: snap.turbo) * 0.6 }
        column.phase = .stopping

        let visibleTop = size.height + cellH * 0.5 + 1
        column.nodes.removeAll { node in
            let hidden = node.position.y + column.strip.position.y > visibleTop
            if hidden { node.removeFromParent() }
            return hidden
        }

        let topLocal = column.nodes.map { $0.position.y }.max() ?? rowY(-1)
        let topWorld = topLocal + column.strip.position.y
        var finals: [CellSymbolNode] = []
        for row in 0..<3 {
            let cell = snap.grid[row * 3 + c]
            let node = CellSymbolNode(side: symbolSide)
            node.configure(symbol: cell.symbol, coins: cell.displayCoins, volcanoMult: 1, side: symbolSide)
            node.position = CGPoint(x: cellW / 2, y: topWorld + CGFloat(3 - row) * cellH - column.strip.position.y)
            column.strip.addChild(node)
            finals.append(node)
        }
        let extra = CellSymbolNode(side: symbolSide)
        randomize(extra, bonus: snap.isBonus, bet: snap)
        extra.position = CGPoint(x: cellW / 2, y: topWorld + 4 * cellH - column.strip.position.y)
        column.strip.addChild(extra)
        column.nodes.append(contentsOf: finals + [extra])

        let distance = (topWorld + 3 * cellH) - rowY(0)
        let bounce = cellH * 0.11
        let travel = SKAction.moveBy(x: 0, y: -(distance + bounce), duration: TimeInterval(1.6 * (distance + bounce) / column.velocity))
        travel.timingMode = .easeOut
        let settle = SKAction.moveBy(x: 0, y: bounce, duration: snap.turbo ? 0.08 : 0.13)
        settle.timingMode = .easeInEaseOut
        column.strip.run(.sequence([travel, settle])) { [weak self] in
            self?.finishStop(c, animated: true)
        }
    }

    private func finishStop(_ c: Int, animated: Bool) {
        let column = columns[c]
        guard column.phase == .stopping, let snap = snapshot else { return }
        column.strip.removeAllActions()
        column.strip.removeAllChildren()
        column.mask.removeAllChildren()
        column.nodes = []
        column.phase = .idle
        column.velocity = 0

        for row in 0..<3 {
            let idx = row * 3 + c
            let cell = snap.grid[idx]
            let old = shownGrid.count == 9 ? shownGrid[idx] : nil
            if shownGrid.count == 9 { shownGrid[idx] = cell }
            let node = statics[idx]
            node.configure(symbol: cell.symbol, coins: cell.displayCoins, volcanoMult: cell.volcanoMult, side: symbolSide)
            node.isHidden = false
            if animated, cell.symbol != 0, snap.isBonus, old?.symbol == 0 {
                pop(node, scale: 1.18)
                glowBurst(at: idx, scale: 1.1)
            }
        }
    }

    // MARK: Effects

    private func pop(_ node: SKNode, scale: CGFloat) {
        node.removeAction(forKey: "pop")
        node.setScale(scale)
        let back = SKAction.scale(to: 1.0, duration: 0.22)
        back.timingMode = .easeOut
        node.run(back, withKey: "pop")
    }

    private func flip(_ node: SKNode, midway: @escaping () -> Void) {
        node.removeAction(forKey: "flip")
        let close = SKAction.scaleX(to: 0.02, duration: 0.14)
        close.timingMode = .easeIn
        let open = SKAction.scaleX(to: 1.0, duration: 0.16)
        open.timingMode = .easeOut
        node.run(.sequence([close, .run(midway), open]), withKey: "flip")
    }

    private func glowBurst(at idx: Int, scale: CGFloat) {
        let burst = SKSpriteNode(texture: ReelArt.glow)
        burst.blendMode = .add
        burst.position = center(row: idx / 3, col: idx % 3)
        burst.size = CGSize(width: symbolSide, height: symbolSide)
        burst.setScale(0.4)
        burst.alpha = 1
        fxLayer.addChild(burst)
        burst.run(.sequence([
            .group([.scale(to: 1.5 * scale, duration: 0.35), .fadeOut(withDuration: 0.35)]),
            .removeFromParent()
        ]))
    }

    private func playStrike(at idx: Int) {
        let bolt = SKSpriteNode(texture: ReelArt.glow)
        bolt.blendMode = .add
        bolt.size = CGSize(width: symbolSide * 0.5, height: symbolSide * 0.5)
        bolt.position = CGPoint(x: size.width / 2, y: size.height + cellH * 0.5)
        fxLayer.addChild(bolt)
        let fly = SKAction.move(to: center(row: idx / 3, col: idx % 3), duration: 0.24)
        fly.timingMode = .easeIn
        bolt.run(.sequence([fly, .removeFromParent()])) { [weak self] in
            guard let self else { return }
            self.glowBurst(at: idx, scale: 1.4)
            self.pop(self.statics[idx], scale: 1.25)
        }
    }

    // MARK: Frame loop

    override func update(_ currentTime: TimeInterval) {
        let dt = lastTime == 0 ? 1.0 / 60.0 : min(1.0 / 20.0, currentTime - lastTime)
        lastTime = currentTime
        guard let snap = snapshot else { return }
        let vmax = maxSpeed(turbo: snap.turbo)
        let wrap = CGFloat(5) * cellH

        for column in columns where column.phase == .spinning {
            column.spinTime += dt
            column.velocity = vmax * CGFloat(min(1.0, column.spinTime / 0.16))
            column.strip.position.y -= column.velocity * CGFloat(dt)
            let bottomLimit = -cellH * 0.5 - 1
            for node in column.nodes where node.position.y + column.strip.position.y < bottomLimit {
                node.position.y += wrap
                randomize(node, bonus: snap.isBonus, bet: snap)
            }
        }
    }
}
