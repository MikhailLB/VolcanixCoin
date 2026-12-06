import SwiftUI

/// Settings & Legal Info Screen (4 Languages, Audio/Haptics, Sealed Privacy/Support URLs from Rust, Reset).
struct SettingsView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.openURL) private var openURL
    @State private var showResetConfirm = false

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height
            let theme = app.activeTheme

            ZStack {
                VolcanicBackdropView(style: .levels, theme: theme, dimOpacity: 0.52)

                VStack(spacing: 10) {
                    ScreenHeaderBar(
                        title: app.loc.t("settings_title"),
                        balance: app.state.balance,
                        accent: theme.accentColor,
                        onBack: { app.navigate(to: .menu) }
                    )

                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 14) {
                            // 4-Language Picker (EN primary, RU, ES, DE)
                            sectionCard(title: app.loc.t("settings_language"), theme: theme) {
                                LazyVGrid(
                                    columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: isLandscape ? 4 : 2),
                                    spacing: 8
                                ) {
                                    ForEach(AppLanguage.allCases) { lang in
                                        let active = app.loc.language == lang
                                        Button {
                                            app.sound.playTap()
                                            app.loc.language = lang
                                        } label: {
                                            HStack {
                                                Text(lang.displayName)
                                                    .font(.system(size: 13, weight: .black, design: .rounded))
                                                Spacer()
                                                if active {
                                                    Image(systemName: "checkmark.circle.fill")
                                                }
                                            }
                                            .foregroundColor(active ? .black : .white)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 10)
                                            .background(
                                                RoundedRectangle(cornerRadius: 12)
                                                    .fill(active ? theme.secondaryColor : Color.white.opacity(0.10))
                                            )
                                        }
                                    }
                                }
                            }

                            // Audio & Haptics
                            sectionCard(title: app.loc.t("settings_audio"), theme: theme) {
                                Toggle(isOn: $app.sound.soundEnabled) {
                                    Label(app.loc.t("settings_sound"), systemImage: "speaker.wave.2.fill")
                                        .font(.system(size: 14, weight: .bold, design: .rounded))
                                        .foregroundColor(.white)
                                }
                                .tint(theme.accentColor)

                                Divider().background(Color.white.opacity(0.15))

                                Toggle(isOn: $app.sound.hapticsEnabled) {
                                    Label(app.loc.t("settings_haptics"), systemImage: "iphone.radiowaves.left.and.right")
                                        .font(.system(size: 14, weight: .bold, design: .rounded))
                                        .foregroundColor(.white)
                                }
                                .tint(theme.accentColor)
                            }

                            // Legal & Responsible Gaming (URLs fetched exclusively from obfuscated Rust Core!)
                            sectionCard(title: app.loc.t("settings_legal"), theme: theme) {
                                linkRow(icon: "lock.shield.fill", title: app.loc.t("settings_privacy")) {
                                    if let url = app.privacyPolicyURL {
                                        openURL(url)
                                    }
                                }
                                Divider().background(Color.white.opacity(0.15))
                                linkRow(icon: "lifepreserver.fill", title: app.loc.t("settings_support")) {
                                    if let url = app.supportURL {
                                        openURL(url)
                                    }
                                }
                                Divider().background(Color.white.opacity(0.15))
                                linkRow(icon: "exclamationmark.triangle.fill", title: app.loc.t("settings_view_disclaimer")) {
                                    app.navigate(to: .disclaimer)
                                }
                            }

                            // Reset Virtual Progress
                            VolcanicPillButton(
                                title: app.loc.t("settings_reset"),
                                iconName: "arrow.counterclockwise",
                                accent: .red
                            ) {
                                showResetConfirm = true
                            }

                            Text(app.loc.t("settings_early_access_footer"))
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundColor(.white.opacity(0.62))
                                .multilineTextAlignment(.center)
                                .padding(.top, 4)
                        }
                        .padding(.horizontal, isLandscape ? 28 : 16)
                        .padding(.bottom, 22)
                    }
                }
            }
        }
        .alert(app.loc.t("settings_reset_confirm_title"), isPresented: $showResetConfirm) {
            Button(app.loc.t("settings_cancel"), role: .cancel) {}
            Button(app.loc.t("settings_reset_confirm_btn"), role: .destructive) {
                app.resetAllProgress()
            }
        } message: {
            Text(app.loc.t("settings_reset_confirm_body"))
        }
    }

    private func sectionCard<Content: View>(title: String, theme: CosmeticTheme, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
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

    private func linkRow(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button {
            app.sound.playTap()
            action()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .foregroundColor(.orange)
                    .frame(width: 22)
                Text(title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white.opacity(0.55))
            }
            .padding(.vertical, 4)
        }
    }
}
