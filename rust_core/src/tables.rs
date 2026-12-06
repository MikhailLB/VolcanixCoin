use crate::crypto::{unseal_u32_vec, unseal_u64_vec, vault};

#[derive(Clone, Debug)]
pub struct SealedConfig {
    pub bets: Vec<u64>,
    pub starting_coins: u64,
    pub mini_mult: u64,
    pub minor_mult: u64,
    pub major_mult: u64,
    pub grand_mult: u64,
    pub buy_bonus_mult: u64,
    pub buy_ultra_mult: u64,
    pub base_respins: u32,
    pub base_meter_max: u32,
    pub base_refill_coins: u64,
    pub rtp_bps: u64,
    pub max_levels: u32,
    pub max_ranks: u32,
    pub max_upgrade_tiers: u32,

    pub base_weights: Vec<u32>,
    pub bonus_weights: Vec<u32>,
    pub ultra_weights: Vec<u32>,
    pub gold_val_weights: Vec<u32>,
    pub sticky_val_weights: Vec<u32>,
    pub mystery_weights: Vec<u32>,
    pub myst_jp_weights: Vec<u32>,
    pub volcano_hits_w: Vec<u32>,
    pub feat_bps: Vec<u32>,

    pub campaign_levels: Vec<LevelSpec>,
    pub xp_ranks: Vec<u64>,
    pub upgrade_specs: Vec<(u64, u64)>, // (base_cost, growth_pct)
    pub cosmetic_specs: Vec<(u32, u64)>, // (id, cost)
}

#[derive(Clone, Debug)]
pub struct LevelSpec {
    pub level: u32,
    pub goal_coins: u64,
    pub spin_budget: u32,
    pub reward_coins: u64,
    pub recommended_bet_idx: u32,
}

impl SealedConfig {
    pub fn load() -> Self {
        let bets = unseal_u64_vec(vault::BLOB_BETS, vault::BLOB_BETS_TAG);
        let c = unseal_u64_vec(vault::BLOB_CORE_CONSTS, vault::BLOB_CORE_CONSTS_TAG);
        let base_weights = unseal_u32_vec(vault::BLOB_BASE_WEIGHTS, vault::BLOB_BASE_WEIGHTS_TAG);
        let bonus_weights = unseal_u32_vec(vault::BLOB_BONUS_WEIGHTS, vault::BLOB_BONUS_WEIGHTS_TAG);
        let ultra_weights = unseal_u32_vec(vault::BLOB_ULTRA_WEIGHTS, vault::BLOB_ULTRA_WEIGHTS_TAG);
        let gold_val_weights = unseal_u32_vec(vault::BLOB_GOLD_VAL_W, vault::BLOB_GOLD_VAL_W_TAG);
        let sticky_val_weights = unseal_u32_vec(vault::BLOB_STICKY_VAL_W, vault::BLOB_STICKY_VAL_W_TAG);
        let mystery_weights = unseal_u32_vec(vault::BLOB_MYSTERY_W, vault::BLOB_MYSTERY_W_TAG);
        let myst_jp_weights = unseal_u32_vec(vault::BLOB_MYST_JP_W, vault::BLOB_MYST_JP_W_TAG);
        let volcano_hits_w = unseal_u32_vec(vault::BLOB_VOLCANO_HITS_W, vault::BLOB_VOLCANO_HITS_W_TAG);
        let feat_bps = unseal_u32_vec(vault::BLOB_FEAT_BPS, vault::BLOB_FEAT_BPS_TAG);

        let lvl_raw = unseal_u64_vec(vault::BLOB_CAMPAIGN_LVLS, vault::BLOB_CAMPAIGN_LVLS_TAG);
        let mut campaign_levels = Vec::with_capacity(20);
        for i in 0..(lvl_raw.len() / 4) {
            campaign_levels.push(LevelSpec {
                level: (i + 1) as u32,
                goal_coins: lvl_raw[i * 4],
                spin_budget: lvl_raw[i * 4 + 1] as u32,
                reward_coins: lvl_raw[i * 4 + 2],
                recommended_bet_idx: lvl_raw[i * 4 + 3] as u32,
            });
        }

        let xp_ranks = unseal_u64_vec(vault::BLOB_XP_RANKS, vault::BLOB_XP_RANKS_TAG);

        let up_raw = unseal_u64_vec(vault::BLOB_SHOP_UPGRADES, vault::BLOB_SHOP_UPGRADES_TAG);
        let mut upgrade_specs = Vec::with_capacity(4);
        for i in 0..(up_raw.len() / 2) {
            upgrade_specs.push((up_raw[i * 2], up_raw[i * 2 + 1]));
        }

        let cos_raw = unseal_u64_vec(vault::BLOB_COSMETICS, vault::BLOB_COSMETICS_TAG);
        let mut cosmetic_specs = Vec::with_capacity(6);
        for i in 0..(cos_raw.len() / 2) {
            cosmetic_specs.push((cos_raw[i * 2] as u32, cos_raw[i * 2 + 1]));
        }

        Self {
            bets,
            starting_coins: c[0],
            mini_mult: c[1],
            minor_mult: c[2],
            major_mult: c[3],
            grand_mult: c[4],
            buy_bonus_mult: c[5],
            buy_ultra_mult: c[6],
            base_respins: c[7] as u32,
            base_meter_max: c[8] as u32,
            base_refill_coins: c[9],
            rtp_bps: c[10],
            max_levels: c[11] as u32,
            max_ranks: c[12] as u32,
            max_upgrade_tiers: c[13] as u32,
            base_weights,
            bonus_weights,
            ultra_weights,
            gold_val_weights,
            sticky_val_weights,
            mystery_weights,
            myst_jp_weights,
            volcano_hits_w,
            feat_bps,
            campaign_levels,
            xp_ranks,
            upgrade_specs,
            cosmetic_specs,
        }
    }

    pub fn probability_tables_json(&self) -> String {
        let base_sum: u32 = self.base_weights.iter().sum();
        let bonus_sum: u32 = self.bonus_weights.iter().sum();
        let ultra_sum: u32 = self.ultra_weights.iter().sum();
        let gold_sum: u32 = self.gold_val_weights.iter().sum();
        let sticky_sum: u32 = self.sticky_val_weights.iter().sum();
        let vol_sum: u32 = self.volcano_hits_w.iter().sum();

        let sym_keys = [
            "empty",
            "gold_coin",
            "sticky_coin",
            "mini_jackpot",
            "minor_jackpot",
            "major_jackpot",
            "mystery",
            "mystery_jackpot",
            "coin_collect",
        ];

        let mut sym_rows = String::new();
        for i in 0..9 {
            if i > 0 { sym_rows.push(','); }
            let bp = (self.base_weights[i] as f64) * 100.0 / (base_sum.max(1) as f64);
            let bop = (self.bonus_weights[i] as f64) * 100.0 / (bonus_sum.max(1) as f64);
            let up = (self.ultra_weights[i] as f64) * 100.0 / (ultra_sum.max(1) as f64);
            sym_rows.push_str(&format!(
                "{{\"id\":{},\"key\":\"{}\",\"base_pct\":{:.2},\"bonus_pct\":{:.2},\"ultra_pct\":{:.2}}}",
                i, sym_keys[i], bp, bop, up
            ));
        }

        let mut gold_rows = String::new();
        for (i, &w) in self.gold_val_weights.iter().enumerate() {
            if i > 0 { gold_rows.push(','); }
            let pct = (w as f64) * 100.0 / (gold_sum.max(1) as f64);
            gold_rows.push_str(&format!("{{\"mult\":{},\"pct\":{:.1}}}", i + 1, pct));
        }

        let mut sticky_rows = String::new();
        for (i, &w) in self.sticky_val_weights.iter().enumerate() {
            if i > 0 { sticky_rows.push(','); }
            let pct = (w as f64) * 100.0 / (sticky_sum.max(1) as f64);
            sticky_rows.push_str(&format!("{{\"mult\":{},\"pct\":{:.1}}}", i + 5, pct));
        }

        let mut vol_rows = String::new();
        for (i, &w) in self.volcano_hits_w.iter().enumerate() {
            if i > 0 { vol_rows.push(','); }
            let pct = (w as f64) * 100.0 / (vol_sum.max(1) as f64);
            vol_rows.push_str(&format!("{{\"strikes\":{},\"pct\":{:.1}}}", i + 1, pct));
        }

        let non_empty_base = (base_sum - self.base_weights[0]) as f64 / (base_sum.max(1) as f64);
        let natural_bonus_pct = non_empty_base.powi(3) * 100.0;

        format!(
            concat!(
                "{{",
                "\"theoretical_rtp_pct\":{:.2},",
                "\"grid_size\":\"3x3\",",
                "\"respins_initial\":{},",
                "\"natural_middle_row_trigger_pct\":{:.2},",
                "\"ultra_upgrade_pct\":{:.1},",
                "\"volcano_mult_bonus_pct\":{:.1},",
                "\"volcano_mult_ultra_pct\":{:.1},",
                "\"buy_bonus_cost_mult\":{},",
                "\"buy_ultra_cost_mult\":{},",
                "\"jackpots\":[",
                "{{\"key\":\"mini\",\"mult\":{},\"trigger\":\"symbol\"}},",
                "{{\"key\":\"minor\",\"mult\":{},\"trigger\":\"symbol\"}},",
                "{{\"key\":\"major\",\"mult\":{},\"trigger\":\"symbol\"}},",
                "{{\"key\":\"grand\",\"mult\":{},\"trigger\":\"full_grid\"}}",
                "],",
                "\"symbols\":[{}],",
                "\"gold_coin_values\":[{}],",
                "\"sticky_coin_values\":[{}],",
                "\"volcano_strikes\":[{}]",
                "}}"
            ),
            (self.rtp_bps as f64) / 100.0,
            self.base_respins,
            natural_bonus_pct,
            (self.feat_bps[0] as f64) / 100.0,
            (self.feat_bps[1] as f64) / 100.0,
            (self.feat_bps[2] as f64) / 100.0,
            self.buy_bonus_mult,
            self.buy_ultra_mult,
            self.mini_mult,
            self.minor_mult,
            self.major_mult,
            self.grand_mult,
            sym_rows,
            gold_rows,
            sticky_rows,
            vol_rows
        )
    }
}
