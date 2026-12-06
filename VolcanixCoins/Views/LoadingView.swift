import SwiftUI

/// Dual-orientation Loading Screen (Portrait: Vertical_Loading_Screen, Landscape: Horizontal_Loading_Screen).
struct LoadingView: View {
    @EnvironmentObject var app: AppState
    @State private var progress: Double = 0.0

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height

            ZStack {
                VolcanicBackdropView(style: .loading, theme: app.activeTheme, dimOpacity: 0.22)

                if isLandscape {
                    HStack(spacing: 32) {
                        Image("game_logo")
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: geo.size.width * 0.38, maxHeight: geo.size.height * 0.65)
                            .shadow(color: .orange.opacity(0.8), radius: 18)

                        loadingPanel(width: min(340, geo.size.width * 0.44))
                    }
                    .padding(.horizontal, 28)
                } else {
                    VStack(spacing: 24) {
                        Spacer()
                        Image("game_logo")
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: min(320, geo.size.width * 0.78))
                            .shadow(color: .orange.opacity(0.8), radius: 18)

                        Spacer()
                        loadingPanel(width: min(320, geo.size.width * 0.82))
                            .padding(.bottom, 42)
                    }
                }
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.5)) {
                progress = 1.0
            }
            Task {
                try? await Task.sleep(nanoseconds: 1_650_000_000)
                app.finishLoading()
            }
        }
    }

    private func loadingPanel(width: CGFloat) -> some View {
        VStack(spacing: 12) {
            Text(app.loc.t("loading_subtitle"))
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(Color(red: 1.0, green: 0.88, blue: 0.56))
                .multilineTextAlignment(.center)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.black.opacity(0.65))
                    .frame(width: width, height: 14)
                    .overlay(Capsule().stroke(Color.orange.opacity(0.85), lineWidth: 1.5))

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color.red, Color.orange, Color.yellow],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(18, width * progress), height: 10)
                    .padding(.horizontal, 2)
            }

            HStack {
                Text(app.loc.t("loading_status"))
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.88))
                Spacer()
                Text("\(Int(progress * 100))%")
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .foregroundColor(.yellow)
                    .monospacedDigit()
            }
            .frame(width: width)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(red: 0.12, green: 0.04, blue: 0.03).opacity(0.78))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.orange.opacity(0.5), lineWidth: 1.2)
        )
    }
}
