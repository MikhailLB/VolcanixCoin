import SwiftUI

/// 3x3 Coin Volcano board: SpriteKit reels plus static SwiftUI chrome (frame, respins, total win).
struct VolcanoReelBoardView: View {
    let grid: [GridCellDTO]
    let bet: UInt64
    let isBonusMode: Bool
    let respinsLeft: Int
    let columnSpinning: [Bool]
    let anticipateCol2: Bool
    let turbo: Bool
    let activeStrikes: [Int]
    let revealingMysteryCells: Set<Int>
    let showTotalWinBanner: UInt64?
    let totalWinTitle: String
    let boardWidth: CGFloat
    let boardHeight: CGFloat

    private static let frameGradient = LinearGradient(
        colors: [
            Color(red: 1.0, green: 0.94, blue: 0.45),
            Color(red: 0.98, green: 0.66, blue: 0.06),
            Color(red: 0.80, green: 0.42, blue: 0.02),
            Color(red: 1.0, green: 0.92, blue: 0.42)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    var body: some View {
        ZStack {
            VolcanoReelSpriteBoard(snapshot: ReelBoardSnapshot(
                grid: grid,
                bet: bet,
                isBonus: isBonusMode,
                columnSpinning: columnSpinning,
                anticipateCol2: anticipateCol2,
                strikes: activeStrikes,
                revealing: revealingMysteryCells,
                turbo: turbo
            ))
            .frame(width: boardWidth, height: boardHeight)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Self.frameGradient, lineWidth: 4)
                .frame(width: boardWidth + 4, height: boardHeight + 4)
                .allowsHitTesting(false)

            if isBonusMode {
                respinsIndicator
                    .frame(width: boardWidth, height: boardHeight, alignment: .bottom)
                    .offset(y: 14)
                    .allowsHitTesting(false)
            }

            if let winAmt = showTotalWinBanner, winAmt > 0 {
                totalWinBanner(winAmt)
                    .frame(width: boardWidth, height: boardHeight)
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
        .frame(width: boardWidth, height: boardHeight)
    }

    private var respinsIndicator: some View {
        HStack(spacing: 3) {
            ForEach(1...3, id: \.self) { step in
                let filled = step <= respinsLeft
                Text(filled ? "\(step)" : "")
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundColor(Color(red: 0.32, green: 0.06, blue: 0.01))
                    .frame(width: 34, height: 22)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(filled ? Color.orange : Color(red: 0.2, green: 0.02, blue: 0.02))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .stroke(Color.yellow.opacity(0.9), lineWidth: 1.3)
                    )
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.75)))
    }

    private func totalWinBanner(_ amount: UInt64) -> some View {
        VStack(spacing: 2) {
            Text(totalWinTitle)
                .font(.system(size: 14, weight: .black, design: .rounded))
                .foregroundColor(.yellow)
            EmbossedText(
                text: CoinFormatter.format(amount),
                fontSize: 30,
                fill: LinearGradient(colors: [.white, .yellow], startPoint: .top, endPoint: .bottom),
                outlineColor: Color(red: 0.45, green: 0.04, blue: 0.0)
            )
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 10)
        .frame(maxWidth: min(boardWidth * 0.78, 240))
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(LinearGradient(
                    colors: [Color(red: 0.72, green: 0.06, blue: 0.06), Color(red: 0.96, green: 0.22, blue: 0.04), Color(red: 0.72, green: 0.06, blue: 0.06)],
                    startPoint: .leading,
                    endPoint: .trailing
                ))
        )
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.yellow, lineWidth: 2.5))
    }
}

/// Slot-style outlined headline text (single text layer + two tight shadows).
struct EmbossedText: View {
    let text: String
    let fontSize: CGFloat
    let fill: LinearGradient
    let outlineColor: Color
    var outlineWidth: CGFloat = 1.4

    var body: some View {
        Text(text)
            .font(.system(size: fontSize, weight: .black, design: .rounded))
            .foregroundStyle(fill)
            .lineLimit(1)
            .minimumScaleFactor(0.55)
            .shadow(color: outlineColor, radius: 0, x: outlineWidth, y: outlineWidth)
            .shadow(color: outlineColor, radius: outlineWidth * 0.8)
    }
}
