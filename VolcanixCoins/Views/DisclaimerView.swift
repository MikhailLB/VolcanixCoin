import SwiftUI

/// Opening Responsible Gaming, Early Access & Anti-Addiction Simulator Warning Screen.
/// Adapts cleanly to both Portrait and Landscape orientations.
struct DisclaimerView: View {
    @EnvironmentObject var app: AppState
    @State private var confirmed = false

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height

            ZStack {
                VolcanicBackdropView(style: .menu, theme: app.activeTheme, dimOpacity: 0.58)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: isLandscape ? 12 : 16) {
                        // Top badge + language quick switcher
                        HStack {
                            Text(app.loc.t("disclaimer_badge"))
                                .font(.system(size: 11, weight: .black, design: .rounded))
                                .foregroundColor(.black)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(
                                    Capsule().fill(
                                        LinearGradient(colors: [.yellow, .orange], startPoint: .leading, endPoint: .trailing)
                                    )
                                )

                            Spacer()

                            HStack(spacing: 4) {
                                ForEach(AppLanguage.allCases) { lang in
                                    Button {
                                        app.sound.playTap()
                                        app.loc.language = lang
                                    } label: {
                                        Text(lang.shortCode)
                                            .font(.system(size: 11, weight: .black, design: .rounded))
                                            .foregroundColor(app.loc.language == lang ? .black : .white)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 5)
                                            .background(
                                                Capsule().fill(app.loc.language == lang ? Color.yellow : Color.white.opacity(0.14))
                                            )
                                    }
                                }
                            }
                        }

                        // Warning Header
                        HStack(spacing: 12) {
                            Image(systemName: "exclamationmark.shield.fill")
                                .font(.system(size: isLandscape ? 30 : 38))
                                .foregroundStyle(
                                    LinearGradient(colors: [.yellow, .red], startPoint: .top, endPoint: .bottom)
                                )
                            Text(app.loc.t("disclaimer_title"))
                                .font(.system(size: isLandscape ? 19 : 22, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                                .multilineTextAlignment(.leading)
                            Spacer()
                        }

                        // 3 Warning Cards
                        if isLandscape {
                            HStack(alignment: .top, spacing: 10) {
                                warningCard(
                                    icon: "hand.raised.fill",
                                    color: .red,
                                    title: app.loc.t("disclaimer_point_1_title"),
                                    body: app.loc.t("disclaimer_point_1_body")
                                )
                                warningCard(
                                    icon: "heart.circle.fill",
                                    color: .green,
                                    title: app.loc.t("disclaimer_point_2_title"),
                                    body: app.loc.t("disclaimer_point_2_body")
                                )
                                warningCard(
                                    icon: "hammer.circle.fill",
                                    color: .orange,
                                    title: app.loc.t("disclaimer_point_3_title"),
                                    body: app.loc.t("disclaimer_point_3_body")
                                )
                            }
                        } else {
                            VStack(spacing: 10) {
                                warningCard(
                                    icon: "hand.raised.fill",
                                    color: .red,
                                    title: app.loc.t("disclaimer_point_1_title"),
                                    body: app.loc.t("disclaimer_point_1_body")
                                )
                                warningCard(
                                    icon: "heart.circle.fill",
                                    color: .green,
                                    title: app.loc.t("disclaimer_point_2_title"),
                                    body: app.loc.t("disclaimer_point_2_body")
                                )
                                warningCard(
                                    icon: "hammer.circle.fill",
                                    color: .orange,
                                    title: app.loc.t("disclaimer_point_3_title"),
                                    body: app.loc.t("disclaimer_point_3_body")
                                )
                            }
                        }

                        // Explicit 18+ & Simulator Confirmation Toggle
                        Button {
                            app.sound.playTap()
                            confirmed.toggle()
                        } label: {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: confirmed ? "checkmark.square.fill" : "square")
                                    .font(.system(size: 22, weight: .bold))
                                    .foregroundColor(confirmed ? .yellow : .white.opacity(0.6))
                                Text(app.loc.t("disclaimer_checkbox"))
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                    .foregroundColor(.white.opacity(0.95))
                                    .multilineTextAlignment(.leading)
                                Spacer()
                            }
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(Color.white.opacity(confirmed ? 0.12 : 0.06))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(confirmed ? Color.yellow : Color.white.opacity(0.22), lineWidth: 1.4)
                            )
                        }

                        VolcanicPillButton(
                            title: app.loc.t("disclaimer_accept_btn"),
                            iconName: "checkmark.seal.fill",
                            accent: .orange,
                            isPrimary: true,
                            isDisabled: !confirmed
                        ) {
                            app.acceptDisclaimer()
                        }
                        .frame(maxWidth: isLandscape ? 360 : .infinity)
                    }
                    .padding(isLandscape ? 16 : 20)
                    .background(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(Color(red: 0.10, green: 0.03, blue: 0.03).opacity(0.92))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .stroke(
                                LinearGradient(colors: [.orange, .red, .yellow], startPoint: .topLeading, endPoint: .bottomTrailing),
                                lineWidth: 2
                            )
                    )
                    .padding(.horizontal, isLandscape ? 24 : 16)
                    .padding(.vertical, 16)
                    .frame(minHeight: geo.size.height)
                }
            }
        }
    }

    private func warningCard(icon: String, color: Color, title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(color)
                Text(title)
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(body)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.86))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.black.opacity(0.42))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(color.opacity(0.45), lineWidth: 1.2)
        )
    }
}
