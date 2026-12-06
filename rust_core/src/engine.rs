use crate::crypto::{seal_profile_hex, unseal_profile_hex, unseal_string, vault};
use crate::rng::VolcanicRng;
use crate::tables::SealedConfig;
use crate::vm::LavaVm;

pub const SYM_EMPTY: u8 = 0;
pub const SYM_GOLD_COIN: u8 = 1;
pub const SYM_STICKY_COIN: u8 = 2;
pub const SYM_MINI: u8 = 3;
pub const SYM_MINOR: u8 = 4;
pub const SYM_MAJOR: u8 = 5;
pub const SYM_MYSTERY: u8 = 6;
pub const SYM_MYSTERY_JP: u8 = 7;
pub const SYM_COLLECT: u8 = 8;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum GameMode {
    Base = 0,
    Bonus = 1,
    UltraBonus = 2,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum LevelStatus {
    FreePlay = 0,
    Playing = 1,
    Won = 2,
    Lost = 3,
}

#[derive(Clone, Copy, Debug)]
pub struct GridCell {
    pub symbol: u8,
    pub base_mult: u64,        // 1..4 for Gold, 5..9 for Sticky, 10/20/50 for Jackpots
    pub volcano_mult: u32,     // 1..=9 (starts at 1; Volcano Multipliers increments +1 per hit)
    pub collected_coins: u64,  // Non-zero when symbol == SYM_COLLECT after collecting
    pub locked: bool,
    pub just_landed: bool,
    pub revealed_from: u8,     // Original mystery symbol if revealed on bonus settlement
}

impl GridCell {
    pub fn empty() -> Self {
        Self {
            symbol: SYM_EMPTY,
            base_mult: 0,
            volcano_mult: 1,
            collected_coins: 0,
            locked: false,
            just_landed: false,
            revealed_from: 0,
        }
    }
}

#[derive(Clone, Debug)]
pub struct LastSpinEvents {
    pub action: &'static str,
    pub ok: bool,
    pub error_code: &'static str,
    pub win_coins: u64,
    pub win_mult: u64,
    pub grand_jackpot_won: bool,
    pub grand_jackpot_coins: u64,
    pub bonus_triggered: bool,
    pub ultra_bonus_triggered: bool,
    pub bonus_ended: bool,
    pub volcano_erupted: bool,
    pub volcano_strikes: Vec<u8>,
    pub collect_triggered: bool,
    pub mystery_revealed: bool,
    pub sticky_cleared_on_bet_change: bool,
    pub xp_gained: u64,
    pub ranked_up: bool,
    pub level_completed_now: bool,
    pub level_reward_coins: u64,
    pub level_lost_now: bool,
}

impl Default for LastSpinEvents {
    fn default() -> Self {
        Self {
            action: "init",
            ok: true,
            error_code: "",
            win_coins: 0,
            win_mult: 0,
            grand_jackpot_won: false,
            grand_jackpot_coins: 0,
            bonus_triggered: false,
            ultra_bonus_triggered: false,
            bonus_ended: false,
            volcano_erupted: false,
            volcano_strikes: Vec::new(),
            collect_triggered: false,
            mystery_revealed: false,
            sticky_cleared_on_bet_change: false,
            xp_gained: 0,
            ranked_up: false,
            level_completed_now: false,
            level_reward_coins: 0,
            level_lost_now: false,
        }
    }
}

pub struct VolcanixEngine {
    pub cfg: SealedConfig,
    pub vm: LavaVm,
    pub rng: VolcanicRng,

    // Persistent player profile
    pub balance: u64,
    pub bet_index: usize,
    pub xp: u64,
    pub player_rank: u32,             // 1..=20
    pub max_unlocked_level: u32,      // 1..=20
    pub completed_levels_mask: u32,   // bitmask for levels 1..20
    pub upgrade_tiers: [u32; 4],      // 0..=20 for each of the 4 shop tracks
    pub owned_cosmetics_mask: u32,    // bitmask for 6 cosmetics (bit 0 always 1)
    pub selected_cosmetic: u32,
    pub disclaimer_accepted: bool,

    // Session & Lifetime Statistics (for Probability & Audit transparency)
    pub total_spins: u64,
    pub total_wagered: u64,
    pub total_won: u64,
    pub bonuses_triggered: u64,
    pub ultra_bonuses_triggered: u64,
    pub grand_jackpots_won: u64,
    pub biggest_win_coins: u64,
    pub biggest_win_mult: u64,
    pub refills_claimed: u64,

    // Active Slot & Level Session State
    pub mode: GameMode,
    pub grid: [GridCell; 9],
    pub respins_left: u32,
    pub volcano_meter: u32,
    pub active_level: u32,            // 0 = Free Play, 1..=20 = Campaign Level
    pub level_status: LevelStatus,
    pub level_earned: u64,
    pub level_spins_left: u32,
    pub active_bonus_bet: u64,
    pub last_win_coins: u64,
    pub last_events: LastSpinEvents,
}

impl VolcanixEngine {
    pub fn new(sealed_profile_hex: Option<&str>) -> Self {
        let cfg = SealedConfig::load();
        let starting = cfg.starting_coins;
        let mut engine = Self {
            cfg,
            vm: LavaVm::new(),
            rng: VolcanicRng::from_os_entropy(),
            balance: starting,
            bet_index: 3, // 50 coins default
            xp: 0,
            player_rank: 1,
            max_unlocked_level: 1,
            completed_levels_mask: 0,
            upgrade_tiers: [0; 4],
            owned_cosmetics_mask: 1,
            selected_cosmetic: 0,
            disclaimer_accepted: false,
            total_spins: 0,
            total_wagered: 0,
            total_won: 0,
            bonuses_triggered: 0,
            ultra_bonuses_triggered: 0,
            grand_jackpots_won: 0,
            biggest_win_coins: 0,
            biggest_win_mult: 0,
            refills_claimed: 0,
            mode: GameMode::Base,
            grid: [GridCell::empty(); 9],
            respins_left: 0,
            volcano_meter: 0,
            active_level: 0,
            level_status: LevelStatus::FreePlay,
            level_earned: 0,
            level_spins_left: 0,
            active_bonus_bet: 50,
            last_win_coins: 0,
            last_events: LastSpinEvents::default(),
        };
        engine.active_bonus_bet = engine.current_bet();

        if let Some(hex) = sealed_profile_hex {
            if !hex.is_empty() {
                let _ = engine.import_sealed_profile(hex);
            }
        }
        engine
    }

    pub fn current_bet(&self) -> u64 {
        let idx = self.bet_index.min(self.cfg.bets.len().saturating_sub(1));
        self.cfg.bets[idx]
    }

    pub fn meter_target(&mut self) -> u32 {
        let res = self.vm.exec_sealed(
            vault::VM_PROG_METER_TARGET,
            vault::VM_PROG_METER_TARGET_TAG,
            &[self.cfg.base_meter_max as u64, self.upgrade_tiers[0] as u64],
        );
        res.clamp(7, 15) as u32
    }

    pub fn refill_amount(&mut self) -> u64 {
        self.vm.exec_sealed(
            vault::VM_PROG_REFILL_AMT,
            vault::VM_PROG_REFILL_AMT_TAG,
            &[
                self.cfg.base_refill_coins,
                self.player_rank as u64,
                self.upgrade_tiers[1] as u64,
            ],
        )
    }

    pub fn upgrade_price(&mut self, track_id: usize) -> u64 {
        if track_id >= self.cfg.upgrade_specs.len() {
            return 0;
        }
        let tier = self.upgrade_tiers[track_id];
        if tier >= self.cfg.max_upgrade_tiers {
            return 0;
        }
        let (base_cost, growth_pct) = self.cfg.upgrade_specs[track_id];
        self.vm.exec_sealed(
            vault::VM_PROG_SHOP_PRICE,
            vault::VM_PROG_SHOP_PRICE_TAG,
            &[base_cost, growth_pct, tier as u64],
        )
    }

    pub fn get_sealed_meta(&self, kind: u32) -> String {
        match kind {
            1 => unseal_string(vault::BLOB_PRIVACY_URL, vault::BLOB_PRIVACY_URL_TAG),
            2 => unseal_string(vault::BLOB_SUPPORT_URL, vault::BLOB_SUPPORT_URL_TAG),
            3 => unseal_string(vault::BLOB_BUNDLE_ID, vault::BLOB_BUNDLE_ID_TAG),
            4 => unseal_string(vault::BLOB_SKU, vault::BLOB_SKU_TAG),
            5 => unseal_string(vault::BLOB_APPLE_ID, vault::BLOB_APPLE_ID_TAG),
            6 => unseal_string(vault::BLOB_APP_NAME, vault::BLOB_APP_NAME_TAG),
            7 => unseal_string(vault::BLOB_APP_SUBTITLE, vault::BLOB_APP_SUBTITLE_TAG),
            _ => String::new(),
        }
    }

    pub fn accept_disclaimer(&mut self) {
        self.disclaimer_accepted = true;
        self.last_events = LastSpinEvents {
            action: "accept_disclaimer",
            ok: true,
            ..Default::default()
        };
    }

    pub fn reset_progress(&mut self) {
        let keep_disc = self.disclaimer_accepted;
        self.balance = self.cfg.starting_coins;
        self.bet_index = 3;
        self.xp = 0;
        self.player_rank = 1;
        self.max_unlocked_level = 1;
        self.completed_levels_mask = 0;
        self.upgrade_tiers = [0; 4];
        self.owned_cosmetics_mask = 1;
        self.selected_cosmetic = 0;
        self.disclaimer_accepted = keep_disc;
        self.total_spins = 0;
        self.total_wagered = 0;
        self.total_won = 0;
        self.bonuses_triggered = 0;
        self.ultra_bonuses_triggered = 0;
        self.grand_jackpots_won = 0;
        self.biggest_win_coins = 0;
        self.biggest_win_mult = 0;
        self.refills_claimed = 0;
        self.mode = GameMode::Base;
        self.grid = [GridCell::empty(); 9];
        self.respins_left = 0;
        self.volcano_meter = 0;
        self.active_level = 0;
        self.level_status = LevelStatus::FreePlay;
        self.level_earned = 0;
        self.level_spins_left = 0;
        self.last_win_coins = 0;
        self.last_events = LastSpinEvents {
            action: "reset",
            ok: true,
            ..Default::default()
        };
    }

    pub fn set_bet(&mut self, idx: u32) {
        let mut ev = LastSpinEvents {
            action: "set_bet",
            ok: true,
            ..Default::default()
        };
        if self.mode != GameMode::Base {
            ev.ok = false;
            ev.error_code = "cannot_change_bet_in_bonus";
            self.last_events = ev;
            return;
        }
        let target = (idx as usize).min(self.cfg.bets.len().saturating_sub(1));
        if target != self.bet_index {
            self.bet_index = target;
            // Exact Coin Volcano rule: changing bet removes Sticky Coins on the board
            let mut cleared = false;
            for cell in &mut self.grid {
                if cell.symbol == SYM_STICKY_COIN {
                    *cell = GridCell::empty();
                    cleared = true;
                }
            }
            ev.sticky_cleared_on_bet_change = cleared;
        }
        self.last_events = ev;
    }

    pub fn start_level(&mut self, level_number: u32) {
        let mut ev = LastSpinEvents {
            action: "start_level",
            ok: true,
            ..Default::default()
        };
        if level_number == 0 {
            self.active_level = 0;
            self.level_status = LevelStatus::FreePlay;
            self.level_earned = 0;
            self.level_spins_left = 0;
            self.mode = GameMode::Base;
            self.grid = [GridCell::empty(); 9];
            self.respins_left = 0;
            self.last_win_coins = 0;
            self.last_events = ev;
            return;
        }
        if level_number > self.cfg.max_levels || level_number > self.max_unlocked_level {
            ev.ok = false;
            ev.error_code = "level_locked";
            self.last_events = ev;
            return;
        }
        let spec = self.cfg.campaign_levels[(level_number - 1) as usize].clone();
        self.active_level = level_number;
        self.level_status = LevelStatus::Playing;
        self.level_earned = 0;
        // Expedition Stamina upgrade adds +2 spins per tier
        self.level_spins_left = spec.spin_budget + self.upgrade_tiers[2] * 2;
        self.mode = GameMode::Base;
        self.grid = [GridCell::empty(); 9];
        self.respins_left = 0;
        self.last_win_coins = 0;
        // Suggest a sensible bet if player can afford it
        let rec = spec.recommended_bet_idx as usize;
        if rec < self.cfg.bets.len() && self.balance >= self.cfg.bets[rec] {
            self.bet_index = rec;
        } else {
            // Pick highest affordable bet index <= rec
            let mut best = 0;
            for i in 0..=rec.min(self.cfg.bets.len() - 1) {
                if self.balance >= self.cfg.bets[i] {
                    best = i;
                }
            }
            self.bet_index = best;
        }
        self.last_events = ev;
    }

    pub fn claim_refill(&mut self) {
        let mut ev = LastSpinEvents {
            action: "claim_refill",
            ok: true,
            ..Default::default()
        };
        let amt = self.refill_amount();
        self.balance = self.balance.saturating_add(amt);
        self.refills_claimed = self.refills_claimed.saturating_add(1);
        ev.win_coins = amt;
        self.last_events = ev;
    }

    pub fn buy_upgrade(&mut self, track_id: u32) {
        let mut ev = LastSpinEvents {
            action: "buy_upgrade",
            ok: true,
            ..Default::default()
        };
        let tid = track_id as usize;
        if tid >= 4 {
            ev.ok = false;
            ev.error_code = "invalid_track";
            self.last_events = ev;
            return;
        }
        if self.upgrade_tiers[tid] >= self.cfg.max_upgrade_tiers {
            ev.ok = false;
            ev.error_code = "max_tier_reached";
            self.last_events = ev;
            return;
        }
        let price = self.upgrade_price(tid);
        if self.balance < price {
            ev.ok = false;
            ev.error_code = "insufficient_coins";
            self.last_events = ev;
            return;
        }
        self.balance -= price;
        self.upgrade_tiers[tid] += 1;
        // If playing a campaign level and bought Stamina, immediately grant +2 spins
        if tid == 2 && self.level_status == LevelStatus::Playing {
            self.level_spins_left += 2;
        }
        self.last_events = ev;
    }

    pub fn buy_cosmetic(&mut self, cosmetic_id: u32) {
        let mut ev = LastSpinEvents {
            action: "buy_cosmetic",
            ok: true,
            ..Default::default()
        };
        let cid = cosmetic_id as usize;
        if cid >= self.cfg.cosmetic_specs.len() {
            ev.ok = false;
            ev.error_code = "invalid_cosmetic";
            self.last_events = ev;
            return;
        }
        let bit = 1u32 << cid;
        if (self.owned_cosmetics_mask & bit) != 0 {
            self.selected_cosmetic = cosmetic_id;
            self.last_events = ev;
            return;
        }
        let cost = self.cfg.cosmetic_specs[cid].1;
        if self.balance < cost {
            ev.ok = false;
            ev.error_code = "insufficient_coins";
            self.last_events = ev;
            return;
        }
        self.balance -= cost;
        self.owned_cosmetics_mask |= bit;
        self.selected_cosmetic = cosmetic_id;
        self.last_events = ev;
    }

    pub fn select_cosmetic(&mut self, cosmetic_id: u32) {
        let mut ev = LastSpinEvents {
            action: "select_cosmetic",
            ok: true,
            ..Default::default()
        };
        let cid = cosmetic_id as usize;
        if cid >= self.cfg.cosmetic_specs.len() || (self.owned_cosmetics_mask & (1u32 << cid)) == 0 {
            ev.ok = false;
            ev.error_code = "cosmetic_not_owned";
            self.last_events = ev;
            return;
        }
        self.selected_cosmetic = cosmetic_id;
        self.last_events = ev;
    }

    pub fn buy_bonus(&mut self, is_ultra: bool) {
        let mut ev = LastSpinEvents {
            action: if is_ultra { "buy_ultra_bonus" } else { "buy_bonus" },
            ok: true,
            ..Default::default()
        };
        if self.mode != GameMode::Base {
            ev.ok = false;
            ev.error_code = "already_in_bonus";
            self.last_events = ev;
            return;
        }
        if self.active_level > 0 && self.level_status != LevelStatus::Playing {
            ev.ok = false;
            ev.error_code = "level_finished";
            self.last_events = ev;
            return;
        }

        let bet = self.current_bet();
        let mult = if is_ultra { self.cfg.buy_ultra_mult } else { self.cfg.buy_bonus_mult };
        let cost = bet.saturating_mul(mult);
        if self.balance < cost {
            ev.ok = false;
            ev.error_code = "insufficient_coins";
            self.last_events = ev;
            return;
        }

        self.balance -= cost;
        self.total_spins += 1;
        self.total_wagered = self.total_wagered.saturating_add(cost);
        self.active_bonus_bet = bet;
        self.last_win_coins = 0;

        // Clear non-sticky cells, populate middle row (3,4,5) with guaranteed bonus symbols
        for cell in &mut self.grid {
            cell.just_landed = false;
            if cell.symbol != SYM_STICKY_COIN {
                *cell = GridCell::empty();
            }
        }
        for mid_idx in 3..=5 {
            if self.grid[mid_idx].symbol == SYM_EMPTY {
                self.grid[mid_idx] = self.roll_guaranteed_bonus_symbol(is_ultra);
            }
            self.grid[mid_idx].locked = true;
            self.grid[mid_idx].just_landed = true;
        }
        for cell in &mut self.grid {
            if cell.symbol != SYM_EMPTY {
                cell.locked = true;
            }
        }

        self.respins_left = self.cfg.base_respins;
        if is_ultra {
            self.mode = GameMode::UltraBonus;
            self.ultra_bonuses_triggered += 1;
            ev.ultra_bonus_triggered = true;
            // Guaranteed Volcano Multipliers at start of Ultra Bonus!
            self.trigger_volcano_multipliers(&mut ev);
        } else {
            self.mode = GameMode::Bonus;
            self.bonuses_triggered += 1;
            ev.bonus_triggered = true;
        }

        // If a Collect symbol spawned on the trigger row, process it immediately
        self.process_newly_landed_collects(&mut ev);
        self.rng.mix_entropy(self.vm.entropy_digest() ^ cost);
        self.last_events = ev;
    }

    /// Main Spin action: executes either a Base Game spin or a Hold & Win Respin.
    pub fn spin(&mut self) {
        if self.mode == GameMode::Base {
            self.spin_base();
        } else {
            self.spin_bonus_respin();
        }
    }

    fn spin_base(&mut self) {
        let mut ev = LastSpinEvents {
            action: "spin_base",
            ok: true,
            ..Default::default()
        };

        if self.active_level > 0 && self.level_status != LevelStatus::Playing {
            ev.ok = false;
            ev.error_code = "level_finished";
            self.last_events = ev;
            return;
        }

        let bet = self.current_bet();
        if self.balance < bet {
            ev.ok = false;
            ev.error_code = "insufficient_coins";
            self.last_events = ev;
            return;
        }

        self.balance -= bet;
        self.total_spins += 1;
        self.total_wagered = self.total_wagered.saturating_add(bet);
        self.active_bonus_bet = bet;
        self.last_win_coins = 0;

        if self.active_level > 0 && self.level_spins_left > 0 {
            self.level_spins_left -= 1;
        }

        // Roll all non-sticky cells; Sticky Coins stay locked!
        for i in 0..9 {
            if self.grid[i].symbol == SYM_STICKY_COIN {
                self.grid[i].locked = true;
                self.grid[i].just_landed = false;
                self.grid[i].volcano_mult = 1;
            } else {
                let mut c = self.roll_base_symbol();
                c.just_landed = c.symbol != SYM_EMPTY;
                c.locked = c.symbol == SYM_STICKY_COIN;
                self.grid[i] = c;
            }
        }

        // Charge Volcano Meter for every non-empty symbol on the active middle row (3, 4, 5)
        let mut mid_count = 0u32;
        for idx in 3..=5 {
            if self.grid[idx].symbol != SYM_EMPTY {
                mid_count += 1;
            }
        }
        self.volcano_meter = self.volcano_meter.saturating_add(mid_count);
        let meter_max = self.meter_target();

        let middle_row_full = mid_count == 3;
        let meter_full = self.volcano_meter >= meter_max;

        if middle_row_full || meter_full {
            if meter_full && !middle_row_full {
                // Volcano Meter erupts and fills any empty middle-row slots to launch Bonus!
                for idx in 3..=5 {
                    if self.grid[idx].symbol == SYM_EMPTY {
                        let mut c = self.roll_guaranteed_bonus_symbol(false);
                        c.just_landed = true;
                        c.locked = true;
                        self.grid[idx] = c;
                    }
                }
            }
            if meter_full {
                self.volcano_meter = 0;
            }

            // Lock all non-empty symbols (including Sticky Coins & triggering symbols)
            for cell in &mut self.grid {
                if cell.symbol != SYM_EMPTY {
                    cell.locked = true;
                }
            }

            let ultra_bps = if meter_full { self.cfg.feat_bps[3] } else { self.cfg.feat_bps[0] };
            let is_ultra = self.rng.chance_bps(ultra_bps);

            self.respins_left = self.cfg.base_respins;
            if is_ultra {
                self.mode = GameMode::UltraBonus;
                self.ultra_bonuses_triggered += 1;
                ev.ultra_bonus_triggered = true;
                // Ultra Bonus guarantees Volcano Multipliers immediately on start
                self.trigger_volcano_multipliers(&mut ev);
            } else {
                self.mode = GameMode::Bonus;
                self.bonuses_triggered += 1;
                ev.bonus_triggered = true;
            }

            self.process_newly_landed_collects(&mut ev);
            self.grant_xp(12, true, 0, &mut ev);
        } else {
            // Base spin without bonus trigger: small XP + check campaign spin exhaustion
            self.grant_xp(8, false, 0, &mut ev);
            if self.active_level > 0 && self.level_spins_left == 0 {
                let goal = self.cfg.campaign_levels[(self.active_level - 1) as usize].goal_coins;
                if self.level_earned >= goal {
                    self.complete_active_level(&mut ev);
                } else {
                    self.level_status = LevelStatus::Lost;
                    ev.level_lost_now = true;
                }
            }
        }

        self.rng.mix_entropy(self.vm.entropy_digest() ^ self.total_spins);
        self.last_events = ev;
    }

    fn spin_bonus_respin(&mut self) {
        let mut ev = LastSpinEvents {
            action: if self.mode == GameMode::UltraBonus { "respin_ultra" } else { "respin_bonus" },
            ok: true,
            ..Default::default()
        };

        let is_ultra = self.mode == GameMode::UltraBonus;

        // Clear just_landed flags from prior respin
        for cell in &mut self.grid {
            cell.just_landed = false;
        }

        // Random Volcano Multipliers eruption during respins
        let erupt_bps = if is_ultra { self.cfg.feat_bps[2] } else { self.cfg.feat_bps[1] };
        if self.rng.chance_bps(erupt_bps) {
            self.trigger_volcano_multipliers(&mut ev);
        }

        // Roll every empty cell
        let mut landed_any = false;
        for i in 0..9 {
            if self.grid[i].symbol == SYM_EMPTY {
                let existing_mult = self.grid[i].volcano_mult;
                let mut rolled = self.roll_bonus_symbol(is_ultra);
                rolled.volcano_mult = existing_mult;
                if rolled.symbol != SYM_EMPTY {
                    rolled.locked = true;
                    rolled.just_landed = true;
                    landed_any = true;
                }
                self.grid[i] = rolled;
            }
        }

        // Process any newly landed Coin Collect symbols immediately
        if landed_any {
            self.process_newly_landed_collects(&mut ev);
            self.respins_left = self.cfg.base_respins;
        } else {
            self.respins_left = self.respins_left.saturating_sub(1);
        }

        let filled_count = self.grid.iter().filter(|c| c.symbol != SYM_EMPTY).count();
        let all_filled = filled_count == 9;

        if self.respins_left == 0 || all_filled {
            self.settle_bonus_round(all_filled, &mut ev);
        }

        self.rng.mix_entropy(self.vm.entropy_digest() ^ (filled_count as u64));
        self.last_events = ev;
    }

    fn trigger_volcano_multipliers(&mut self, ev: &mut LastSpinEvents) {
        ev.volcano_erupted = true;
        // 1 to 9 lava balls shoot onto random grid positions, adding +1x each (capped at 9x)
        let strikes_count = self.rng.weighted_index(&self.cfg.volcano_hits_w) + 1;
        for _ in 0..strikes_count {
            let pos = self.rng.range_u32(9) as usize;
            if self.grid[pos].volcano_mult < 9 {
                self.grid[pos].volcano_mult += 1;
            }
            ev.volcano_strikes.push(pos as u8);
        }
    }

    fn cell_effective_value(&mut self, cell: &GridCell) -> u64 {
        if cell.symbol == SYM_EMPTY || cell.symbol == SYM_MYSTERY || cell.symbol == SYM_MYSTERY_JP {
            return 0;
        }
        let is_flat = if cell.symbol == SYM_COLLECT { 1u64 } else { 0u64 };
        self.vm.exec_sealed(
            vault::VM_PROG_CELL_PAYOUT,
            vault::VM_PROG_CELL_PAYOUT_TAG,
            &[
                self.active_bonus_bet,
                cell.base_mult,
                cell.volcano_mult as u64,
                is_flat,
                cell.collected_coins,
            ],
        )
    }

    fn process_newly_landed_collects(&mut self, ev: &mut LastSpinEvents) {
        let mut collect_indices = Vec::new();
        for i in 0..9 {
            if self.grid[i].symbol == SYM_COLLECT && self.grid[i].just_landed && self.grid[i].collected_coins == 0 {
                collect_indices.push(i);
            }
        }
        for c_idx in collect_indices {
            let mut gathered: u64 = 0;
            for j in 0..9 {
                if j == c_idx { continue; }
                let cell_copy = self.grid[j];
                gathered = gathered.saturating_add(self.cell_effective_value(&cell_copy));
            }
            // Apply the collect cell's own Volcano Multiplier if already boosted
            let own_mult = self.grid[c_idx].volcano_mult.max(1) as u64;
            self.grid[c_idx].collected_coins = gathered.saturating_mul(own_mult);
            ev.collect_triggered = true;
        }
    }

    fn settle_bonus_round(&mut self, all_filled: bool, ev: &mut LastSpinEvents) {
        // 1. Reveal all Mystery and Mystery Jackpot symbols
        let mut revealed_collects = Vec::new();
        for i in 0..9 {
            if self.grid[i].symbol == SYM_MYSTERY {
                ev.mystery_revealed = true;
                self.grid[i].revealed_from = SYM_MYSTERY;
                let pick = self.rng.weighted_index(&self.cfg.mystery_weights);
                match pick {
                    0 => {
                        self.grid[i].symbol = SYM_GOLD_COIN;
                        self.grid[i].base_mult = (self.rng.weighted_index(&self.cfg.gold_val_weights) + 1) as u64;
                    }
                    1 => {
                        self.grid[i].symbol = SYM_MINI;
                        self.grid[i].base_mult = self.cfg.mini_mult;
                    }
                    2 => {
                        self.grid[i].symbol = SYM_MINOR;
                        self.grid[i].base_mult = self.cfg.minor_mult;
                    }
                    3 => {
                        self.grid[i].symbol = SYM_MAJOR;
                        self.grid[i].base_mult = self.cfg.major_mult;
                    }
                    _ => {
                        self.grid[i].symbol = SYM_COLLECT;
                        self.grid[i].base_mult = 0;
                        revealed_collects.push(i);
                    }
                }
            } else if self.grid[i].symbol == SYM_MYSTERY_JP {
                ev.mystery_revealed = true;
                self.grid[i].revealed_from = SYM_MYSTERY_JP;
                let pick = self.rng.weighted_index(&self.cfg.myst_jp_weights);
                match pick {
                    0 => {
                        self.grid[i].symbol = SYM_MINI;
                        self.grid[i].base_mult = self.cfg.mini_mult;
                    }
                    1 => {
                        self.grid[i].symbol = SYM_MINOR;
                        self.grid[i].base_mult = self.cfg.minor_mult;
                    }
                    _ => {
                        self.grid[i].symbol = SYM_MAJOR;
                        self.grid[i].base_mult = self.cfg.major_mult;
                    }
                }
            }
        }

        // 2. Execute any Coin Collect symbols revealed from Mystery
        for c_idx in revealed_collects {
            let mut gathered: u64 = 0;
            for j in 0..9 {
                if j == c_idx { continue; }
                let cell_copy = self.grid[j];
                gathered = gathered.saturating_add(self.cell_effective_value(&cell_copy));
            }
            let own_mult = self.grid[c_idx].volcano_mult.max(1) as u64;
            self.grid[c_idx].collected_coins = gathered.saturating_mul(own_mult);
            ev.collect_triggered = true;
        }

        // 3. Sum all 9 cells via LavaVM
        let mut total_payout: u64 = 0;
        for i in 0..9 {
            let cell_copy = self.grid[i];
            total_payout = total_payout.saturating_add(self.cell_effective_value(&cell_copy));
        }

        // 4. Grand Jackpot (500x bet, unmultiplied) if all 9 cells filled
        if all_filled {
            let grand = self.active_bonus_bet.saturating_mul(self.cfg.grand_mult);
            total_payout = total_payout.saturating_add(grand);
            ev.grand_jackpot_won = true;
            ev.grand_jackpot_coins = grand;
            self.grand_jackpots_won += 1;
        }

        // 5. Credit winnings & update stats
        self.balance = self.balance.saturating_add(total_payout);
        self.total_won = self.total_won.saturating_add(total_payout);
        self.last_win_coins = total_payout;

        let win_mult = if self.active_bonus_bet > 0 {
            total_payout / self.active_bonus_bet
        } else {
            0
        };
        if total_payout > self.biggest_win_coins {
            self.biggest_win_coins = total_payout;
        }
        if win_mult > self.biggest_win_mult {
            self.biggest_win_mult = win_mult;
        }

        ev.win_coins = total_payout;
        ev.win_mult = win_mult;
        ev.bonus_ended = true;

        // 6. Award XP via LavaVM
        self.grant_xp(25, true, win_mult, ev);

        // 7. Return to Base Mode (keep final grid visible for UI celebration; Sticky Coins clear on next base spin)
        self.mode = GameMode::Base;
        self.respins_left = 0;
        for cell in &mut self.grid {
            cell.locked = false;
            if cell.symbol == SYM_STICKY_COIN {
                // Convert finished sticky coin to regular gold visual so it won't carry into next base spin
                cell.symbol = SYM_GOLD_COIN;
            }
        }

        // 8. Check Campaign Level goal & spin budget
        if self.active_level > 0 && self.level_status == LevelStatus::Playing {
            self.level_earned = self.level_earned.saturating_add(total_payout);
            let goal = self.cfg.campaign_levels[(self.active_level - 1) as usize].goal_coins;
            if self.level_earned >= goal {
                self.complete_active_level(ev);
            } else if self.level_spins_left == 0 {
                self.level_status = LevelStatus::Lost;
                ev.level_lost_now = true;
            }
        }
    }

    fn complete_active_level(&mut self, ev: &mut LastSpinEvents) {
        let lvl = self.active_level;
        if lvl == 0 || lvl > self.cfg.max_levels {
            return;
        }
        let spec = self.cfg.campaign_levels[(lvl - 1) as usize].clone();
        self.level_status = LevelStatus::Won;
        self.completed_levels_mask |= 1u32 << (lvl - 1);
        if lvl < self.cfg.max_levels && self.max_unlocked_level <= lvl {
            self.max_unlocked_level = lvl + 1;
        }
        self.balance = self.balance.saturating_add(spec.reward_coins);
        ev.level_completed_now = true;
        ev.level_reward_coins = spec.reward_coins;
    }

    fn grant_xp(&mut self, base_xp: u64, is_bonus: bool, win_mult: u64, ev: &mut LastSpinEvents) {
        let gained = self.vm.exec_sealed(
            vault::VM_PROG_XP_GAIN,
            vault::VM_PROG_XP_GAIN_TAG,
            &[
                base_xp,
                self.upgrade_tiers[3] as u64,
                if is_bonus { 1 } else { 0 },
                win_mult,
            ],
        );
        self.xp = self.xp.saturating_add(gained);
        ev.xp_gained = ev.xp_gained.saturating_add(gained);

        let old_rank = self.player_rank;
        while (self.player_rank as usize) < self.cfg.xp_ranks.len()
            && self.xp >= self.cfg.xp_ranks[self.player_rank as usize]
        {
            self.player_rank += 1;
        }
        if self.player_rank > old_rank {
            ev.ranked_up = true;
        }
    }

    fn roll_base_symbol(&mut self) -> GridCell {
        let sym = self.rng.weighted_index(&self.cfg.base_weights) as u8;
        self.make_cell_for_symbol(sym)
    }

    fn roll_bonus_symbol(&mut self, is_ultra: bool) -> GridCell {
        let sym = if is_ultra {
            self.rng.weighted_index(&self.cfg.ultra_weights) as u8
        } else {
            self.rng.weighted_index(&self.cfg.bonus_weights) as u8
        };
        self.make_cell_for_symbol(sym)
    }

    fn roll_guaranteed_bonus_symbol(&mut self, is_ultra: bool) -> GridCell {
        let weights = if is_ultra {
            &self.cfg.ultra_weights[1..]
        } else {
            &self.cfg.bonus_weights[1..]
        };
        let sym = (self.rng.weighted_index(weights) + 1) as u8;
        self.make_cell_for_symbol(sym)
    }

    fn make_cell_for_symbol(&mut self, sym: u8) -> GridCell {
        let mut cell = GridCell::empty();
        cell.symbol = sym;
        match sym {
            SYM_GOLD_COIN => {
                cell.base_mult = (self.rng.weighted_index(&self.cfg.gold_val_weights) + 1) as u64;
            }
            SYM_STICKY_COIN => {
                cell.base_mult = (self.rng.weighted_index(&self.cfg.sticky_val_weights) + 5) as u64;
            }
            SYM_MINI => cell.base_mult = self.cfg.mini_mult,
            SYM_MINOR => cell.base_mult = self.cfg.minor_mult,
            SYM_MAJOR => cell.base_mult = self.cfg.major_mult,
            _ => cell.base_mult = 0,
        }
        cell
    }

    /// Runs an isolated Monte Carlo simulation of `spin_count` Coin Volcano spins
    /// at the player's current bet without touching player state.
    pub fn run_monte_carlo(&mut self, spin_count: u32) -> String {
        let spins = spin_count.clamp(100, 10_000);
        let bet = self.current_bet();

        let mut sim = VolcanixEngine {
            cfg: self.cfg.clone(),
            vm: LavaVm::new(),
            rng: VolcanicRng::from_seed(self.rng.next_u64()),
            balance: u64::MAX / 4,
            bet_index: self.bet_index,
            xp: 0,
            player_rank: 1,
            max_unlocked_level: 20,
            completed_levels_mask: 0,
            upgrade_tiers: self.upgrade_tiers,
            owned_cosmetics_mask: 1,
            selected_cosmetic: 0,
            disclaimer_accepted: true,
            total_spins: 0,
            total_wagered: 0,
            total_won: 0,
            bonuses_triggered: 0,
            ultra_bonuses_triggered: 0,
            grand_jackpots_won: 0,
            biggest_win_coins: 0,
            biggest_win_mult: 0,
            refills_claimed: 0,
            mode: GameMode::Base,
            grid: [GridCell::empty(); 9],
            respins_left: 0,
            volcano_meter: 0,
            active_level: 0,
            level_status: LevelStatus::FreePlay,
            level_earned: 0,
            level_spins_left: 0,
            active_bonus_bet: bet,
            last_win_coins: 0,
            last_events: LastSpinEvents::default(),
        };

        for _ in 0..spins {
            sim.spin_base();
            while sim.mode != GameMode::Base {
                sim.spin_bonus_respin();
            }
        }

        let rtp = if sim.total_wagered > 0 {
            (sim.total_won as f64) * 100.0 / (sim.total_wagered as f64)
        } else {
            0.0
        };

        format!(
            concat!(
                "{{",
                "\"spins\":{},",
                "\"bet\":{},",
                "\"total_wagered\":{},",
                "\"total_won\":{},",
                "\"empirical_rtp_pct\":{:.2},",
                "\"bonuses_triggered\":{},",
                "\"ultra_bonuses_triggered\":{},",
                "\"grand_jackpots_won\":{},",
                "\"biggest_win_coins\":{},",
                "\"biggest_win_mult\":{}",
                "}}"
            ),
            spins,
            bet,
            sim.total_wagered,
            sim.total_won,
            rtp,
            sim.bonuses_triggered,
            sim.ultra_bonuses_triggered,
            sim.grand_jackpots_won,
            sim.biggest_win_coins,
            sim.biggest_win_mult
        )
    }

    // ---- Tamper-Resistant Binary Profile Codec ----
    pub fn export_sealed_profile(&self) -> String {
        let mut buf = Vec::with_capacity(140);
        buf.push(1u8); // version
        buf.push(if self.disclaimer_accepted { 1 } else { 0 });
        buf.extend_from_slice(&self.balance.to_le_bytes());
        buf.extend_from_slice(&(self.bet_index as u32).to_le_bytes());
        buf.extend_from_slice(&self.xp.to_le_bytes());
        buf.extend_from_slice(&self.player_rank.to_le_bytes());
        buf.extend_from_slice(&self.max_unlocked_level.to_le_bytes());
        buf.extend_from_slice(&self.completed_levels_mask.to_le_bytes());
        for t in self.upgrade_tiers {
            buf.extend_from_slice(&t.to_le_bytes());
        }
        buf.extend_from_slice(&self.owned_cosmetics_mask.to_le_bytes());
        buf.extend_from_slice(&self.selected_cosmetic.to_le_bytes());
        buf.extend_from_slice(&self.total_spins.to_le_bytes());
        buf.extend_from_slice(&self.total_wagered.to_le_bytes());
        buf.extend_from_slice(&self.total_won.to_le_bytes());
        buf.extend_from_slice(&self.bonuses_triggered.to_le_bytes());
        buf.extend_from_slice(&self.ultra_bonuses_triggered.to_le_bytes());
        buf.extend_from_slice(&self.grand_jackpots_won.to_le_bytes());
        buf.extend_from_slice(&self.biggest_win_coins.to_le_bytes());
        buf.extend_from_slice(&self.biggest_win_mult.to_le_bytes());
        buf.extend_from_slice(&self.refills_claimed.to_le_bytes());
        buf.extend_from_slice(&self.volcano_meter.to_le_bytes());
        seal_profile_hex(&buf)
    }

    pub fn import_sealed_profile(&mut self, hex: &str) -> bool {
        let Some(buf) = unseal_profile_hex(hex) else {
            return false;
        };
        if buf.len() < 126 || buf[0] != 1 {
            return false;
        }
        let mut p = 1usize;
        let read_u8 = |b: &[u8], off: &mut usize| -> u8 {
            let v = b[*off];
            *off += 1;
            v
        };
        let read_u32 = |b: &[u8], off: &mut usize| -> u32 {
            let mut a = [0u8; 4];
            a.copy_from_slice(&b[*off..*off + 4]);
            *off += 4;
            u32::from_le_bytes(a)
        };
        let read_u64 = |b: &[u8], off: &mut usize| -> u64 {
            let mut a = [0u8; 8];
            a.copy_from_slice(&b[*off..*off + 8]);
            *off += 8;
            u64::from_le_bytes(a)
        };

        self.disclaimer_accepted = read_u8(&buf, &mut p) != 0;
        self.balance = read_u64(&buf, &mut p);
        self.bet_index = (read_u32(&buf, &mut p) as usize).min(self.cfg.bets.len().saturating_sub(1));
        self.xp = read_u64(&buf, &mut p);
        self.player_rank = read_u32(&buf, &mut p).clamp(1, self.cfg.max_ranks);
        self.max_unlocked_level = read_u32(&buf, &mut p).clamp(1, self.cfg.max_levels);
        self.completed_levels_mask = read_u32(&buf, &mut p);
        for i in 0..4 {
            self.upgrade_tiers[i] = read_u32(&buf, &mut p).min(self.cfg.max_upgrade_tiers);
        }
        self.owned_cosmetics_mask = read_u32(&buf, &mut p) | 1;
        self.selected_cosmetic = read_u32(&buf, &mut p).min(5);
        self.total_spins = read_u64(&buf, &mut p);
        self.total_wagered = read_u64(&buf, &mut p);
        self.total_won = read_u64(&buf, &mut p);
        self.bonuses_triggered = read_u64(&buf, &mut p);
        self.ultra_bonuses_triggered = read_u64(&buf, &mut p);
        self.grand_jackpots_won = read_u64(&buf, &mut p);
        self.biggest_win_coins = read_u64(&buf, &mut p);
        self.biggest_win_mult = read_u64(&buf, &mut p);
        self.refills_claimed = read_u64(&buf, &mut p);
        self.volcano_meter = read_u32(&buf, &mut p);
        self.active_bonus_bet = self.current_bet();
        true
    }

    // ---- Full State Snapshot JSON ----
    pub fn to_state_json(&mut self) -> String {
        let bet = self.current_bet();
        let meter_max = self.meter_target();
        let refill_amt = self.refill_amount();
        let next_rank_xp = if (self.player_rank as usize) < self.cfg.xp_ranks.len() {
            self.cfg.xp_ranks[self.player_rank as usize]
        } else {
            *self.cfg.xp_ranks.last().unwrap_or(&0)
        };
        let curr_rank_xp = self.cfg.xp_ranks[(self.player_rank.saturating_sub(1)) as usize];

        let mut bets_json = String::new();
        for (i, &b) in self.cfg.bets.iter().enumerate() {
            if i > 0 { bets_json.push(','); }
            bets_json.push_str(&b.to_string());
        }

        let mut grid_json = String::new();
        for i in 0..9 {
            if i > 0 { grid_json.push(','); }
            let c = self.grid[i];
            let display_coins = if c.symbol == SYM_COLLECT {
                c.collected_coins
            } else if c.symbol == SYM_GOLD_COIN || c.symbol == SYM_STICKY_COIN || c.symbol == SYM_MINI || c.symbol == SYM_MINOR || c.symbol == SYM_MAJOR {
                let ref_bet = if self.mode == GameMode::Base { bet } else { self.active_bonus_bet };
                ref_bet.saturating_mul(c.base_mult).saturating_mul(c.volcano_mult.max(1) as u64)
            } else {
                0
            };
            grid_json.push_str(&format!(
                concat!(
                    "{{\"index\":{},\"symbol\":{},\"base_mult\":{},\"volcano_mult\":{},",
                    "\"display_coins\":{},\"locked\":{},\"just_landed\":{},\"revealed_from\":{}}}"
                ),
                i, c.symbol, c.base_mult, c.volcano_mult, display_coins, c.locked, c.just_landed, c.revealed_from
            ));
        }

        let mut levels_json = String::new();
        for spec in &self.cfg.campaign_levels {
            if spec.level > 1 { levels_json.push(','); }
            let unlocked = spec.level <= self.max_unlocked_level;
            let completed = (self.completed_levels_mask & (1u32 << (spec.level - 1))) != 0;
            levels_json.push_str(&format!(
                "{{\"level\":{},\"goal_coins\":{},\"spin_budget\":{},\"reward_coins\":{},\"unlocked\":{},\"completed\":{}}}",
                spec.level,
                spec.goal_coins,
                spec.spin_budget + self.upgrade_tiers[2] * 2,
                spec.reward_coins,
                unlocked,
                completed
            ));
        }

        let mut upgrades_json = String::new();
        for tid in 0..4 {
            if tid > 0 { upgrades_json.push(','); }
            let price = self.upgrade_price(tid);
            upgrades_json.push_str(&format!(
                "{{\"id\":{},\"tier\":{},\"max_tier\":{},\"next_cost\":{}}}",
                tid, self.upgrade_tiers[tid], self.cfg.max_upgrade_tiers, price
            ));
        }

        let mut cosmetics_json = String::new();
        for &(cid, cost) in &self.cfg.cosmetic_specs {
            if cid > 0 { cosmetics_json.push(','); }
            let owned = (self.owned_cosmetics_mask & (1u32 << cid)) != 0;
            let selected = self.selected_cosmetic == cid;
            cosmetics_json.push_str(&format!(
                "{{\"id\":{},\"cost\":{},\"owned\":{},\"selected\":{}}}",
                cid, cost, owned, selected
            ));
        }

        let mut strikes_json = String::new();
        for (i, &s) in self.last_events.volcano_strikes.iter().enumerate() {
            if i > 0 { strikes_json.push(','); }
            strikes_json.push_str(&s.to_string());
        }

        let active_goal = if self.active_level > 0 {
            self.cfg.campaign_levels[(self.active_level - 1) as usize].goal_coins
        } else {
            0
        };
        let active_reward = if self.active_level > 0 {
            self.cfg.campaign_levels[(self.active_level - 1) as usize].reward_coins
        } else {
            0
        };

        let mode_str = match self.mode {
            GameMode::Base => "base",
            GameMode::Bonus => "bonus",
            GameMode::UltraBonus => "ultra_bonus",
        };
        let level_status_str = match self.level_status {
            LevelStatus::FreePlay => "free_play",
            LevelStatus::Playing => "playing",
            LevelStatus::Won => "won",
            LevelStatus::Lost => "lost",
        };

        let actual_rtp = if self.total_wagered > 0 {
            (self.total_won as f64) * 100.0 / (self.total_wagered as f64)
        } else {
            0.0
        };

        let ref_bet = if self.mode == GameMode::Base { bet } else { self.active_bonus_bet };
        let ev = &self.last_events;

        format!(
            concat!(
                "{{",
                "\"balance\":{},",
                "\"bet\":{},",
                "\"bet_index\":{},",
                "\"bets\":[{}],",
                "\"buy_bonus_cost\":{},",
                "\"buy_ultra_cost\":{},",
                "\"jackpots\":{{\"mini\":{},\"minor\":{},\"major\":{},\"grand\":{}}},",
                "\"mode\":\"{}\",",
                "\"respins_left\":{},",
                "\"volcano_meter\":{},",
                "\"volcano_meter_max\":{},",
                "\"last_win_coins\":{},",
                "\"grid\":[{}],",
                "\"xp\":{},",
                "\"player_rank\":{},",
                "\"max_rank\":{},",
                "\"curr_rank_xp\":{},",
                "\"next_rank_xp\":{},",
                "\"refill_amount\":{},",
                "\"disclaimer_accepted\":{},",
                "\"active_level\":{},",
                "\"level_status\":\"{}\",",
                "\"level_goal\":{},",
                "\"level_earned\":{},",
                "\"level_spins_left\":{},",
                "\"level_reward\":{},",
                "\"max_unlocked_level\":{},",
                "\"levels\":[{}],",
                "\"upgrades\":[{}],",
                "\"cosmetics\":[{}],",
                "\"selected_cosmetic\":{},",
                "\"stats\":{{",
                "\"total_spins\":{},\"total_wagered\":{},\"total_won\":{},\"actual_rtp_pct\":{:.2},",
                "\"bonuses_triggered\":{},\"ultra_bonuses_triggered\":{},\"grand_jackpots_won\":{},",
                "\"biggest_win_coins\":{},\"biggest_win_mult\":{},\"refills_claimed\":{}",
                "}},",
                "\"events\":{{",
                "\"action\":\"{}\",\"ok\":{},\"error_code\":\"{}\",\"win_coins\":{},\"win_mult\":{},",
                "\"grand_jackpot_won\":{},\"grand_jackpot_coins\":{},\"bonus_triggered\":{},",
                "\"ultra_bonus_triggered\":{},\"bonus_ended\":{},\"volcano_erupted\":{},",
                "\"volcano_strikes\":[{}],\"collect_triggered\":{},\"mystery_revealed\":{},",
                "\"sticky_cleared_on_bet_change\":{},\"xp_gained\":{},\"ranked_up\":{},",
                "\"level_completed_now\":{},\"level_reward_coins\":{},\"level_lost_now\":{}",
                "}}",
                "}}"
            ),
            self.balance,
            bet,
            self.bet_index,
            bets_json,
            bet.saturating_mul(self.cfg.buy_bonus_mult),
            bet.saturating_mul(self.cfg.buy_ultra_mult),
            ref_bet.saturating_mul(self.cfg.mini_mult),
            ref_bet.saturating_mul(self.cfg.minor_mult),
            ref_bet.saturating_mul(self.cfg.major_mult),
            ref_bet.saturating_mul(self.cfg.grand_mult),
            mode_str,
            self.respins_left,
            self.volcano_meter,
            meter_max,
            self.last_win_coins,
            grid_json,
            self.xp,
            self.player_rank,
            self.cfg.max_ranks,
            curr_rank_xp,
            next_rank_xp,
            refill_amt,
            self.disclaimer_accepted,
            self.active_level,
            level_status_str,
            active_goal,
            self.level_earned,
            self.level_spins_left,
            active_reward,
            self.max_unlocked_level,
            levels_json,
            upgrades_json,
            cosmetics_json,
            self.selected_cosmetic,
            self.total_spins,
            self.total_wagered,
            self.total_won,
            actual_rtp,
            self.bonuses_triggered,
            self.ultra_bonuses_triggered,
            self.grand_jackpots_won,
            self.biggest_win_coins,
            self.biggest_win_mult,
            self.refills_claimed,
            ev.action,
            ev.ok,
            ev.error_code,
            ev.win_coins,
            ev.win_mult,
            ev.grand_jackpot_won,
            ev.grand_jackpot_coins,
            ev.bonus_triggered,
            ev.ultra_bonus_triggered,
            ev.bonus_ended,
            ev.volcano_erupted,
            strikes_json,
            ev.collect_triggered,
            ev.mystery_revealed,
            ev.sticky_cleared_on_bet_change,
            ev.xp_gained,
            ev.ranked_up,
            ev.level_completed_now,
            ev.level_reward_coins,
            ev.level_lost_now
        )
    }
}
