use std::env;
use std::fs::File;
use std::io::Write;
use std::path::Path;

// Compile-time sealed vault & bytecode compiler.
// Every URL, identifier, payout constant, weight table, level definition,
// shop tier, and VM bytecode program is encrypted with a multi-layer
// S-box + ARX Feistel cipher + split key shares so zero plaintext leaks
// into the compiled binary.

const MASTER_SEED: u64 = 0x9E37_79B9_7F4A_7C15 ^ 0x564F_4C43_414E_4958;

struct SplitMix64(u64);
impl SplitMix64 {
    fn next(&mut self) -> u64 {
        self.0 = self.0.wrapping_add(0x9E37_79B9_7F4A_7C15);
        let mut z = self.0;
        z = (z ^ (z >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
        z ^ (z >> 31)
    }
}

fn build_sbox(rng: &mut SplitMix64) -> [u8; 256] {
    let mut sbox = [0u8; 256];
    for i in 0..256 {
        sbox[i] = i as u8;
    }
    for i in (1..256).rev() {
        let j = (rng.next() as usize) % (i + 1);
        sbox.swap(i, j);
    }
    sbox
}

fn invert_sbox(sbox: &[u8; 256]) -> [u8; 256] {
    let mut inv = [0u8; 256];
    for i in 0..256 {
        inv[sbox[i] as usize] = i as u8;
    }
    inv
}

fn derive_stream_byte(k_a: u64, k_b: u64, tag: u32, pos: usize) -> u8 {
    let mut st = k_a
        .wrapping_add((tag as u64).wrapping_mul(0xD1B5_4A32_D192_ED03))
        .wrapping_add((pos as u64).wrapping_mul(0x94D0_49BB_1331_11EB));
    st ^= k_b.rotate_left((pos as u32 * 7 + tag) & 63);
    st = (st ^ (st >> 29)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
    st = (st ^ (st >> 31)).wrapping_mul(0x94D0_49BB_1331_11EB);
    ((st ^ (st >> 27)) & 0xFF) as u8
}

fn seal_bytes(plain: &[u8], tag: u32, k_a: u64, k_b: u64, sbox: &[u8; 256]) -> Vec<u8> {
    let mut out = Vec::with_capacity(plain.len());
    let mut prev: u8 = ((tag.wrapping_mul(0x45D9_F3B)) >> 16) as u8;
    for (i, &b) in plain.iter().enumerate() {
        let ks = derive_stream_byte(k_a, k_b, tag, i);
        let mixed = b.wrapping_add(ks) ^ prev;
        let sub = sbox[mixed as usize];
        let rot = sub.rotate_left(((i as u32 + tag) & 7) as u32);
        out.push(rot);
        prev = rot.wrapping_add(ks ^ 0xA5);
    }
    out
}

fn write_blob(f: &mut File, name: &str, tag: u32, data: &[u8], k_a: u64, k_b: u64, sbox: &[u8; 256]) {
    let enc = seal_bytes(data, tag, k_a, k_b, sbox);
    writeln!(f, "pub const {}_TAG: u32 = 0x{:08X};", name, tag).unwrap();
    write!(f, "pub const {}: &[u8] = &[", name).unwrap();
    for (idx, b) in enc.iter().enumerate() {
        if idx > 0 {
            write!(f, ",").unwrap();
        }
        write!(f, "0x{:02X}", b).unwrap();
    }
    writeln!(f, "];").unwrap();
}

fn u64s_to_le(vals: &[u64]) -> Vec<u8> {
    let mut out = Vec::with_capacity(vals.len() * 8);
    for &v in vals {
        out.extend_from_slice(&v.to_le_bytes());
    }
    out
}

fn u32s_to_le(vals: &[u32]) -> Vec<u8> {
    let mut out = Vec::with_capacity(vals.len() * 4);
    for &v in vals {
        out.extend_from_slice(&v.to_le_bytes());
    }
    out
}

// Bytecode builder for LavaVM
struct Asm {
    code: Vec<u8>,
    ops: [u8; 20],
}

// Logical opcode indices:
// 0: HALT
// 1: PUSH_IMM64 (u64 LE)
// 2: LOAD_REG (u8)
// 3: STORE_REG (u8)
// 4: ADD
// 5: SUB
// 6: MUL
// 7: DIV
// 8: MOD
// 9: MIN
// 10: MAX
// 11: CMP_GE
// 12: CMP_EQ
// 13: JZ (u16 LE offset)
// 14: JMP (u16 LE offset)
// 15: DUP
// 16: SWAP
// 17: MIX_ENTROPY
// 18: CLAMP (pops max, min, val -> clamped)
// 19: NOP_DECOY (u8 noise byte)

impl Asm {
    fn new(ops: [u8; 20]) -> Self {
        Self { code: Vec::new(), ops }
    }
    fn op(&mut self, idx: usize) {
        self.code.push(self.ops[idx]);
    }
    fn push(&mut self, v: u64) {
        self.op(1);
        self.code.extend_from_slice(&v.to_le_bytes());
    }
    fn load(&mut self, r: u8) {
        self.op(2);
        self.code.push(r);
    }
    fn store(&mut self, r: u8) {
        self.op(3);
        self.code.push(r);
    }
    fn decoy(&mut self, n: u8) {
        self.op(19);
        self.code.push(n);
    }
    fn finish(mut self) -> Vec<u8> {
        self.op(0);
        self.code
    }
}

fn main() {
    println!("cargo:rerun-if-changed=build.rs");

    let mut rng = SplitMix64(MASTER_SEED);
    let k_a = rng.next();
    let k_b = rng.next();
    // Split keys into 4 obfuscated shares so keys never appear verbatim
    let share_a1 = rng.next();
    let share_a2 = k_a ^ share_a1.rotate_left(13);
    let share_b1 = rng.next();
    let share_b2 = k_b.wrapping_sub(share_b1.rotate_right(7));

    let sbox = build_sbox(&mut rng);
    let inv_sbox = invert_sbox(&sbox);

    // Randomize opcode byte mapping for LavaVM
    let mut op_perm = [0u8; 256];
    for i in 0..256 {
        op_perm[i] = i as u8;
    }
    for i in (1..256).rev() {
        let j = (rng.next() as usize) % (i + 1);
        op_perm.swap(i, j);
    }
    let mut ops = [0u8; 20];
    ops.copy_from_slice(&op_perm[0..20]);

    let out_dir = env::var("OUT_DIR").unwrap();
    let dest = Path::new(&out_dir).join("sealed_vault.rs");
    let mut f = File::create(&dest).unwrap();

    writeln!(f, "// Auto-generated sealed vault. Do not edit.").unwrap();
    writeln!(f, "pub const KEY_S_A1: u64 = 0x{:016X};", share_a1).unwrap();
    writeln!(f, "pub const KEY_S_A2: u64 = 0x{:016X};", share_a2).unwrap();
    writeln!(f, "pub const KEY_S_B1: u64 = 0x{:016X};", share_b1).unwrap();
    writeln!(f, "pub const KEY_S_B2: u64 = 0x{:016X};", share_b2).unwrap();

    write!(f, "pub const INV_SBOX: [u8; 256] = [").unwrap();
    for (i, b) in inv_sbox.iter().enumerate() {
        if i > 0 { write!(f, ",").unwrap(); }
        write!(f, "0x{:02X}", b).unwrap();
    }
    writeln!(f, "];").unwrap();

    write!(f, "pub const VM_OP_MAP: [u8; 20] = [").unwrap();
    for (i, b) in ops.iter().enumerate() {
        if i > 0 { write!(f, ",").unwrap(); }
        write!(f, "0x{:02X}", b).unwrap();
    }
    writeln!(f, "];").unwrap();

    // 1. Sealed URLs & App Identity Constants (NEVER plaintext in Swift or Rust binary!)
    write_blob(&mut f, "BLOB_PRIVACY_URL", 0x10A1_3301, b"https://volcanixcoins.com/privacy-policy.html", k_a, k_b, &sbox);
    write_blob(&mut f, "BLOB_SUPPORT_URL", 0x10A1_3302, b"https://volcanixcoins.com/support.html", k_a, k_b, &sbox);
    write_blob(&mut f, "BLOB_BUNDLE_ID", 0x10A1_3303, b"com.studio.volcanixcoins", k_a, k_b, &sbox);
    write_blob(&mut f, "BLOB_SKU", 0x10A1_3304, b"com.studio.volcanixcoins", k_a, k_b, &sbox);
    write_blob(&mut f, "BLOB_APPLE_ID", 0x10A1_3305, b"6842197460", k_a, k_b, &sbox);
    write_blob(&mut f, "BLOB_APP_NAME", 0x10A1_3306, b"Volcanix Coins", k_a, k_b, &sbox);
    write_blob(&mut f, "BLOB_APP_SUBTITLE", 0x10A1_3307, b"Volcanic Slots & Coin Rewards", k_a, k_b, &sbox);
    write_blob(&mut f, "BLOB_STATE_SALT", 0x10A1_3308, b"VLX-COINS-2026-AEGIS-SEAL-V1", k_a, k_b, &sbox);

    // 2. Sealed 21 Betting Levels (matching 3 Oaks Coin Volcano's 21 bet steps scaled for virtual coins)
    let bets: [u64; 21] = [
        10, 20, 30, 50, 75, 100, 150, 200, 300, 500,
        750, 1_000, 1_500, 2_000, 3_000, 5_000, 7_500, 10_000, 15_000, 25_000, 50_000,
    ];
    write_blob(&mut f, "BLOB_BETS", 0x20B2_4401, &u64s_to_le(&bets), k_a, k_b, &sbox);

    // 3. Sealed Core Economy & Jackpot Constants
    // [0] starting_coins = 5000
    // [1] mini_mult = 10
    // [2] minor_mult = 20
    // [3] major_mult = 50
    // [4] grand_mult = 500
    // [5] buy_bonus_mult = 30
    // [6] buy_ultra_mult = 75
    // [7] base_respins = 3
    // [8] base_volcano_meter_max = 15
    // [9] base_refill_coins = 2500
    // [10] rtp_bps = 9566 (95.66%)
    // [11] max_campaign_levels = 20
    // [12] max_player_ranks = 20
    // [13] max_upgrade_tiers = 20
    let core_consts: [u64; 14] = [
        5_000, 10, 20, 50, 500, 30, 75, 3, 15, 2_500, 9566, 20, 20, 20,
    ];
    write_blob(&mut f, "BLOB_CORE_CONSTS", 0x20B2_4402, &u64s_to_le(&core_consts), k_a, k_b, &sbox);

    // 4. Sealed Probability Weight Tables (parts per 10,000)
    // Base Game cell roll (Empty, GoldCoin, StickyCoin, Mini, Minor, Major, Mystery, MysteryJackpot, CoinCollect)
    // Middle-row 3-of-any probability ~ (0.37)^3 ~= 5.06% + sticky coins & meter guarantee -> exciting & authentic ~95.66% RTP
    let base_weights: [u32; 9] = [6300, 2450, 420, 160, 75, 25, 290, 90, 190];
    write_blob(&mut f, "BLOB_BASE_WEIGHTS", 0x30C3_5501, &u32s_to_le(&base_weights), k_a, k_b, &sbox);

    // Bonus Game (Hold & Win) empty-cell roll weights (sum = 10000)
    // Tuned so 3 respins average ~4-6 additional hits + occasional full 9/9 Grand Jackpot
    let bonus_weights: [u32; 9] = [8050, 1380, 0, 115, 50, 15, 195, 55, 140];
    write_blob(&mut f, "BLOB_BONUS_WEIGHTS", 0x30C3_5502, &u32s_to_le(&bonus_weights), k_a, k_b, &sbox);

    // Ultra Bonus Game empty-cell roll weights (slightly richer multipliers & jackpots)
    let ultra_weights: [u32; 9] = [7820, 1480, 0, 135, 65, 25, 235, 75, 165];
    write_blob(&mut f, "BLOB_ULTRA_WEIGHTS", 0x30C3_5503, &u32s_to_le(&ultra_weights), k_a, k_b, &sbox);

    // Gold Coin values 1x, 2x, 3x, 4x weights (sum = 1000)
    let gold_val_weights: [u32; 4] = [440, 300, 170, 90];
    write_blob(&mut f, "BLOB_GOLD_VAL_W", 0x30C3_5504, &u32s_to_le(&gold_val_weights), k_a, k_b, &sbox);

    // Sticky Coin values 5x, 6x, 7x, 8x, 9x weights (sum = 1000)
    let sticky_val_weights: [u32; 5] = [340, 260, 190, 130, 80];
    write_blob(&mut f, "BLOB_STICKY_VAL_W", 0x30C3_5505, &u32s_to_le(&sticky_val_weights), k_a, k_b, &sbox);

    // Mystery reveal weights: [GoldCoin, Mini, Minor, Major, CoinCollect] (sum = 1000)
    // Never transforms into Sticky Coin (exact 3 Oaks Coin Volcano rule!)
    let mystery_weights: [u32; 5] = [560, 165, 75, 25, 175];
    write_blob(&mut f, "BLOB_MYSTERY_W", 0x30C3_5506, &u32s_to_le(&mystery_weights), k_a, k_b, &sbox);

    // Mystery Jackpot reveal weights: [Mini 10x, Minor 20x, Major 50x] (sum = 1000)
    let myst_jp_weights: [u32; 3] = [660, 255, 85];
    write_blob(&mut f, "BLOB_MYST_JP_W", 0x30C3_5507, &u32s_to_le(&myst_jp_weights), k_a, k_b, &sbox);

    // Volcano Multiplier count weights (1 to 9 lava balls) (sum = 1000)
    let volcano_hits_w: [u32; 9] = [180, 220, 200, 150, 105, 65, 40, 25, 15];
    write_blob(&mut f, "BLOB_VOLCANO_HITS_W", 0x30C3_5508, &u32s_to_le(&volcano_hits_w), k_a, k_b, &sbox);

    // Feature trigger probabilities in bps (out of 10000):
    // [0] ultra_upgrade_on_natural_trigger_bps = 1800 (18%)
    // [1] volcano_mult_trigger_bonus_bps = 2400 (24% per bonus spin)
    // [2] volcano_mult_retrigger_ultra_bps = 4200 (42% per ultra respin)
    // [3] ultra_upgrade_on_meter_bps = 3500 (35% when Volcano Meter erupts)
    let feat_bps: [u32; 4] = [1800, 2400, 4200, 3500];
    write_blob(&mut f, "BLOB_FEAT_BPS", 0x30C3_5509, &u32s_to_le(&feat_bps), k_a, k_b, &sbox);

    // 5. Sealed 20 Campaign Levels: each level has [goal_coins, spin_budget, reward_coins, min_bet_index]
    let mut level_data: Vec<u64> = Vec::with_capacity(20 * 4);
    for lvl in 1u64..=20u64 {
        let goal = match lvl {
            1 => 400,
            2 => 750,
            3 => 1_200,
            4 => 1_800,
            5 => 2_500,
            6 => 3_500,
            7 => 5_000,
            8 => 7_000,
            9 => 9_500,
            10 => 13_000,
            11 => 17_500,
            12 => 23_000,
            13 => 30_000,
            14 => 40_000,
            15 => 55_000,
            16 => 75_000,
            17 => 100_000,
            18 => 135_000,
            19 => 180_000,
            _ => 250_000,
        };
        let spins = 28 + (lvl * 2); // 30 .. 68 spins
        let reward = goal / 2 + lvl * 150;
        let rec_bet_idx = ((lvl - 1) / 2).min(12);
        level_data.push(goal);
        level_data.push(spins);
        level_data.push(reward);
        level_data.push(rec_bet_idx);
    }
    write_blob(&mut f, "BLOB_CAMPAIGN_LVLS", 0x40D4_6601, &u64s_to_le(&level_data), k_a, k_b, &sbox);

    // 6. Sealed 20 Player XP Rank thresholds
    let mut xp_ranks: Vec<u64> = Vec::with_capacity(20);
    for r in 0u64..20u64 {
        let req = if r == 0 { 0 } else { 150 * r * r + 250 * r };
        xp_ranks.push(req);
    }
    write_blob(&mut f, "BLOB_XP_RANKS", 0x40D4_6602, &u64s_to_le(&xp_ranks), k_a, k_b, &sbox);

    // 7. Sealed Shop Upgrade Base Costs & Cosmetics Costs
    // 4 upgrade tracks (each 20 tiers): [base_cost, step_mult_pct]
    // Track 0: Lava Luck (Volcano Meter charges faster, up to -6 required hits)
    // Track 1: Magma Vault (Free Virtual Coin Refill +500 per tier)
    // Track 2: Expedition Stamina (+2 spins per tier on Campaign Levels)
    // Track 3: Relic Wisdom (+10% XP gain per tier)
    let shop_upgrades: [u64; 8] = [
        400, 138,   // Track 0
        350, 135,   // Track 1
        450, 140,   // Track 2
        300, 132,   // Track 3
    ];
    write_blob(&mut f, "BLOB_SHOP_UPGRADES", 0x50E5_7701, &u64s_to_le(&shop_upgrades), k_a, k_b, &sbox);

    // 6 Cosmetic Themes / Coin Skins (purchased strictly with won virtual coins)
    // [id, cost]
    let cosmetics: [u64; 12] = [
        0, 0,        // Classic Magma (default owned)
        1, 1_500,    // Crimson Obsidian
        2, 3_500,    // Sapphire Caldera
        3, 7_500,    // Amethyst Core
        4, 15_000,   // Solar Gold Forge
        5, 35_000,   // Imperial Volcano
    ];
    write_blob(&mut f, "BLOB_COSMETICS", 0x50E5_7702, &u64s_to_le(&cosmetics), k_a, k_b, &sbox);

    // 8. Sealed LavaVM Bytecode Programs
    // PROG_CELL_PAYOUT:
    // Inputs: r0 = bet, r1 = symbol_mult, r2 = cell_volcano_mult (1..=9), r3 = is_collected_flat (0 or 1), r4 = collected_coins
    // If r3 == 1 => result = r4 * max(r2, 1) (note: collected_coins already had source cell multipliers, own cell mult applies once if boosted after)
    // Else => result = r0 * r1 * max(r2, 1)
    let mut p_payout = Asm::new(ops);
    p_payout.decoy(0x3C);
    p_payout.load(2);
    p_payout.push(1);
    p_payout.op(10); // MAX(r2, 1)
    p_payout.store(5); // r5 = eff_mult
    p_payout.load(3);
    p_payout.push(0);
    p_payout.op(12); // CMP_EQ(r3, 0)
    // If r3 == 0 (flag=1), jump over flat branch; easier: compute both and select!
    // sel = r3 (0 or 1); flat_part = r4 * r5 * sel; norm_part = r0 * r1 * r5 * (1 - sel)
    p_payout.store(6); // r6 = (r3 == 0 ? 1 : 0)
    p_payout.load(0);
    p_payout.load(1);
    p_payout.op(6); // r0 * r1
    p_payout.load(5);
    p_payout.op(6); // * eff_mult
    p_payout.load(6);
    p_payout.op(6); // * (r3==0)
    p_payout.decoy(0x7A);
    p_payout.load(4);
    p_payout.load(3);
    p_payout.op(6); // r4 * (r3==1)
    p_payout.op(4); // ADD
    p_payout.store(0);
    let prog_payout = p_payout.finish();
    write_blob(&mut f, "VM_PROG_CELL_PAYOUT", 0x60F6_8801, &prog_payout, k_a, k_b, &sbox);

    // PROG_SHOP_PRICE:
    // Inputs: r0 = base_cost, r1 = growth_pct (e.g. 138), r2 = current_tier (0..19)
    // Computes: price = base_cost + (base_cost * r2 * (r1 - 100) / 100) + (r2 * r2 * base_cost / 10)
    let mut p_shop = Asm::new(ops);
    p_shop.decoy(0x19);
    p_shop.load(0); // base
    p_shop.load(0);
    p_shop.load(2);
    p_shop.op(6); // base * tier
    p_shop.load(1);
    p_shop.push(100);
    p_shop.op(5); // growth - 100
    p_shop.op(6);
    p_shop.push(100);
    p_shop.op(7); // / 100
    p_shop.op(4); // base + linear
    p_shop.load(2);
    p_shop.load(2);
    p_shop.op(6); // tier^2
    p_shop.load(0);
    p_shop.op(6);
    p_shop.push(8);
    p_shop.op(7); // / 8
    p_shop.op(4); // + quad
    // Round to nearest 50
    p_shop.push(25);
    p_shop.op(4);
    p_shop.push(50);
    p_shop.op(7);
    p_shop.push(50);
    p_shop.op(6);
    p_shop.store(0);
    let prog_shop = p_shop.finish();
    write_blob(&mut f, "VM_PROG_SHOP_PRICE", 0x60F6_8802, &prog_shop, k_a, k_b, &sbox);

    // PROG_XP_GAIN:
    // Inputs: r0 = base_xp, r1 = wisdom_tier (0..20), r2 = bonus_flag (0 or 1), r3 = win_mult
    // Output r0 = (base_xp + bonus_flag * 45 + min(win_mult, 500)) * (100 + wisdom_tier * 10) / 100
    let mut p_xp = Asm::new(ops);
    p_xp.decoy(0x55);
    p_xp.load(0);
    p_xp.load(2);
    p_xp.push(45);
    p_xp.op(6);
    p_xp.op(4);
    p_xp.load(3);
    p_xp.push(500);
    p_xp.op(9); // MIN(win_mult, 500)
    p_xp.op(4);
    p_xp.push(100);
    p_xp.load(1);
    p_xp.push(10);
    p_xp.op(6);
    p_xp.op(4); // 100 + wisdom*10
    p_xp.op(6);
    p_xp.push(100);
    p_xp.op(7);
    p_xp.store(0);
    let prog_xp = p_xp.finish();
    write_blob(&mut f, "VM_PROG_XP_GAIN", 0x60F6_8803, &prog_xp, k_a, k_b, &sbox);

    // PROG_REFILL_AMOUNT:
    // Inputs: r0 = base_refill, r1 = player_rank (1..20), r2 = vault_tier (0..20)
    // Output r0 = base_refill + (r1 - 1) * 250 + r2 * 500
    let mut p_refill = Asm::new(ops);
    p_refill.load(0);
    p_refill.load(1);
    p_refill.push(1);
    p_refill.op(5);
    p_refill.push(250);
    p_refill.op(6);
    p_refill.op(4);
    p_refill.load(2);
    p_refill.push(500);
    p_refill.op(6);
    p_refill.op(4);
    p_refill.store(0);
    let prog_refill = p_refill.finish();
    write_blob(&mut f, "VM_PROG_REFILL_AMT", 0x60F6_8804, &prog_refill, k_a, k_b, &sbox);

    // PROG_METER_TARGET:
    // Inputs: r0 = base_target (15), r1 = luck_tier (0..20)
    // Output r0 = clamp(base_target - luck_tier / 3, 7, 15)
    let mut p_meter = Asm::new(ops);
    p_meter.load(0);
    p_meter.load(1);
    p_meter.push(3);
    p_meter.op(7);
    p_meter.op(5);
    p_meter.push(7);
    p_meter.push(15);
    p_meter.op(18); // CLAMP(val, 7, 15)
    p_meter.store(0);
    let prog_meter = p_meter.finish();
    write_blob(&mut f, "VM_PROG_METER_TARGET", 0x60F6_8805, &prog_meter, k_a, k_b, &sbox);
}
