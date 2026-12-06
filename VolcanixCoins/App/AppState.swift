import Combine
import Foundation
import SwiftUI

enum AppScreen: Equatable {
    case loading
    case disclaimer
    case menu
    case levels
    case game
    case shop
    case probabilities
    case settings
}

enum CosmeticTheme: Int, CaseIterable {
    case classicMagma = 0
    case crimsonObsidian = 1
    case sapphireCaldera = 2
    case amethystCore = 3
    case solarGoldForge = 4
    case imperialVolcano = 5

    var accentColor: Color {
        switch self {
        case .classicMagma: return Color(red: 1.0, green: 0.45, blue: 0.08)
        case .crimsonObsidian: return Color(red: 0.96, green: 0.18, blue: 0.24)
        case .sapphireCaldera: return Color(red: 0.14, green: 0.72, blue: 1.0)
        case .amethystCore: return Color(red: 0.78, green: 0.28, blue: 1.0)
        case .solarGoldForge: return Color(red: 1.0, green: 0.80, blue: 0.16)
        case .imperialVolcano: return Color(red: 1.0, green: 0.36, blue: 0.52)
        }
    }

    var secondaryColor: Color {
        switch self {
        case .classicMagma: return Color(red: 1.0, green: 0.76, blue: 0.14)
        case .crimsonObsidian: return Color(red: 1.0, green: 0.48, blue: 0.15)
        case .sapphireCaldera: return Color(red: 0.35, green: 0.94, blue: 0.96)
        case .amethystCore: return Color(red: 1.0, green: 0.45, blue: 0.90)
        case .solarGoldForge: return Color(red: 1.0, green: 0.94, blue: 0.55)
        case .imperialVolcano: return Color(red: 1.0, green: 0.78, blue: 0.24)
        }
    }

    var localizationKey: String {
        "cosmetic_\(rawValue)_name"
    }
}

@MainActor
final class AppState: ObservableObject {
    let bridge = RustBridge()
    var loc = LocalizationManager()
    var sound = SoundHapticsManager()

    @Published var screen: AppScreen = .loading
    @Published var state: GameStateDTO
    @Published var displayedGrid: [GridCellDTO]
    @Published var probabilityTables: ProbabilityTablesDTO?
    @Published var monteCarloResult: MonteCarloResultDTO?
    @Published var isSimulatingMonteCarlo = false

    // Reel animation & 1-to-1 Coin Volcano presentation state
    @Published var isSpinning = false
    @Published var columnSpinning: [Bool] = [false, false, false]
    @Published var anticipateCol2 = false
    @Published var turboSpinEnabled = false
    @Published var autoSpinEnabled = false
    @Published var volcanoGlowActive = false
    @Published var activeStrikes: [Int] = []
    @Published var revealingMysteryCells: Set<Int> = []
    @Published var showTotalWinBanner: UInt64? = nil

    // Bonus / Ultra Bonus Intro Splash ("TAP ANYWHERE TO START!")
    @Published var bonusIntroSplash = false
    @Published var bonusIntroIsUltra = false

    @Published var bannerMessage: String?
    @Published var showPaytableSheet = false

    private var spinTask: Task<Void, Never>?
    private var autoSpinTask: Task<Void, Never>?
    private var cancellables: Set<AnyCancellable> = []

    init() {
        let initial = bridge.fetchState()!
        self.state = initial
        self.displayedGrid = initial.grid
        self.probabilityTables = bridge.fetchProbabilityTables()

        loc.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
        sound.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
    }

    var activeTheme: CosmeticTheme {
        CosmeticTheme(rawValue: state.selectedCosmetic) ?? .classicMagma
    }

    var privacyPolicyURL: URL? {
        URL(string: bridge.fetchSealedMeta(.privacyURL))
    }

    var supportURL: URL? {
        URL(string: bridge.fetchSealedMeta(.supportURL))
    }

    func finishLoading() {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-vxGame") && state.disclaimerAccepted {
            screen = .game
            if args.contains("-vxBonus") {
                buyBonus(isUltra: false)
                dismissBonusIntroSplash()
            }
            if args.contains("-vxSpin") {
                Task {
                    try? await Task.sleep(nanoseconds: 800_000_000)
                    performSpin()
                }
            }
            return
        }
        #endif
        withAnimation(.easeInOut(duration: 0.35)) {
            screen = state.disclaimerAccepted ? .menu : .disclaimer
        }
    }

    func acceptDisclaimer() {
        sound.playTap()
        if let updated = bridge.acceptDisclaimer() {
            state = updated
            displayedGrid = updated.grid
        }
        withAnimation(.easeInOut(duration: 0.3)) {
            screen = .menu
        }
    }

    func navigate(to destination: AppScreen) {
        sound.playTap()
        stopAutoSpin()
        cancelActiveSpin()
        bonusIntroSplash = false
        showTotalWinBanner = nil
        if destination == .probabilities && probabilityTables == nil {
            probabilityTables = bridge.fetchProbabilityTables()
        }
        withAnimation(.easeInOut(duration: 0.22)) {
            screen = destination
        }
    }

    func startLevel(_ levelNumber: Int) {
        sound.playTap()
        stopAutoSpin()
        cancelActiveSpin()
        bonusIntroSplash = false
        showTotalWinBanner = nil
        if let updated = bridge.startLevel(levelNumber) {
            state = updated
            displayedGrid = updated.grid
            if updated.events.ok {
                withAnimation(.easeInOut(duration: 0.22)) {
                    screen = .game
                }
            }
        }
    }

    func changeBet(delta: Int) {
        guard !isSpinning, !state.isBonusActive else { return }
        let target = max(0, min(state.bets.count - 1, state.betIndex + delta))
        guard target != state.betIndex else { return }
        sound.playTap()
        showTotalWinBanner = nil
        if let updated = bridge.setBet(index: target) {
            state = updated
            displayedGrid = updated.grid
            if updated.events.stickyClearedOnBetChange {
                showToast(loc.t("toast_sticky_cleared"))
            }
        }
    }

    func toggleTurbo() {
        sound.playTap()
        turboSpinEnabled.toggle()
    }

    func dismissBonusIntroSplash() {
        guard bonusIntroSplash else { return }
        sound.playTap()
        withAnimation(.easeOut(duration: 0.22)) {
            bonusIntroSplash = false
        }
        if autoSpinEnabled {
            scheduleNextAutoSpin()
        }
    }

    func performSpin() {
        if bonusIntroSplash {
            dismissBonusIntroSplash()
            return
        }
        guard !isSpinning else { return }
        if state.activeLevel > 0 && state.levelStatus != "playing" {
            stopAutoSpin()
            return
        }
        if !state.isBonusActive && state.balance < state.bet {
            stopAutoSpin()
            showToast(loc.t("toast_need_coins"))
            return
        }

        let wasBonus = state.isBonusActive
        showTotalWinBanner = nil
        revealingMysteryCells = []
        activeStrikes = []
        anticipateCol2 = false
        isSpinning = true
        columnSpinning = [true, true, true]
        sound.playSpin()

        // Execute authoritative math inside obfuscated Rust Core immediately,
        // then smoothly reveal Column 0 -> Column 1 -> Column 2 without any layout jitter!
        guard let updated = bridge.spin() else {
            isSpinning = false
            columnSpinning = [false, false, false]
            return
        }

        let needAnticipation = !wasBonus
            && !turboSpinEnabled
            && updated.grid.count == 9
            && updated.grid[3].symbol != 0
            && updated.grid[4].symbol != 0

        let turbo = turboSpinEnabled
        let tCol0: UInt64 = turbo ? 160_000_000 : 420_000_000
        let tCol1: UInt64 = turbo ? 110_000_000 : 260_000_000
        let tCol2: UInt64 = turbo ? 110_000_000 : (needAnticipation ? 1_200_000_000 : 260_000_000)
        // Matches the SpriteKit decelerate + bounce in VolcanoReelScene.stopSpin.
        let landDelay: UInt64 = turbo ? 260_000_000 : 380_000_000

        spinTask?.cancel()
        spinTask = Task {
            try? await Task.sleep(nanoseconds: tCol0)
            guard !Task.isCancelled else { return }
            stopColumn(0, grid: updated.grid, landDelay: landDelay)

            try? await Task.sleep(nanoseconds: tCol1)
            guard !Task.isCancelled else { return }
            stopColumn(1, grid: updated.grid, landDelay: landDelay)

            if needAnticipation {
                anticipateCol2 = true
                volcanoGlowActive = true
                sound.playEruption()
            }

            try? await Task.sleep(nanoseconds: tCol2)
            guard !Task.isCancelled else { return }
            stopColumn(2, grid: updated.grid, landDelay: landDelay)

            try? await Task.sleep(nanoseconds: landDelay + 40_000_000)
            guard !Task.isCancelled else { return }
            anticipateCol2 = false
            volcanoGlowActive = false
            await finalizeSpinPresentation(updated)
        }
    }

    private func stopColumn(_ col: Int, grid: [GridCellDTO], landDelay: UInt64) {
        revealColumn(col, from: grid)
        columnSpinning[col] = false
        let hasCoin = grid[col].symbol != 0 || grid[col + 3].symbol != 0 || grid[col + 6].symbol != 0
        Task {
            try? await Task.sleep(nanoseconds: landDelay)
            if hasCoin {
                sound.playCoinLand()
            } else {
                sound.playTap()
            }
        }
    }

    private func revealColumn(_ col: Int, from targetGrid: [GridCellDTO]) {
        guard displayedGrid.count == 9, targetGrid.count == 9 else {
            displayedGrid = targetGrid
            return
        }
        var copy = displayedGrid
        for row in 0..<3 {
            let idx = row * 3 + col
            copy[idx] = targetGrid[idx]
        }
        displayedGrid = copy
    }

    private func finalizeSpinPresentation(_ updated: GameStateDTO) async {
        // Assign state cleanly WITHOUT wrapping whole layout in spring animation -> ZERO screen jitter!
        state = updated
        displayedGrid = updated.grid
        let ev = updated.events

        if !ev.ok {
            isSpinning = false
            volcanoGlowActive = false
            if ev.errorCode == "insufficient_coins" {
                showToast(loc.t("toast_need_coins"))
            }
            return
        }

        // Pulse Volcano when coins land or Volcano Multipliers erupt
        if ev.volcanoErupted {
            volcanoGlowActive = true
            sound.playEruption()
            activeStrikes = ev.volcanoStrikes
            try? await Task.sleep(nanoseconds: 650_000_000)
            activeStrikes = []
            volcanoGlowActive = false
        } else if updated.grid.contains(where: { $0.justLanded }) {
            volcanoGlowActive = true
            sound.playCoinLand()
            Task {
                try? await Task.sleep(nanoseconds: 350_000_000)
                volcanoGlowActive = false
            }
        }

        // Mystery reveal glow at end of bonus
        if ev.mysteryRevealed {
            let revealedIds = Set(updated.grid.filter { $0.revealedFrom != 0 }.map { $0.index })
            revealingMysteryCells = revealedIds
            sound.playCoinLand()
            try? await Task.sleep(nanoseconds: 550_000_000)
            revealingMysteryCells = []
        }

        // Bonus / Ultra Bonus Intro Splash ("TAP ANYWHERE TO START!")
        if ev.ultraBonusTriggered || ev.bonusTriggered {
            sound.playWin()
            bonusIntroIsUltra = ev.ultraBonusTriggered
            withAnimation(.easeInOut(duration: 0.25)) {
                bonusIntroSplash = true
            }
        }

        // End of Bonus Total Win fiery banner
        if ev.bonusEnded && ev.winCoins > 0 {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.72)) {
                showTotalWinBanner = ev.winCoins
            }
            if ev.grandJackpotWon {
                sound.playGrandJackpot()
                showToast(loc.tf("toast_grand_jackpot", CoinFormatter.format(ev.grandJackpotCoins)))
            } else {
                sound.playWin()
            }
        } else if ev.collectTriggered {
            sound.playCoinLand()
            showToast(loc.t("toast_coin_collect"))
        }

        if ev.levelCompletedNow {
            stopAutoSpin()
            sound.playGrandJackpot()
        } else if ev.levelLostNow {
            stopAutoSpin()
            sound.playLoss()
        } else if ev.rankedUp {
            showToast(loc.tf("toast_rank_up", updated.playerRank))
        }

        isSpinning = false

        if autoSpinEnabled && !bonusIntroSplash {
            scheduleNextAutoSpin()
        }
    }

    func buyBonus(isUltra: Bool) {
        guard !isSpinning, !state.isBonusActive, !bonusIntroSplash else { return }
        let cost = isUltra ? state.buyUltraCost : state.buyBonusCost
        if state.balance < cost {
            showToast(loc.t("toast_need_coins"))
            return
        }
        stopAutoSpin()
        showTotalWinBanner = nil
        sound.playEruption()
        if let updated = bridge.buyBonus(isUltra: isUltra) {
            state = updated
            displayedGrid = updated.grid
            if updated.events.ok {
                bonusIntroIsUltra = isUltra
                withAnimation(.easeInOut(duration: 0.25)) {
                    bonusIntroSplash = true
                }
                if updated.events.volcanoErupted {
                    activeStrikes = updated.events.volcanoStrikes
                    Task {
                        try? await Task.sleep(nanoseconds: 750_000_000)
                        activeStrikes = []
                    }
                }
            }
        }
    }

    func toggleAutoSpin() {
        sound.playTap()
        if autoSpinEnabled {
            stopAutoSpin()
        } else {
            autoSpinEnabled = true
            if bonusIntroSplash {
                dismissBonusIntroSplash()
            } else if !isSpinning {
                performSpin()
            }
        }
    }

    func stopAutoSpin() {
        autoSpinEnabled = false
        autoSpinTask?.cancel()
        autoSpinTask = nil
    }

    private func cancelActiveSpin() {
        spinTask?.cancel()
        spinTask = nil
        isSpinning = false
        columnSpinning = [false, false, false]
        anticipateCol2 = false
    }

    private func scheduleNextAutoSpin() {
        autoSpinTask?.cancel()
        if state.activeLevel > 0 && state.levelStatus != "playing" {
            autoSpinEnabled = false
            return
        }
        if !state.isBonusActive && state.balance < state.bet {
            autoSpinEnabled = false
            return
        }
        let delay: UInt64
        if state.events.bonusEnded {
            delay = 1_450_000_000
        } else if turboSpinEnabled {
            delay = 220_000_000
        } else {
            delay = 520_000_000
        }
        autoSpinTask = Task {
            try? await Task.sleep(nanoseconds: delay)
            guard !Task.isCancelled, autoSpinEnabled else { return }
            performSpin()
        }
    }

    func claimFreeRefill() {
        sound.playWin()
        if let updated = bridge.claimRefill() {
            state = updated
            showToast(loc.tf("toast_refill_claimed", CoinFormatter.format(updated.events.winCoins)))
        }
    }

    func buyUpgrade(trackId: Int) {
        if let updated = bridge.buyUpgrade(trackId: trackId) {
            state = updated
            if updated.events.ok {
                sound.playWin()
            } else {
                sound.playLoss()
                showToast(loc.t("toast_need_coins"))
            }
        }
    }

    func buyOrSelectCosmetic(_ cosmetic: CosmeticDTO) {
        if cosmetic.owned {
            sound.playTap()
            if let updated = bridge.selectCosmetic(id: cosmetic.id) {
                state = updated
            }
        } else {
            if let updated = bridge.buyCosmetic(id: cosmetic.id) {
                state = updated
                if updated.events.ok {
                    sound.playWin()
                } else {
                    sound.playLoss()
                    showToast(loc.t("toast_need_coins"))
                }
            }
        }
    }

    func runMonteCarloSimulation(spins: Int = 1000) {
        guard !isSimulatingMonteCarlo else { return }
        sound.playTap()
        isSimulatingMonteCarlo = true
        let bridgeRef = bridge
        Task.detached(priority: .userInitiated) {
            let result = bridgeRef.runMonteCarlo(spins: spins)
            await MainActor.run {
                self.monteCarloResult = result
                self.isSimulatingMonteCarlo = false
                self.sound.playCoinLand()
            }
        }
    }

    func resetAllProgress() {
        sound.playTap()
        stopAutoSpin()
        cancelActiveSpin()
        bonusIntroSplash = false
        showTotalWinBanner = nil
        if let updated = bridge.resetProgress() {
            state = updated
            displayedGrid = updated.grid
            showToast(loc.t("toast_progress_reset"))
        }
    }

    func showToast(_ message: String) {
        withAnimation(.easeInOut(duration: 0.2)) {
            bannerMessage = message
        }
        Task {
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            if bannerMessage == message {
                withAnimation(.easeOut(duration: 0.22)) {
                    bannerMessage = nil
                }
            }
        }
    }
}
