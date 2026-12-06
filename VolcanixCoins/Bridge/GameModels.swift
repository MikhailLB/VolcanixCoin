import Foundation

struct JackpotValuesDTO: Codable, Equatable {
    let mini: UInt64
    let minor: UInt64
    let major: UInt64
    let grand: UInt64
}

struct GridCellDTO: Codable, Equatable, Identifiable {
    let index: Int
    let symbol: Int
    let baseMult: UInt64
    let volcanoMult: Int
    let displayCoins: UInt64
    let locked: Bool
    let justLanded: Bool
    let revealedFrom: Int

    var id: Int { index }

    enum CodingKeys: String, CodingKey {
        case index, symbol, locked
        case baseMult = "base_mult"
        case volcanoMult = "volcano_mult"
        case displayCoins = "display_coins"
        case justLanded = "just_landed"
        case revealedFrom = "revealed_from"
    }
}

struct CampaignLevelDTO: Codable, Equatable, Identifiable {
    let level: Int
    let goalCoins: UInt64
    let spinBudget: Int
    let rewardCoins: UInt64
    let unlocked: Bool
    let completed: Bool

    var id: Int { level }

    enum CodingKeys: String, CodingKey {
        case level, unlocked, completed
        case goalCoins = "goal_coins"
        case spinBudget = "spin_budget"
        case rewardCoins = "reward_coins"
    }
}

struct UpgradeTrackDTO: Codable, Equatable, Identifiable {
    let id: Int
    let tier: Int
    let maxTier: Int
    let nextCost: UInt64

    enum CodingKeys: String, CodingKey {
        case id, tier
        case maxTier = "max_tier"
        case nextCost = "next_cost"
    }
}

struct CosmeticDTO: Codable, Equatable, Identifiable {
    let id: Int
    let cost: UInt64
    let owned: Bool
    let selected: Bool
}

struct StatsDTO: Codable, Equatable {
    let totalSpins: UInt64
    let totalWagered: UInt64
    let totalWon: UInt64
    let actualRtpPct: Double
    let bonusesTriggered: UInt64
    let ultraBonusesTriggered: UInt64
    let grandJackpotsWon: UInt64
    let biggestWinCoins: UInt64
    let biggestWinMult: UInt64
    let refillsClaimed: UInt64

    enum CodingKeys: String, CodingKey {
        case totalSpins = "total_spins"
        case totalWagered = "total_wagered"
        case totalWon = "total_won"
        case actualRtpPct = "actual_rtp_pct"
        case bonusesTriggered = "bonuses_triggered"
        case ultraBonusesTriggered = "ultra_bonuses_triggered"
        case grandJackpotsWon = "grand_jackpots_won"
        case biggestWinCoins = "biggest_win_coins"
        case biggestWinMult = "biggest_win_mult"
        case refillsClaimed = "refills_claimed"
    }
}

struct SpinEventsDTO: Codable, Equatable {
    let action: String
    let ok: Bool
    let errorCode: String
    let winCoins: UInt64
    let winMult: UInt64
    let grandJackpotWon: Bool
    let grandJackpotCoins: UInt64
    let bonusTriggered: Bool
    let ultraBonusTriggered: Bool
    let bonusEnded: Bool
    let volcanoErupted: Bool
    let volcanoStrikes: [Int]
    let collectTriggered: Bool
    let mysteryRevealed: Bool
    let stickyClearedOnBetChange: Bool
    let xpGained: UInt64
    let rankedUp: Bool
    let levelCompletedNow: Bool
    let levelRewardCoins: UInt64
    let levelLostNow: Bool

    enum CodingKeys: String, CodingKey {
        case action, ok
        case errorCode = "error_code"
        case winCoins = "win_coins"
        case winMult = "win_mult"
        case grandJackpotWon = "grand_jackpot_won"
        case grandJackpotCoins = "grand_jackpot_coins"
        case bonusTriggered = "bonus_triggered"
        case ultraBonusTriggered = "ultra_bonus_triggered"
        case bonusEnded = "bonus_ended"
        case volcanoErupted = "volcano_erupted"
        case volcanoStrikes = "volcano_strikes"
        case collectTriggered = "collect_triggered"
        case mysteryRevealed = "mystery_revealed"
        case stickyClearedOnBetChange = "sticky_cleared_on_bet_change"
        case xpGained = "xp_gained"
        case rankedUp = "ranked_up"
        case levelCompletedNow = "level_completed_now"
        case levelRewardCoins = "level_reward_coins"
        case levelLostNow = "level_lost_now"
    }
}

struct GameStateDTO: Codable, Equatable {
    let balance: UInt64
    let bet: UInt64
    let betIndex: Int
    let bets: [UInt64]
    let buyBonusCost: UInt64
    let buyUltraCost: UInt64
    let jackpots: JackpotValuesDTO
    let mode: String // "base", "bonus", "ultra_bonus"
    let respinsLeft: Int
    let volcanoMeter: Int
    let volcanoMeterMax: Int
    let lastWinCoins: UInt64
    let grid: [GridCellDTO]
    let xp: UInt64
    let playerRank: Int
    let maxRank: Int
    let currRankXp: UInt64
    let nextRankXp: UInt64
    let refillAmount: UInt64
    let disclaimerAccepted: Bool
    let activeLevel: Int
    let levelStatus: String // "free_play", "playing", "won", "lost"
    let levelGoal: UInt64
    let levelEarned: UInt64
    let levelSpinsLeft: Int
    let levelReward: UInt64
    let maxUnlockedLevel: Int
    let levels: [CampaignLevelDTO]
    let upgrades: [UpgradeTrackDTO]
    let cosmetics: [CosmeticDTO]
    let selectedCosmetic: Int
    let stats: StatsDTO
    let events: SpinEventsDTO

    var isBonusActive: Bool {
        mode == "bonus" || mode == "ultra_bonus"
    }

    var isUltraBonus: Bool {
        mode == "ultra_bonus"
    }

    enum CodingKeys: String, CodingKey {
        case balance, bet, bets, jackpots, mode, grid, xp, levels, upgrades, cosmetics, stats, events
        case betIndex = "bet_index"
        case buyBonusCost = "buy_bonus_cost"
        case buyUltraCost = "buy_ultra_cost"
        case respinsLeft = "respins_left"
        case volcanoMeter = "volcano_meter"
        case volcanoMeterMax = "volcano_meter_max"
        case lastWinCoins = "last_win_coins"
        case playerRank = "player_rank"
        case maxRank = "max_rank"
        case currRankXp = "curr_rank_xp"
        case nextRankXp = "next_rank_xp"
        case refillAmount = "refill_amount"
        case disclaimerAccepted = "disclaimer_accepted"
        case activeLevel = "active_level"
        case levelStatus = "level_status"
        case levelGoal = "level_goal"
        case levelEarned = "level_earned"
        case levelSpinsLeft = "level_spins_left"
        case levelReward = "level_reward"
        case maxUnlockedLevel = "max_unlocked_level"
        case selectedCosmetic = "selected_cosmetic"
    }
}

struct ProbabilityTablesDTO: Codable, Equatable {
    struct JackpotRow: Codable, Equatable, Identifiable {
        let key: String
        let mult: UInt64
        let trigger: String
        var id: String { key }
    }

    struct SymbolRow: Codable, Equatable, Identifiable {
        let id: Int
        let key: String
        let basePct: Double
        let bonusPct: Double
        let ultraPct: Double

        enum CodingKeys: String, CodingKey {
            case id, key
            case basePct = "base_pct"
            case bonusPct = "bonus_pct"
            case ultraPct = "ultra_pct"
        }
    }

    struct MultWeightRow: Codable, Equatable, Identifiable {
        let mult: Int
        let pct: Double
        var id: Int { mult }
    }

    struct StrikeRow: Codable, Equatable, Identifiable {
        let strikes: Int
        let pct: Double
        var id: Int { strikes }
    }

    let theoreticalRtpPct: Double
    let gridSize: String
    let respinsInitial: Int
    let naturalMiddleRowTriggerPct: Double
    let ultraUpgradePct: Double
    let volcanoMultBonusPct: Double
    let volcanoMultUltraPct: Double
    let buyBonusCostMult: UInt64
    let buyUltraCostMult: UInt64
    let jackpots: [JackpotRow]
    let symbols: [SymbolRow]
    let goldCoinValues: [MultWeightRow]
    let stickyCoinValues: [MultWeightRow]
    let volcanoStrikes: [StrikeRow]

    enum CodingKeys: String, CodingKey {
        case jackpots, symbols
        case theoreticalRtpPct = "theoretical_rtp_pct"
        case gridSize = "grid_size"
        case respinsInitial = "respins_initial"
        case naturalMiddleRowTriggerPct = "natural_middle_row_trigger_pct"
        case ultraUpgradePct = "ultra_upgrade_pct"
        case volcanoMultBonusPct = "volcano_mult_bonus_pct"
        case volcanoMultUltraPct = "volcano_mult_ultra_pct"
        case buyBonusCostMult = "buy_bonus_cost_mult"
        case buyUltraCostMult = "buy_ultra_cost_mult"
        case goldCoinValues = "gold_coin_values"
        case stickyCoinValues = "sticky_coin_values"
        case volcanoStrikes = "volcano_strikes"
    }
}

struct MonteCarloResultDTO: Codable, Equatable {
    let spins: Int
    let bet: UInt64
    let totalWagered: UInt64
    let totalWon: UInt64
    let empiricalRtpPct: Double
    let bonusesTriggered: UInt64
    let ultraBonusesTriggered: UInt64
    let grandJackpotsWon: UInt64
    let biggestWinCoins: UInt64
    let biggestWinMult: UInt64

    enum CodingKeys: String, CodingKey {
        case spins, bet
        case totalWagered = "total_wagered"
        case totalWon = "total_won"
        case empiricalRtpPct = "empirical_rtp_pct"
        case bonusesTriggered = "bonuses_triggered"
        case ultraBonusesTriggered = "ultra_bonuses_triggered"
        case grandJackpotsWon = "grand_jackpots_won"
        case biggestWinCoins = "biggest_win_coins"
        case biggestWinMult = "biggest_win_mult"
    }
}

enum CoinFormatter {
    static func format(_ value: UInt64) -> String {
        if value >= 1_000_000_000 {
            return String(format: "%.2fB", Double(value) / 1_000_000_000.0)
        } else if value >= 1_000_000 {
            return String(format: "%.2fM", Double(value) / 1_000_000.0)
        } else if value >= 100_000 {
            return String(format: "%.1fK", Double(value) / 1_000.0)
        }
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = " "
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}
