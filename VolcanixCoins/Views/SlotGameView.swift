import SwiftUI

/// Authentic 1-to-1 Coin Volcano Slot Screen (Portrait & Landscape).
/// - Royal purple volcanic stage in Base Game -> transforms to blazing crimson lava in Bonus / Ultra Bonus.
/// - GRAND (Gold) | MAJOR (Purple) | MINOR (Blue) | MINI (Green) tabs welded directly onto the top rim of the 3x3 golden frame.
/// - Erupting Volcano + Logo + Buy Bonus (green) & Ultra Bonus (purple) buttons.
/// - Smooth 60fps clipped vertical reel scroll with staggered stops & Col 3 fire anticipation.
/// - Circular Spin / Respins counter button + Turbo + Auto + rock-solid dark casino bottom bar (zero jitter).
struct SlotGameView: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height

            ZStack {
                // 1-to-1 Coin Volcano Atmospheric Stage (Purple in Base -> Blazing Red in Bonus/Ultra!)
                coinVolcanoStageBackground(isBonus: app.state.isBonusActive, isLandscape: isLandscape)

                VStack(spacing: 0) {
                    // Compact Top Navigation & Campaign Level Progress Strip (fixed height -> zero jitter)
                    topCompactStrip(isLandscape: isLandscape)

                    if isLandscape {
                        landscapePlayfield(geo: geo)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        portraitPlayfield(geo: geo)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }

                    // Classic 3 Oaks Dark Bottom Casino Bar (Balance | Win | - Bet + | Sound | Menu)
                    bottomCasinoBar(isLandscape: isLandscape)
                }

                // Bonus / Ultra Bonus Intro Splash ("TAP ANYWHERE TO START!" - exact Frame 5!)
                if app.bonusIntroSplash {
                    bonusIntroOverlay(isUltra: app.bonusIntroIsUltra, isLandscape: isLandscape)
                        .transition(.opacity)
                }

                // Campaign Level Complete / Level Lost Overlay
                if app.state.activeLevel > 0 && (app.state.levelStatus == "won" || app.state.levelStatus == "lost") {
                    levelResultOverlay(won: app.state.levelStatus == "won", isLandscape: isLandscape)
                        .transition(.opacity)
                }
            }
        }
        .sheet(isPresented: $app.showPaytableSheet) {
            rulesSheet
        }
    }

    // MARK: - 1-to-1 Coin Volcano Stage Backdrop (Purple -> Red Lava)
    private func coinVolcanoStageBackground(isBonus: Bool, isLandscape: Bool) -> some View {
        let suffix = isLandscape ? "h" : "v"
        // Overlays keep the fill-scaled art from influencing the layout size.
        return Color(red: 0.2, green: 0.03, blue: 0.36)
            .overlay(Image("vc_bg_purple_\(suffix)").resizable().scaledToFill())
            .overlay(Image("vc_bg_red_\(suffix)").resizable().scaledToFill().opacity(isBonus ? 1 : 0))
            .clipped()
            .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.45), value: isBonus)
    }

    // MARK: - Fixed-Height Top Navigation Strip (Zero Vertical Jumping)
    private func topCompactStrip(isLandscape: Bool) -> some View {
        HStack(spacing: 8) {
            Button {
                app.navigate(to: app.state.activeLevel > 0 ? .levels : .menu)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .black))
                    Text(app.state.activeLevel > 0 ? app.loc.tf("game_level_tag", app.state.activeLevel) : app.loc.t("game_free_tag"))
                        .font(.system(size: 11, weight: .black, design: .rounded))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.black.opacity(0.45)))
                .overlay(Capsule().stroke(Color.yellow.opacity(0.55), lineWidth: 1))
            }

            if app.state.activeLevel > 0 {
                // Fixed-width compact Campaign Goal pill
                let frac = app.state.levelGoal > 0 ? min(1.0, Double(app.state.levelEarned) / Double(app.state.levelGoal)) : 0
                HStack(spacing: 6) {
                    Text("\(app.loc.t("game_goal_label")): \(CoinFormatter.format(app.state.levelEarned))/\(CoinFormatter.format(app.state.levelGoal))")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundColor(.yellow)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)

                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.black.opacity(0.5)).frame(width: isLandscape ? 70 : 48, height: 6)
                        Capsule().fill(Color.green).frame(width: max(4, (isLandscape ? 70 : 48) * frac), height: 6)
                    }

                    Text("\(app.state.levelSpinsLeft)")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundColor(app.state.levelSpinsLeft <= 5 ? .red : .white)
                        .monospacedDigit()
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.black.opacity(0.55)))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.black.opacity(0.35)))
            } else {
                Spacer(minLength: 0)
            }

            Spacer(minLength: 0)

            // Free Virtual Coins Refill pill (always present so layout NEVER shifts!)
            Button {
                app.claimFreeRefill()
            } label: {
                HStack(spacing: 4) {
                    Image("coin_single")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 14, height: 14)
                    Text(app.loc.t("game_refill_btn"))
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundColor(.black)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.green))
            }
            .buttonStyle(VolcanicPressStyle())
        }
        .padding(.horizontal, 12)
        .frame(height: 36)
    }

    // MARK: - Landscape 1-to-1 Coin Volcano Playfield (Volcano Left | Jackpots+Grid Center | Spin Right)
    private func landscapePlayfield(geo: GeometryProxy) -> some View {
        let availH = max(180, geo.size.height - 92)
        let jpTabH: CGFloat = 38
        let boardSide = min(availH - jpTabH - 18, geo.size.width * 0.47)
        let boardW = boardSide * 1.12
        let boardH = boardSide

        return HStack(spacing: 14) {
            // LEFT: Erupting Volcano + Logo + Meter + Green BUY BONUS / Purple ULTRA BONUS
            VStack(spacing: 6) {
                volcanoEmblem(size: min(115, availH * 0.42))
                volcanoMeterMini(width: 136)
                buyBonusStack(width: 138, compact: true)
            }
            .frame(width: min(168, geo.size.width * 0.22))

            // CENTER: Jackpot Tabs welded to top of 3x3 Golden Reel Frame
            VStack(spacing: 0) {
                jackpotTopTabs(width: boardW, height: jpTabH)
                reelBoard(width: boardW, height: boardH)
            }

            // RIGHT: Circular Spin / Respins Button + Turbo (>>) + Auto (A)
            VStack(spacing: 12) {
                circularSpinButton(diameter: min(92, availH * 0.34))
                HStack(spacing: 10) {
                    turboToggleButton(size: 40)
                    autoToggleButton(size: 40)
                }
            }
            .frame(width: min(132, geo.size.width * 0.18))
        }
        .padding(.horizontal, 12)
    }

    // MARK: - Portrait 1-to-1 Coin Volcano Playfield
    private func portraitPlayfield(geo: GeometryProxy) -> some View {
        let availH = max(360, geo.size.height - 102)
        let boardW = min(geo.size.width - 24, availH * 0.56)
        let boardH = boardW * 0.92
        let jpTabH: CGFloat = 40

        return VStack(spacing: 8) {
            // Top Stage: Volcano Emblem + Buy Bonus (Left) + Ultra Bonus (Right)
            HStack(alignment: .bottom, spacing: 8) {
                buyBonusPill(
                    title: app.loc.t("game_buy_bonus"),
                    price: app.state.buyBonusCost,
                    colors: [Color(red: 0.14, green: 0.72, blue: 0.18), Color(red: 0.04, green: 0.42, blue: 0.08)],
                    isUltra: false
                )
                .frame(maxWidth: 112)

                VStack(spacing: 2) {
                    volcanoEmblem(size: min(92, availH * 0.17))
                    volcanoMeterMini(width: 112)
                }

                buyBonusPill(
                    title: app.loc.t("game_buy_ultra"),
                    price: app.state.buyUltraCost,
                    colors: [Color(red: 0.76, green: 0.12, blue: 0.88), Color(red: 0.42, green: 0.04, blue: 0.54)],
                    isUltra: true
                )
                .frame(maxWidth: 112)
            }
            .padding(.horizontal, 12)

            // Center: 4 Jackpot Tabs welded to 3x3 Coin Volcano Reel Grid
            VStack(spacing: 0) {
                jackpotTopTabs(width: boardW, height: jpTabH)
                reelBoard(width: boardW, height: boardH)
            }

            // Bottom Action Controls: Turbo (>>) | BIG Circular Spin / Respins | Auto (A)
            HStack(spacing: 24) {
                turboToggleButton(size: 48)
                circularSpinButton(diameter: min(86, availH * 0.15))
                autoToggleButton(size: 48)
            }
            .padding(.top, 8)
        }
        .padding(.vertical, 4)
    }

    private func reelBoard(width: CGFloat, height: CGFloat) -> some View {
        VolcanoReelBoardView(
            grid: app.displayedGrid,
            bet: app.state.bet,
            isBonusMode: app.state.isBonusActive,
            respinsLeft: app.state.respinsLeft,
            columnSpinning: app.columnSpinning,
            anticipateCol2: app.anticipateCol2,
            turbo: app.turboSpinEnabled,
            activeStrikes: app.activeStrikes,
            revealingMysteryCells: app.revealingMysteryCells,
            showTotalWinBanner: app.showTotalWinBanner,
            totalWinTitle: app.loc.t("game_total_win"),
            boardWidth: width,
            boardHeight: height
        )
    }

    // MARK: - 4 Jackpot Tabs Welded to Top Rim (Exact Order: GRAND | MAJOR | MINOR | MINI)
    private func jackpotTopTabs(width: CGFloat, height: CGFloat) -> some View {
        let jp = app.state.jackpots
        let grandW = width * 0.295
        let otherW = (width - grandW - 9) / 3.0

        return HStack(alignment: .bottom, spacing: 3) {
            jackpotTab(
                title: "GRAND",
                value: jp.grand,
                width: grandW,
                height: height,
                bgColors: [Color(red: 1.0, green: 0.88, blue: 0.18), Color(red: 0.96, green: 0.56, blue: 0.02)],
                titleColor: Color(red: 0.62, green: 0.04, blue: 0.02),
                valueColor: Color(red: 0.68, green: 0.04, blue: 0.02),
                isGrand: true
            )
            jackpotTab(
                title: "MAJOR",
                value: jp.major,
                width: otherW,
                height: height * 0.88,
                bgColors: [Color(red: 0.82, green: 0.10, blue: 0.74), Color(red: 0.52, green: 0.04, blue: 0.48)],
                titleColor: Color(red: 0.45, green: 0.02, blue: 0.38),
                valueColor: .white,
                isGrand: false
            )
            jackpotTab(
                title: "MINOR",
                value: jp.minor,
                width: otherW,
                height: height * 0.88,
                bgColors: [Color(red: 0.12, green: 0.48, blue: 0.98), Color(red: 0.04, green: 0.22, blue: 0.76)],
                titleColor: Color(red: 0.04, green: 0.18, blue: 0.56),
                valueColor: .white,
                isGrand: false
            )
            jackpotTab(
                title: "MINI",
                value: jp.mini,
                width: otherW,
                height: height * 0.88,
                bgColors: [Color(red: 0.10, green: 0.68, blue: 0.18), Color(red: 0.04, green: 0.42, blue: 0.08)],
                titleColor: Color(red: 0.04, green: 0.34, blue: 0.06),
                valueColor: .white,
                isGrand: false
            )
        }
        .frame(width: width, height: height, alignment: .bottom)
    }

    private func jackpotTab(
        title: String,
        value: UInt64,
        width: CGFloat,
        height: CGFloat,
        bgColors: [Color],
        titleColor: Color,
        valueColor: Color,
        isGrand: Bool
    ) -> some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.system(size: isGrand ? 11 : 9.5, weight: .black, design: .rounded))
                .foregroundColor(titleColor)
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                .background(
                    Capsule().fill(
                        LinearGradient(colors: [.yellow, Color(red: 1.0, green: 0.78, blue: 0.14)], startPoint: .top, endPoint: .bottom)
                    )
                )
                .offset(y: -2)

            Text(CoinFormatter.format(value))
                .font(.system(size: isGrand ? 14 : 11.5, weight: .black, design: .rounded))
                .foregroundColor(valueColor)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .padding(.bottom, 2)
        }
        .frame(width: width, height: height)
        .background(
            TopRoundedTabShape(radius: 9)
                .fill(LinearGradient(colors: bgColors, startPoint: .top, endPoint: .bottom))
        )
        .overlay(
            TopRoundedTabShape(radius: 9)
                .stroke(Color.yellow.opacity(0.95), lineWidth: isGrand ? 2.0 : 1.4)
        )
    }

    // MARK: - Erupting Volcano + Logo + Meter
    private func volcanoEmblem(size: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            Image("vc_volcano")
                .resizable()
                .scaledToFit()
                .frame(height: size * 1.05)
                .brightness(app.volcanoGlowActive ? 0.12 : 0)
                .scaleEffect(app.volcanoGlowActive ? 1.06 : 1.0, anchor: .bottom)
                .animation(.easeOut(duration: 0.2), value: app.volcanoGlowActive)

            Image("game_logo")
                .resizable()
                .scaledToFit()
                .frame(height: size * 0.54)
                .offset(y: 6)
        }
        .frame(height: size)
    }

    private func volcanoMeterMini(width: CGFloat) -> some View {
        let frac = Double(app.state.volcanoMeter) / Double(max(1, app.state.volcanoMeterMax))
        return VStack(spacing: 2) {
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.black.opacity(0.6))
                    .frame(width: width, height: 8)
                Capsule()
                    .fill(LinearGradient(colors: [.red, .orange, .yellow], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(8, width * min(1.0, frac)), height: 8)
            }
            .overlay(Capsule().stroke(Color.yellow.opacity(0.75), lineWidth: 1))

            Text("\(app.loc.t("game_volcano_meter")) \(app.state.volcanoMeter)/\(app.state.volcanoMeterMax)")
                .font(.system(size: 8.5, weight: .black, design: .rounded))
                .foregroundColor(.white.opacity(0.88))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    // MARK: - Green BUY BONUS & Purple ULTRA BONUS Buttons
    private func buyBonusStack(width: CGFloat, compact: Bool) -> some View {
        VStack(spacing: 6) {
            buyBonusPill(
                title: app.loc.t("game_buy_bonus"),
                price: app.state.buyBonusCost,
                colors: [Color(red: 0.14, green: 0.72, blue: 0.18), Color(red: 0.04, green: 0.42, blue: 0.08)],
                isUltra: false
            )
            buyBonusPill(
                title: app.loc.t("game_buy_ultra"),
                price: app.state.buyUltraCost,
                colors: [Color(red: 0.76, green: 0.12, blue: 0.88), Color(red: 0.42, green: 0.04, blue: 0.54)],
                isUltra: true
            )
        }
        .frame(width: width)
    }

    private func buyBonusPill(title: String, price: UInt64, colors: [Color], isUltra: Bool) -> some View {
        let disabled = app.isSpinning || app.state.isBonusActive || app.bonusIntroSplash
            || (app.state.activeLevel > 0 && app.state.levelStatus != "playing")
            || app.state.balance < price
        return Button {
            app.buyBonus(isUltra: isUltra)
        } label: {
            VStack(spacing: 1) {
                Text(title)
                    .font(.system(size: 10.5, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                Text(CoinFormatter.format(price))
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .foregroundColor(.yellow)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Color.yellow.opacity(0.9), lineWidth: 1.5)
            )
            .shadow(color: colors[0].opacity(0.45), radius: 6)
            .opacity(disabled ? 0.42 : 1.0)
        }
        .disabled(disabled)
        .buttonStyle(VolcanicPressStyle())
    }

    // MARK: - Circular 3 Oaks Spin / Respins Button + Turbo + Auto
    private func circularSpinButton(diameter: CGFloat) -> some View {
        let levelEnded = app.state.activeLevel > 0 && app.state.levelStatus != "playing"
        return Button {
            app.performSpin()
        } label: {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: app.state.isBonusActive
                            ? [Color(red: 0.48, green: 0.06, blue: 0.06), Color(red: 0.16, green: 0.02, blue: 0.02)]
                            : [Color(red: 0.24, green: 0.12, blue: 0.44), Color(red: 0.10, green: 0.04, blue: 0.24)],
                            center: .center,
                            startRadius: 4,
                            endRadius: diameter * 0.55
                        )
                    )
                    .frame(width: diameter, height: diameter)
                    .overlay(
                        Circle().stroke(
                            app.state.isBonusActive ? Color.yellow : Color.white.opacity(0.75),
                            lineWidth: 2.5
                        )
                    )
                    .shadow(color: (app.state.isBonusActive ? Color.orange : Color.purple).opacity(0.7), radius: 10)

                if app.state.isBonusActive {
                    VStack(spacing: -2) {
                        Text("\(app.state.respinsLeft)")
                            .font(.system(size: diameter * 0.36, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                            .monospacedDigit()
                        Text(app.loc.t("game_respin_btn"))
                            .font(.system(size: max(9, diameter * 0.13), weight: .black, design: .rounded))
                            .foregroundColor(.yellow)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                } else if app.isSpinning {
                    RoundedRectangle(cornerRadius: 5)
                        .stroke(Color(red: 1.0, green: 0.45, blue: 0.45), lineWidth: 3)
                        .frame(width: diameter * 0.34, height: diameter * 0.34)
                } else {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: diameter * 0.44, weight: .bold))
                        .foregroundColor(.white)
                }
            }
            .opacity(levelEnded ? 0.45 : 1.0)
        }
        .disabled(app.isSpinning || levelEnded)
        .buttonStyle(VolcanicPressStyle())
    }

    private func turboToggleButton(size: CGFloat) -> some View {
        Button {
            app.toggleTurbo()
        } label: {
            Image(systemName: "forward.fill")
                .font(.system(size: size * 0.42, weight: .black))
                .foregroundColor(app.turboSpinEnabled ? .black : .white)
                .frame(width: size, height: size)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(app.turboSpinEnabled ? Color.yellow : Color.black.opacity(0.42))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(app.turboSpinEnabled ? Color.orange : Color.white.opacity(0.35), lineWidth: 1.4)
                )
        }
        .buttonStyle(VolcanicPressStyle())
    }

    private func autoToggleButton(size: CGFloat) -> some View {
        Button {
            app.toggleAutoSpin()
        } label: {
            ZStack {
                Image(systemName: app.autoSpinEnabled ? "stop.fill" : "arrow.triangle.2.circlepath")
                    .font(.system(size: size * 0.44, weight: .bold))
                    .foregroundColor(app.autoSpinEnabled ? .white : .white)
                if !app.autoSpinEnabled {
                    Text("A")
                        .font(.system(size: size * 0.24, weight: .black, design: .rounded))
                        .foregroundColor(.yellow)
                }
            }
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(app.autoSpinEnabled ? Color.red : Color.black.opacity(0.42))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(app.autoSpinEnabled ? Color.yellow : Color.white.opacity(0.35), lineWidth: 1.4)
            )
        }
        .buttonStyle(VolcanicPressStyle())
    }

    // MARK: - Classic 3 Oaks Dark Bottom Casino Bar (Balance | Win | - Bet + | Audio | Rules)
    private func bottomCasinoBar(isLandscape: Bool) -> some View {
        let lockBet = app.isSpinning || app.state.isBonusActive
        return HStack(spacing: 10) {
            // Balance
            VStack(alignment: .leading, spacing: 0) {
                Text(app.loc.t("game_balance_label"))
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.65))
                Text(CoinFormatter.format(app.state.balance))
                    .font(.system(size: 15, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(minWidth: 74, alignment: .leading)

            Spacer(minLength: 4)

            // Center Win
            VStack(spacing: 0) {
                Text(app.loc.t("game_win_label"))
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.65))
                Text(app.state.lastWinCoins > 0 ? CoinFormatter.format(app.state.lastWinCoins) : "0")
                    .font(.system(size: 15, weight: .black, design: .rounded))
                    .foregroundColor(app.state.lastWinCoins > 0 ? .yellow : .white.opacity(0.85))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(minWidth: 64)

            Spacer(minLength: 4)

            // - Bet + Stepper
            HStack(spacing: 8) {
                Button {
                    app.changeBet(delta: -1)
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 15, weight: .black))
                        .foregroundColor(.white)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(Color.white.opacity(0.14)))
                }
                .disabled(lockBet || app.state.betIndex == 0)
                .opacity(lockBet || app.state.betIndex == 0 ? 0.35 : 1)

                VStack(spacing: 0) {
                    Text(app.loc.t("game_bet_label"))
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.65))
                    Text(CoinFormatter.format(app.state.bet))
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .foregroundColor(.yellow)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(minWidth: 46)

                Button {
                    app.changeBet(delta: 1)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 15, weight: .black))
                        .foregroundColor(.white)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(Color.white.opacity(0.14)))
                }
                .disabled(lockBet || app.state.betIndex >= app.state.bets.count - 1)
                .opacity(lockBet || app.state.betIndex >= app.state.bets.count - 1 ? 0.35 : 1)
            }

            // Audio & Rules Icons
            HStack(spacing: 10) {
                Button {
                    app.sound.soundEnabled.toggle()
                    app.sound.playTap()
                } label: {
                    Image(systemName: app.sound.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                }

                Button {
                    app.sound.playTap()
                    app.showPaytableSheet = true
                } label: {
                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(.white)
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 50)
        .background(Color.black.opacity(0.72))
        .overlay(
            Rectangle()
                .fill(Color.yellow.opacity(0.35))
                .frame(height: 1),
            alignment: .top
        )
    }

    // MARK: - Bonus / Ultra Bonus Intro Splash ("TAP ANYWHERE TO START!")
    private func bonusIntroOverlay(isUltra: Bool, isLandscape: Bool) -> some View {
        ZStack {
            LinearGradient(
                colors: isUltra
                ? [Color(red: 0.72, green: 0.04, blue: 0.06).opacity(0.92), Color(red: 0.36, green: 0.02, blue: 0.16).opacity(0.95)]
                : [Color(red: 0.56, green: 0.06, blue: 0.04).opacity(0.92), Color(red: 0.24, green: 0.02, blue: 0.08).opacity(0.95)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: isLandscape ? 12 : 18) {
                Image("game_logo")
                    .resizable()
                    .scaledToFit()
                    .frame(height: isLandscape ? 54 : 74)

                EmbossedText(
                    text: app.loc.t(isUltra ? "game_ultra_banner" : "game_bonus_banner"),
                    fontSize: isLandscape ? 28 : 30,
                    fill: LinearGradient(colors: [.white, .yellow, .orange], startPoint: .top, endPoint: .bottom),
                    outlineColor: Color(red: 0.45, green: 0.03, blue: 0.02),
                    outlineWidth: 2.2
                )

                HStack(spacing: isLandscape ? 28 : 16) {
                    VStack(spacing: 4) {
                        Image("vc_collect").resizable().frame(width: 64, height: 64)
                        Text(app.loc.t("sym_coin_collect"))
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(.yellow)
                    }

                    VStack(spacing: 2) {
                        EmbossedText(
                            text: "GRAND",
                            fontSize: 22,
                            fill: LinearGradient(colors: [.white, .yellow], startPoint: .top, endPoint: .bottom),
                            outlineColor: .red,
                            outlineWidth: 1.8
                        )
                        EmbossedText(
                            text: "500x",
                            fontSize: 32,
                            fill: LinearGradient(colors: [.yellow, .orange], startPoint: .top, endPoint: .bottom),
                            outlineColor: Color(red: 0.45, green: 0.04, blue: 0.0),
                            outlineWidth: 2.0
                        )
                    }

                    VStack(spacing: 4) {
                        ZStack(alignment: .topTrailing) {
                            Image("vc_coin_major").resizable().frame(width: 64, height: 64)
                            EmbossedText(
                                text: "x2",
                                fontSize: 18,
                                fill: LinearGradient(colors: [.yellow, .orange], startPoint: .top, endPoint: .bottom),
                                outlineColor: .red,
                                outlineWidth: 1.5
                            )
                        }
                        Text(app.loc.t("splash_mult_hint"))
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(.yellow)
                    }
                }

                Text(app.loc.t("splash_tap_to_start"))
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Color.orange.opacity(0.35)))
                    .overlay(Capsule().stroke(Color.yellow, lineWidth: 1.6))
                    .padding(.top, 6)
            }
            .padding(20)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            app.dismissBonusIntroSplash()
        }
    }

    // MARK: - Campaign Level Complete / Level Lost Overlay
    private func levelResultOverlay(won: Bool, isLandscape: Bool) -> some View {
        ZStack {
            VolcanicBackdropView(style: .gameOver, theme: app.activeTheme, dimOpacity: 0.45)

            VStack(spacing: isLandscape ? 12 : 18) {
                Image(won ? "banner_level_complete" : "banner_level_lost")
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: isLandscape ? 260 : 300)
                    .shadow(color: won ? .yellow.opacity(0.8) : .red.opacity(0.8), radius: 18)

                VStack(spacing: 6) {
                    if won {
                        Text(app.loc.tf("overlay_goal_reached", CoinFormatter.format(app.state.levelGoal)))
                            .font(.system(size: 16, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                        Text(app.loc.tf("overlay_reward_earned", CoinFormatter.format(app.state.levelReward)))
                            .font(.system(size: 15, weight: .heavy, design: .rounded))
                            .foregroundColor(.yellow)
                        if app.state.activeLevel >= 20 {
                            Text(app.loc.t("overlay_all_cleared"))
                                .font(.system(size: 13, weight: .black, design: .rounded))
                                .foregroundColor(.green)
                        }
                    } else {
                        Text(app.loc.tf("overlay_goal_missed", CoinFormatter.format(app.state.levelEarned), CoinFormatter.format(app.state.levelGoal)))
                            .font(.system(size: 16, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(RoundedRectangle(cornerRadius: 16).fill(Color.black.opacity(0.65)))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(won ? Color.yellow : Color.red, lineWidth: 1.5))

                HStack(spacing: 14) {
                    Button {
                        app.navigate(to: .levels)
                    } label: {
                        Image("ui_btn_menu")
                            .resizable()
                            .scaledToFit()
                            .frame(height: 52)
                    }
                    .buttonStyle(VolcanicPressStyle())

                    if won && app.state.activeLevel < 20 {
                        Button {
                            app.startLevel(app.state.activeLevel + 1)
                        } label: {
                            Image("ui_btn_next_lvl")
                                .resizable()
                                .scaledToFit()
                                .frame(height: 52)
                        }
                        .buttonStyle(VolcanicPressStyle())
                    } else {
                        Button {
                            app.startLevel(app.state.activeLevel)
                        } label: {
                            Image("ui_btn_restart")
                                .resizable()
                                .scaledToFit()
                                .frame(height: 52)
                        }
                        .buttonStyle(VolcanicPressStyle())
                    }
                }
            }
            .padding(24)
        }
    }

    // MARK: - Rules Sheet
    private var rulesSheet: some View {
        ZStack {
            Color(red: 0.08, green: 0.02, blue: 0.14).ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text(app.loc.t("rules_title"))
                            .font(.system(size: 20, weight: .black, design: .rounded))
                            .foregroundColor(.yellow)
                        Spacer()
                        Button(app.loc.t("rules_close")) {
                            app.showPaytableSheet = false
                        }
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .foregroundColor(.orange)
                    }

                    ForEach(1...5, id: \.self) { idx in
                        Text(app.loc.t("rules_\(idx)"))
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.92))
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.08)))
                    }
                }
                .padding(20)
            }
        }
    }
}

/// iOS 16-compatible top-rounded jackpot tab shape.
private struct TopRoundedTabShape: Shape {
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let r = min(radius, rect.width / 2, rect.height)
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        p.addQuadCurve(to: CGPoint(x: rect.minX + r, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + r), control: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}
