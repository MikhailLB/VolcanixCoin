import SwiftUI

/// Transparent Probability Tables, Session Audit, and 1,000-Spin Rust Monte Carlo Simulator.
/// Works seamlessly in both Portrait and Landscape orientations.
struct ProbabilityView: View {
    @EnvironmentObject var app: AppState
    @State private var selectedTab = 0

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height
            let theme = app.activeTheme

            ZStack {
                VolcanicBackdropView(style: .levels, theme: theme, dimOpacity: 0.54)

                VStack(spacing: 10) {
                    ScreenHeaderBar(
                        title: app.loc.t("prob_title"),
                        balance: app.state.balance,
                        accent: theme.accentColor,
                        onBack: { app.navigate(to: .menu) }
                    )

                    HStack(spacing: 8) {
                        segButton(app.loc.t("prob_tab_tables"), idx: 0, theme: theme)
                        segButton(app.loc.t("prob_tab_stats"), idx: 1, theme: theme)
                        segButton(app.loc.t("prob_tab_sim"), idx: 2, theme: theme)
                    }
                    .padding(.horizontal, 14)

                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 12) {
                            if selectedTab == 0 {
                                tablesSection(isLandscape: isLandscape, theme: theme)
                            } else if selectedTab == 1 {
                                statsSection(isLandscape: isLandscape, theme: theme)
                            } else {
                                simulatorSection(theme: theme)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.bottom, 20)
                    }
                }
            }
        }
    }

    private func segButton(_ title: String, idx: Int, theme: CosmeticTheme) -> some View {
        Button {
            app.sound.playTap()
            withAnimation(.easeInOut(duration: 0.2)) { selectedTab = idx }
        } label: {
            Text(title)
                .font(.system(size: 11, weight: .black, design: .rounded))
                .foregroundColor(selectedTab == idx ? .black : .white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.vertical, 8)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity)
                .background(Capsule().fill(selectedTab == idx ? theme.secondaryColor : Color.white.opacity(0.12)))
        }
    }

    // MARK: - Tab 0: Full Sealed Probability Tables
    @ViewBuilder
    private func tablesSection(isLandscape: Bool, theme: CosmeticTheme) -> some View {
        if let tbl = app.probabilityTables {
            // Core Specs Summary Grid
            let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: isLandscape ? 3 : 2)
            LazyVGrid(columns: cols, spacing: 8) {
                metricCard(app.loc.t("prob_rtp_label"), String(format: "%.2f%%", tbl.theoreticalRtpPct), .green)
                metricCard(app.loc.t("prob_grid_label"), tbl.gridSize, .orange)
                metricCard(app.loc.t("prob_respins_label"), "\(tbl.respinsInitial)", .yellow)
                metricCard(app.loc.t("prob_mid_trigger"), String(format: "%.2f%%", tbl.naturalMiddleRowTriggerPct), .orange)
                metricCard(app.loc.t("prob_ultra_chance"), String(format: "%.1f%%", tbl.ultraUpgradePct), .purple)
                metricCard(
                    app.loc.t("prob_volc_bonus"),
                    String(format: "%.0f%% / %.0f%%", tbl.volcanoMultBonusPct, tbl.volcanoMultUltraPct),
                    .red
                )
            }

            // Jackpots Table
            cardBox(title: app.loc.t("prob_section_jackpots"), theme: theme) {
                ForEach(tbl.jackpots) { jp in
                    HStack {
                        Text(app.loc.t("sym_\(jp.key)_jackpot"))
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                        Spacer()
                        Text(jp.trigger == "full_grid" ? app.loc.t("prob_jp_full_grid") : app.loc.t("prob_jp_symbol"))
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.7))
                        Text("\(jp.mult)x")
                            .font(.system(size: 14, weight: .black, design: .rounded))
                            .foregroundColor(.yellow)
                            .frame(width: 56, alignment: .trailing)
                    }
                    .padding(.vertical, 3)
                }
            }

            // Symbol Drop Probabilities Matrix (Base / Bonus / Ultra)
            cardBox(title: app.loc.t("prob_section_symbols"), theme: theme) {
                HStack {
                    Text(app.loc.t("prob_col_symbol"))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(app.loc.t("prob_col_base")).frame(width: 52, alignment: .trailing)
                    Text(app.loc.t("prob_col_bonus")).frame(width: 52, alignment: .trailing)
                    Text(app.loc.t("prob_col_ultra")).frame(width: 52, alignment: .trailing)
                }
                .font(.system(size: 11, weight: .black, design: .rounded))
                .foregroundColor(.yellow)

                Divider().background(Color.white.opacity(0.2))

                ForEach(tbl.symbols) { row in
                    HStack {
                        Text(app.loc.t("sym_\(row.key)"))
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(String(format: "%.1f%%", row.basePct))
                            .frame(width: 52, alignment: .trailing)
                        Text(String(format: "%.1f%%", row.bonusPct))
                            .frame(width: 52, alignment: .trailing)
                        Text(String(format: "%.1f%%", row.ultraPct))
                            .frame(width: 52, alignment: .trailing)
                    }
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.86))
                    .monospacedDigit()
                    .padding(.vertical, 2)
                }
            }

            // Coin Value Distributions + Volcano Strikes
            cardBox(title: app.loc.t("prob_section_coins"), theme: theme) {
                HStack(alignment: .top, spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(app.loc.t("sym_gold_coin"))
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .foregroundColor(.yellow)
                        ForEach(tbl.goldCoinValues) { row in
                            HStack {
                                Text("\(row.mult)x")
                                Spacer()
                                Text(String(format: "%.1f%%", row.pct))
                            }
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.88))
                        }
                    }
                    .frame(maxWidth: .infinity)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(app.loc.t("sym_sticky_coin"))
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .foregroundColor(.orange)
                        ForEach(tbl.stickyCoinValues) { row in
                            HStack {
                                Text("\(row.mult)x")
                                Spacer()
                                Text(String(format: "%.1f%%", row.pct))
                            }
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.88))
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }

            cardBox(title: app.loc.t("prob_section_strikes"), theme: theme) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 6) {
                    ForEach(tbl.volcanoStrikes) { row in
                        HStack {
                            Text("\(row.strikes)🔥")
                            Spacer()
                            Text(String(format: "%.1f%%", row.pct))
                        }
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.08)))
                    }
                }
            }
        }
    }

    // MARK: - Tab 1: Live Session Audit
    private func statsSection(isLandscape: Bool, theme: CosmeticTheme) -> some View {
        let s = app.state.stats
        let cols = Array(repeating: GridItem(.flexible(), spacing: 10), count: isLandscape ? 4 : 2)
        return LazyVGrid(columns: cols, spacing: 10) {
            metricCard(app.loc.t("stats_spins"), "\(s.totalSpins)", .white)
            metricCard(app.loc.t("stats_wagered"), CoinFormatter.format(s.totalWagered), .orange)
            metricCard(app.loc.t("stats_won"), CoinFormatter.format(s.totalWon), .yellow)
            metricCard(app.loc.t("stats_actual_rtp"), String(format: "%.2f%%", s.actualRtpPct), .green)
            metricCard(app.loc.t("stats_bonuses"), "\(s.bonusesTriggered) / \(s.ultraBonusesTriggered)", .purple)
            metricCard(app.loc.t("stats_grands"), "\(s.grandJackpotsWon)", .yellow)
            metricCard(app.loc.t("stats_best_win"), "\(CoinFormatter.format(s.biggestWinCoins)) (\(s.biggestWinMult)x)", .orange)
            metricCard(app.loc.t("stats_refills"), "\(s.refillsClaimed)", .green)
        }
    }

    // MARK: - Tab 2: Educational 1,000-Spin Rust Monte Carlo Simulator
    private func simulatorSection(theme: CosmeticTheme) -> some View {
        VStack(spacing: 12) {
            cardBox(title: app.loc.t("prob_tab_sim"), theme: theme) {
                Text(app.loc.t("sim_desc"))
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.88))

                VolcanicPillButton(
                    title: app.isSimulatingMonteCarlo ? app.loc.t("sim_running") : app.loc.t("sim_run_btn"),
                    iconName: "cpu.fill",
                    accent: theme.accentColor,
                    isPrimary: true,
                    isDisabled: app.isSimulatingMonteCarlo
                ) {
                    app.runMonteCarloSimulation(spins: 1000)
                }
            }

            if let res = app.monteCarloResult {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    metricCard(app.loc.t("sim_result_rtp"), String(format: "%.2f%%", res.empiricalRtpPct), res.empiricalRtpPct >= 100 ? .green : .orange)
                    metricCard(app.loc.t("stats_spins"), "\(res.spins) (bet \(CoinFormatter.format(res.bet)))", .white)
                    metricCard(app.loc.t("stats_wagered"), CoinFormatter.format(res.totalWagered), .orange)
                    metricCard(app.loc.t("stats_won"), CoinFormatter.format(res.totalWon), .yellow)
                    metricCard(app.loc.t("stats_bonuses"), "\(res.bonusesTriggered) / \(res.ultraBonusesTriggered)", .purple)
                    metricCard(app.loc.t("stats_grands"), "\(res.grandJackpotsWon)", .yellow)
                    metricCard(app.loc.t("stats_best_win"), "\(CoinFormatter.format(res.biggestWinCoins)) (\(res.biggestWinMult)x)", .green)
                }
            }
        }
    }

    private func metricCard(_ label: String, _ value: String, _ accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.72))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(value)
                .font(.system(size: 16, weight: .black, design: .rounded))
                .foregroundColor(accent)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(red: 0.14, green: 0.05, blue: 0.04).opacity(0.92)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(accent.opacity(0.45), lineWidth: 1.2))
    }

    private func cardBox<Content: View>(title: String, theme: CosmeticTheme, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 14, weight: .black, design: .rounded))
                .foregroundColor(theme.secondaryColor)
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color(red: 0.13, green: 0.04, blue: 0.04).opacity(0.92)))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(theme.accentColor.opacity(0.55), lineWidth: 1.3))
    }
}
