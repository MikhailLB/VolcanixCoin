import SwiftUI

/// Virtual-Coin-Only Shop: 4 Upgrade Tracks (20 Levels each) + 6 Volcanic Cosmetic Themes + Free Coin Vault.
/// Supports both Portrait and Landscape orientations.
struct ShopView: View {
    @EnvironmentObject var app: AppState
    @State private var selectedTab = 0

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height
            let theme = app.activeTheme

            ZStack {
                VolcanicBackdropView(style: .levels, theme: theme, dimOpacity: 0.48)

                VStack(spacing: 10) {
                    ScreenHeaderBar(
                        title: app.loc.t("shop_title"),
                        balance: app.state.balance,
                        accent: theme.accentColor,
                        onBack: { app.navigate(to: .menu) },
                        onRefill: { app.claimFreeRefill() }
                    )

                    Text(app.loc.t("shop_subtitle"))
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.78))

                    // Tab picker
                    HStack(spacing: 10) {
                        tabButton(title: app.loc.t("shop_tab_upgrades"), idx: 0, theme: theme)
                        tabButton(title: app.loc.t("shop_tab_themes"), idx: 1, theme: theme)
                    }
                    .padding(.horizontal, 16)

                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 12) {
                            // Free Virtual Coin Refill Vault (anti-addiction simulator core feature)
                            freeVaultCard(theme: theme)

                            if selectedTab == 0 {
                                let cols = Array(
                                    repeating: GridItem(.flexible(), spacing: 12),
                                    count: isLandscape ? 2 : 1
                                )
                                LazyVGrid(columns: cols, spacing: 12) {
                                    ForEach(app.state.upgrades) { track in
                                        upgradeCard(track, theme: theme)
                                    }
                                }
                            } else {
                                let cols = Array(
                                    repeating: GridItem(.flexible(), spacing: 12),
                                    count: isLandscape ? 3 : 2
                                )
                                LazyVGrid(columns: cols, spacing: 12) {
                                    ForEach(app.state.cosmetics) { cos in
                                        cosmeticCard(cos)
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 18)
                    }
                }
            }
        }
    }

    private func tabButton(title: String, idx: Int, theme: CosmeticTheme) -> some View {
        Button {
            app.sound.playTap()
            withAnimation(.easeInOut(duration: 0.2)) { selectedTab = idx }
        } label: {
            Text(title)
                .font(.system(size: 13, weight: .black, design: .rounded))
                .foregroundColor(selectedTab == idx ? .black : .white)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity)
                .background(
                    Capsule().fill(selectedTab == idx ? theme.secondaryColor : Color.white.opacity(0.12))
                )
        }
    }

    private func freeVaultCard(theme: CosmeticTheme) -> some View {
        HStack(spacing: 12) {
            Image("coin_stack_large")
                .resizable()
                .scaledToFit()
                .frame(width: 52, height: 52)

            VStack(alignment: .leading, spacing: 3) {
                Text(app.loc.t("shop_vault_title"))
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .foregroundColor(.yellow)
                Text(app.loc.t("shop_vault_desc"))
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.84))
            }

            Spacer(minLength: 4)

            Button {
                app.claimFreeRefill()
            } label: {
                Text(app.loc.tf("shop_vault_claim", CoinFormatter.format(app.state.refillAmount)))
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .foregroundColor(.black)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(Color.green))
            }
            .buttonStyle(VolcanicPressStyle())
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color(red: 0.08, green: 0.22, blue: 0.12).opacity(0.85)))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.green.opacity(0.8), lineWidth: 1.5))
    }

    private func upgradeCard(_ track: UpgradeTrackDTO, theme: CosmeticTheme) -> some View {
        let icons = ["sym_volcano", "coin_stack_med", "sym_compass", "sym_lantern"]
        let iconName = icons[track.id % icons.count]
        let isMaxed = track.tier >= track.maxTier
        let canAfford = !isMaxed && app.state.balance >= track.nextCost
        let frac = Double(track.tier) / Double(max(1, track.maxTier))

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(iconName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 44, height: 44)

                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(app.loc.t("upgrade_\(track.id)_name"))
                            .font(.system(size: 15, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                        Spacer()
                        Text(app.loc.tf("shop_tier_format", track.tier, track.maxTier))
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .foregroundColor(.yellow)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.white.opacity(0.12)))
                    }

                    Text(app.loc.t("upgrade_\(track.id)_desc"))
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.8))
                }
            }

            // 20-Level Progress Bar
            GeometryReader { barGeo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.black.opacity(0.55))
                    Capsule()
                        .fill(LinearGradient(colors: [theme.accentColor, .yellow], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(6, barGeo.size.width * frac))
                }
            }
            .frame(height: 8)

            HStack {
                Spacer()
                if isMaxed {
                    Text(app.loc.t("shop_maxed"))
                        .font(.system(size: 12, weight: .black, design: .rounded))
                        .foregroundColor(.green)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(Color.green.opacity(0.18)))
                } else {
                    Button {
                        app.buyUpgrade(trackId: track.id)
                    } label: {
                        HStack(spacing: 6) {
                            Image("coin_single")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 16, height: 16)
                            Text("\(app.loc.t("shop_buy_btn")) • \(CoinFormatter.format(track.nextCost))")
                                .font(.system(size: 12, weight: .black, design: .rounded))
                                .foregroundColor(.black)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(canAfford ? Color.yellow : Color.gray.opacity(0.5)))
                    }
                    .disabled(!canAfford)
                    .buttonStyle(VolcanicPressStyle())
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color(red: 0.14, green: 0.05, blue: 0.04).opacity(0.92)))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(theme.accentColor.opacity(0.65), lineWidth: 1.4))
    }

    private func cosmeticCard(_ cos: CosmeticDTO) -> some View {
        let preview = CosmeticTheme(rawValue: cos.id) ?? .classicMagma
        let canAfford = cos.owned || app.state.balance >= cos.cost

        return VStack(spacing: 10) {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [preview.accentColor, preview.secondaryColor],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 54, height: 54)
                .overlay(
                    Image("sym_volcano")
                        .resizable()
                        .scaledToFit()
                        .padding(10)
                )
                .overlay(Circle().stroke(Color.white.opacity(0.7), lineWidth: 2))
                .shadow(color: preview.accentColor.opacity(0.7), radius: 8)

            Text(app.loc.t(preview.localizationKey))
                .font(.system(size: 13, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)

            Button {
                app.buyOrSelectCosmetic(cos)
            } label: {
                Text(
                    cos.selected
                    ? app.loc.t("shop_equipped")
                    : (cos.owned ? app.loc.t("shop_equip") : "\(app.loc.t("shop_unlock")) • \(CoinFormatter.format(cos.cost))")
                )
                .font(.system(size: 11, weight: .black, design: .rounded))
                .foregroundColor(cos.selected ? .green : .black)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity)
                .background(
                    Capsule().fill(
                        cos.selected
                        ? Color.green.opacity(0.22)
                        : (cos.owned ? preview.secondaryColor : (canAfford ? Color.yellow : Color.gray.opacity(0.5)))
                    )
                )
            }
            .disabled(cos.selected || !canAfford)
            .buttonStyle(VolcanicPressStyle())
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color(red: 0.14, green: 0.05, blue: 0.04).opacity(0.92)))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(cos.selected ? preview.secondaryColor : preview.accentColor.opacity(0.55), lineWidth: cos.selected ? 2.4 : 1.3)
        )
    }
}
