import SwiftUI

/// Simple, clean Volcanic Main Menu supporting both Portrait and Landscape orientations.
struct MainMenuView: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height
            let theme = app.activeTheme

            ZStack {
                VolcanicBackdropView(style: .menu, theme: theme, dimOpacity: 0.32)

                VStack(spacing: 0) {
                    // Top status strip: Player Rank + Balance
                    HStack(spacing: 10) {
                        rankPill(theme: theme)
                        Spacer()
                        CoinBalanceBadge(
                            balance: app.state.balance,
                            accent: theme.accentColor,
                            onPlusTap: { app.navigate(to: .shop) }
                        )
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)

                    Spacer(minLength: 8)

                    if isLandscape {
                        HStack(spacing: 28) {
                            VStack(spacing: 8) {
                                Image("game_logo")
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxWidth: geo.size.width * 0.36, maxHeight: geo.size.height * 0.56)
                                    .shadow(color: theme.accentColor.opacity(0.8), radius: 16)

                                Text(app.loc.t("menu_virtual_only"))
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundColor(.white.opacity(0.75))
                            }

                            menuButtonsStack(theme: theme, compact: true)
                                .frame(maxWidth: min(360, geo.size.width * 0.46))
                        }
                        .padding(.horizontal, 24)
                    } else {
                        VStack(spacing: 22) {
                            Image("game_logo")
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: min(300, geo.size.width * 0.74))
                                .shadow(color: theme.accentColor.opacity(0.8), radius: 16)

                            menuButtonsStack(theme: theme, compact: false)
                                .frame(maxWidth: min(340, geo.size.width * 0.84))
                        }
                    }

                    Spacer(minLength: 8)

                    if !isLandscape {
                        Text(app.loc.t("menu_virtual_only"))
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.72))
                            .padding(.bottom, 10)
                    }
                }
            }
        }
    }

    private func rankPill(theme: CosmeticTheme) -> some View {
        let xpSpan = max(1, app.state.nextRankXp - app.state.currRankXp)
        let xpInRank = app.state.xp >= app.state.currRankXp ? (app.state.xp - app.state.currRankXp) : 0
        let frac = app.state.playerRank >= app.state.maxRank ? 1.0 : min(1.0, Double(xpInRank) / Double(xpSpan))

        return HStack(spacing: 8) {
            Image("sym_volcano")
                .resizable()
                .scaledToFit()
                .frame(width: 22, height: 22)

            VStack(alignment: .leading, spacing: 3) {
                Text(app.loc.tf("menu_rank_format", app.state.playerRank, app.state.maxRank))
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundColor(.white)

                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.18)).frame(width: 78, height: 5)
                    Capsule().fill(theme.secondaryColor).frame(width: max(6, 78 * frac), height: 5)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule().fill(Color(red: 0.14, green: 0.05, blue: 0.04).opacity(0.92)))
        .overlay(Capsule().stroke(theme.accentColor.opacity(0.85), lineWidth: 1.4))
    }

    private func menuButtonsStack(theme: CosmeticTheme, compact: Bool) -> some View {
        VStack(spacing: compact ? 10 : 12) {
            // Primary Play button -> 20 Levels Map
            VolcanicPillButton(
                title: app.loc.t("menu_play_levels"),
                iconName: "play.fill",
                accent: theme.accentColor,
                isPrimary: true
            ) {
                app.navigate(to: .levels)
            }

            // Direct Free Volcano Slot
            VolcanicPillButton(
                title: app.loc.t("menu_free_play"),
                iconName: "flame.fill",
                accent: theme.secondaryColor,
                isPrimary: false
            ) {
                app.startLevel(0)
            }

            // Secondary row: Shop + Probability Tables + Settings
            HStack(spacing: 10) {
                VolcanicPillButton(
                    title: app.loc.t("menu_shop"),
                    iconName: "bag.fill",
                    accent: .yellow
                ) {
                    app.navigate(to: .shop)
                }

                VolcanicPillButton(
                    title: app.loc.t("menu_odds"),
                    iconName: "chart.bar.fill",
                    accent: .orange
                ) {
                    app.navigate(to: .probabilities)
                }
            }

            VolcanicPillButton(
                title: app.loc.t("menu_settings"),
                iconName: "gearshape.fill",
                accent: theme.accentColor.opacity(0.85)
            ) {
                app.navigate(to: .settings)
            }
        }
    }
}
