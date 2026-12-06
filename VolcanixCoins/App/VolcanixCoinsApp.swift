import SwiftUI

@main
struct VolcanixCoinsApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            RootContainerView()
                .environmentObject(appState)
                .preferredColorScheme(.dark)
        }
    }
}

struct RootContainerView: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        ZStack {
            Group {
                switch app.screen {
                case .loading:
                    LoadingView()
                case .disclaimer:
                    DisclaimerView()
                case .menu:
                    MainMenuView()
                case .levels:
                    LevelSelectView()
                case .game:
                    SlotGameView()
                case .shop:
                    ShopView()
                case .probabilities:
                    ProbabilityView()
                case .settings:
                    SettingsView()
                }
            }
            .transition(.opacity)

            // Floating Toast Notification
            if let message = app.bannerMessage {
                VStack {
                    ToastBannerView(message: message, accent: app.activeTheme.secondaryColor)
                        .padding(.top, 54)
                        .transition(.move(edge: .top).combined(with: .opacity))
                    Spacer()
                }
                .allowsHitTesting(false)
            }
        }
        .statusBarHidden(true)
    }
}
