import SwiftUI

/// 20-Level Volcanic Expedition selector using sliced golden/locked level sprites.
/// Supports both Portrait (4 columns) and Landscape (5 columns).
struct LevelSelectView: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height
            let theme = app.activeTheme
            let cols = Array(
                repeating: GridItem(.flexible(), spacing: isLandscape ? 10 : 12),
                count: isLandscape ? 5 : 4
            )

            ZStack {
                VolcanicBackdropView(style: .levels, theme: theme, dimOpacity: 0.42)

                VStack(spacing: 8) {
                    ScreenHeaderBar(
                        title: app.loc.t("levels_title"),
                        balance: app.state.balance,
                        accent: theme.accentColor,
                        onBack: { app.navigate(to: .menu) },
                        onRefill: { app.claimFreeRefill() }
                    )

                    Text(app.loc.t("levels_subtitle"))
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.82))

                    ScrollView(showsIndicators: false) {
                        LazyVGrid(columns: cols, spacing: isLandscape ? 10 : 12) {
                            ForEach(app.state.levels) { lvl in
                                levelTile(lvl, theme: theme, isLandscape: isLandscape)
                            }
                        }
                        .padding(.horizontal, isLandscape ? 22 : 14)
                        .padding(.vertical, 8)
                    }
                }
            }
        }
    }

    private func levelTile(_ lvl: CampaignLevelDTO, theme: CosmeticTheme, isLandscape: Bool) -> some View {
        Button {
            if lvl.unlocked {
                app.startLevel(lvl.level)
            } else {
                app.sound.playLoss()
            }
        } label: {
            VStack(spacing: 4) {
                ZStack(alignment: .topTrailing) {
                    Image(lvl.unlocked ? "lvl_open_\(lvl.level)" : "lvl_lock_\(lvl.level)")
                        .resizable()
                        .scaledToFit()
                        .frame(height: isLandscape ? 64 : 74)
                        .shadow(color: lvl.unlocked ? theme.accentColor.opacity(0.5) : .clear, radius: 6)

                    if lvl.completed {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 16, weight: .black))
                            .foregroundColor(.green)
                            .background(Circle().fill(Color.black))
                            .offset(x: 4, y: -4)
                    }
                }

                Text(app.loc.tf("levels_goal_format", CoinFormatter.format(lvl.goalCoins)))
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundColor(lvl.unlocked ? Color(red: 1.0, green: 0.92, blue: 0.55) : .white.opacity(0.45))
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)

                Text(app.loc.tf("levels_spins_format", lvl.spinBudget))
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(lvl.unlocked ? 0.78 : 0.38))
                    .lineLimit(1)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(red: 0.14, green: 0.05, blue: 0.04).opacity(lvl.unlocked ? 0.88 : 0.65))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(
                        lvl.completed ? Color.green.opacity(0.85) : (lvl.unlocked ? theme.accentColor.opacity(0.75) : Color.white.opacity(0.15)),
                        lineWidth: 1.4
                    )
            )
        }
        .buttonStyle(VolcanicPressStyle())
    }
}
