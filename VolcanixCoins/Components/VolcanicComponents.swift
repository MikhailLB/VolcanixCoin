import SwiftUI

struct VolcanicBackdropView: View {
    enum Style {
        case loading
        case menu
        case levels
        case game
        case gameOver
    }

    let style: Style
    let theme: CosmeticTheme
    var dimOpacity: Double = 0.35

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height
            ZStack {
                Color(red: 0.06, green: 0.02, blue: 0.02)
                Image(imageName(isLandscape: isLandscape))
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()

                LinearGradient(
                    colors: [
                        Color.black.opacity(dimOpacity + 0.18),
                        theme.accentColor.opacity(0.10),
                        Color.black.opacity(dimOpacity + 0.25)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
        .ignoresSafeArea()
    }

    private func imageName(isLandscape: Bool) -> String {
        switch style {
        case .loading:
            return isLandscape ? "loading_horizontal" : "loading_vertical"
        case .menu:
            return isLandscape ? "loading_horizontal" : "loading_vertical"
        case .levels:
            return isLandscape ? "loading_horizontal" : "bg_levels"
        case .game:
            return isLandscape ? "loading_horizontal" : "bg_game"
        case .gameOver:
            return isLandscape ? "loading_horizontal" : "bg_game_over"
        }
    }
}

struct VolcanicPillButton: View {
    let title: String
    var subtitle: String? = nil
    var iconName: String? = nil
    var accent: Color = Color(red: 1.0, green: 0.56, blue: 0.08)
    var isPrimary: Bool = false
    var isDisabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let iconName {
                    Image(systemName: iconName)
                        .font(.system(size: isPrimary ? 20 : 16, weight: .black))
                        .foregroundColor(isPrimary ? Color(red: 0.22, green: 0.06, blue: 0.01) : accent)
                }
                VStack(spacing: 1) {
                    Text(title)
                        .font(.system(size: isPrimary ? 18 : 15, weight: .black, design: .rounded))
                        .tracking(0.6)
                        .foregroundColor(isPrimary ? Color(red: 0.22, green: 0.06, blue: 0.01) : .white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(isPrimary ? Color(red: 0.30, green: 0.09, blue: 0.02) : .white.opacity(0.8))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, isPrimary ? 13 : 10)
            .frame(maxWidth: .infinity)
            .background(
                Group {
                    if isPrimary {
                        LinearGradient(
                            colors: [
                                Color(red: 1.0, green: 0.90, blue: 0.26),
                                Color(red: 1.0, green: 0.58, blue: 0.06)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    } else {
                        LinearGradient(
                            colors: [
                                Color(red: 0.20, green: 0.09, blue: 0.07).opacity(0.94),
                                Color(red: 0.11, green: 0.04, blue: 0.04).opacity(0.96)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [accent, Color.yellow.opacity(0.85), accent],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: isPrimary ? 2.2 : 1.5
                    )
            )
            .shadow(color: accent.opacity(isPrimary ? 0.5 : 0.25), radius: isPrimary ? 10 : 5, y: 3)
            .opacity(isDisabled ? 0.45 : 1.0)
        }
        .disabled(isDisabled)
        .buttonStyle(VolcanicPressStyle())
    }
}

struct VolcanicPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.spring(response: 0.18, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct CoinBalanceBadge: View {
    let balance: UInt64
    let accent: Color
    var onPlusTap: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 6) {
            Image("coin_single")
                .resizable()
                .scaledToFit()
                .frame(width: 22, height: 22)

            Text(CoinFormatter.format(balance))
                .font(.system(size: 15, weight: .heavy, design: .rounded))
                .foregroundColor(Color(red: 1.0, green: 0.92, blue: 0.55))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            if let onPlusTap {
                Button(action: onPlusTap) {
                    Image("ui_btn_plus")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(VolcanicPressStyle())
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(Color(red: 0.14, green: 0.05, blue: 0.04).opacity(0.92))
        )
        .overlay(
            Capsule()
                .stroke(accent.opacity(0.9), lineWidth: 1.5)
        )
        .shadow(color: accent.opacity(0.3), radius: 6)
    }
}

struct ScreenHeaderBar: View {
    let title: String
    let balance: UInt64
    let accent: Color
    let onBack: () -> Void
    var onRefill: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onBack) {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 14, weight: .black))
                    Image(systemName: "house.fill")
                        .font(.system(size: 13, weight: .bold))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(Color(red: 0.18, green: 0.07, blue: 0.05).opacity(0.92))
                )
                .overlay(Capsule().stroke(accent.opacity(0.8), lineWidth: 1.4))
            }
            .buttonStyle(VolcanicPressStyle())

            Text(title)
                .font(.system(size: 17, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.65)

            Spacer(minLength: 4)

            CoinBalanceBadge(balance: balance, accent: accent, onPlusTap: onRefill)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}

struct ToastBannerView: View {
    let message: String
    let accent: Color

    var body: some View {
        Text(message)
            .font(.system(size: 13, weight: .black, design: .rounded))
            .foregroundColor(.white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.25, green: 0.08, blue: 0.04).opacity(0.96),
                                Color(red: 0.45, green: 0.14, blue: 0.03).opacity(0.96)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
            )
            .overlay(Capsule().stroke(accent, lineWidth: 1.8))
            .shadow(color: accent.opacity(0.55), radius: 12)
            .padding(.horizontal, 18)
    }
}
