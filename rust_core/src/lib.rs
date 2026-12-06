mod crypto;
mod engine;
mod rng;
mod tables;
mod vm;

use engine::VolcanixEngine;
use std::ffi::{CStr, CString};
use std::os::raw::c_char;

fn into_c_str(s: String) -> *mut c_char {
    match CString::new(s) {
        Ok(cs) => cs.into_raw(),
        Err(_) => CString::new("{}").unwrap().into_raw(),
    }
}

#[no_mangle]
pub extern "C" fn vx_engine_create(sealed_profile_hex: *const c_char) -> *mut VolcanixEngine {
    let profile_opt = if sealed_profile_hex.is_null() {
        None
    } else {
        unsafe { CStr::from_ptr(sealed_profile_hex).to_str().ok() }
    };
    Box::into_raw(Box::new(VolcanixEngine::new(profile_opt)))
}

#[no_mangle]
pub extern "C" fn vx_engine_destroy(engine: *mut VolcanixEngine) {
    if !engine.is_null() {
        unsafe {
            drop(Box::from_raw(engine));
        }
    }
}

#[no_mangle]
pub extern "C" fn vx_string_free(ptr: *mut c_char) {
    if !ptr.is_null() {
        unsafe {
            drop(CString::from_raw(ptr));
        }
    }
}

#[no_mangle]
pub extern "C" fn vx_get_state_json(engine: *mut VolcanixEngine) -> *mut c_char {
    let Some(eng) = (unsafe { engine.as_mut() }) else {
        return into_c_str("{}".to_string());
    };
    into_c_str(eng.to_state_json())
}

#[no_mangle]
pub extern "C" fn vx_export_sealed_profile(engine: *mut VolcanixEngine) -> *mut c_char {
    let Some(eng) = (unsafe { engine.as_ref() }) else {
        return into_c_str(String::new());
    };
    into_c_str(eng.export_sealed_profile())
}

#[no_mangle]
pub extern "C" fn vx_get_sealed_meta(engine: *mut VolcanixEngine, kind: u32) -> *mut c_char {
    let Some(eng) = (unsafe { engine.as_ref() }) else {
        return into_c_str(String::new());
    };
    into_c_str(eng.get_sealed_meta(kind))
}

#[no_mangle]
pub extern "C" fn vx_action_spin(engine: *mut VolcanixEngine) -> *mut c_char {
    let Some(eng) = (unsafe { engine.as_mut() }) else {
        return into_c_str("{}".to_string());
    };
    eng.spin();
    into_c_str(eng.to_state_json())
}

#[no_mangle]
pub extern "C" fn vx_action_buy_bonus(engine: *mut VolcanixEngine, is_ultra: u32) -> *mut c_char {
    let Some(eng) = (unsafe { engine.as_mut() }) else {
        return into_c_str("{}".to_string());
    };
    eng.buy_bonus(is_ultra != 0);
    into_c_str(eng.to_state_json())
}

#[no_mangle]
pub extern "C" fn vx_action_set_bet(engine: *mut VolcanixEngine, bet_index: u32) -> *mut c_char {
    let Some(eng) = (unsafe { engine.as_mut() }) else {
        return into_c_str("{}".to_string());
    };
    eng.set_bet(bet_index);
    into_c_str(eng.to_state_json())
}

#[no_mangle]
pub extern "C" fn vx_action_start_level(engine: *mut VolcanixEngine, level_number: u32) -> *mut c_char {
    let Some(eng) = (unsafe { engine.as_mut() }) else {
        return into_c_str("{}".to_string());
    };
    eng.start_level(level_number);
    into_c_str(eng.to_state_json())
}

#[no_mangle]
pub extern "C" fn vx_action_claim_refill(engine: *mut VolcanixEngine) -> *mut c_char {
    let Some(eng) = (unsafe { engine.as_mut() }) else {
        return into_c_str("{}".to_string());
    };
    eng.claim_refill();
    into_c_str(eng.to_state_json())
}

#[no_mangle]
pub extern "C" fn vx_action_buy_upgrade(engine: *mut VolcanixEngine, track_id: u32) -> *mut c_char {
    let Some(eng) = (unsafe { engine.as_mut() }) else {
        return into_c_str("{}".to_string());
    };
    eng.buy_upgrade(track_id);
    into_c_str(eng.to_state_json())
}

#[no_mangle]
pub extern "C" fn vx_action_buy_cosmetic(engine: *mut VolcanixEngine, cosmetic_id: u32) -> *mut c_char {
    let Some(eng) = (unsafe { engine.as_mut() }) else {
        return into_c_str("{}".to_string());
    };
    eng.buy_cosmetic(cosmetic_id);
    into_c_str(eng.to_state_json())
}

#[no_mangle]
pub extern "C" fn vx_action_select_cosmetic(engine: *mut VolcanixEngine, cosmetic_id: u32) -> *mut c_char {
    let Some(eng) = (unsafe { engine.as_mut() }) else {
        return into_c_str("{}".to_string());
    };
    eng.select_cosmetic(cosmetic_id);
    into_c_str(eng.to_state_json())
}

#[no_mangle]
pub extern "C" fn vx_get_probability_tables_json(engine: *mut VolcanixEngine) -> *mut c_char {
    let Some(eng) = (unsafe { engine.as_ref() }) else {
        return into_c_str("{}".to_string());
    };
    into_c_str(eng.cfg.probability_tables_json())
}

#[no_mangle]
pub extern "C" fn vx_run_monte_carlo(engine: *mut VolcanixEngine, spin_count: u32) -> *mut c_char {
    let Some(eng) = (unsafe { engine.as_mut() }) else {
        return into_c_str("{}".to_string());
    };
    into_c_str(eng.run_monte_carlo(spin_count))
}

#[no_mangle]
pub extern "C" fn vx_action_accept_disclaimer(engine: *mut VolcanixEngine) -> *mut c_char {
    let Some(eng) = (unsafe { engine.as_mut() }) else {
        return into_c_str("{}".to_string());
    };
    eng.accept_disclaimer();
    into_c_str(eng.to_state_json())
}

#[no_mangle]
pub extern "C" fn vx_action_reset_progress(engine: *mut VolcanixEngine) -> *mut c_char {
    let Some(eng) = (unsafe { engine.as_mut() }) else {
        return into_c_str("{}".to_string());
    };
    eng.reset_progress();
    into_c_str(eng.to_state_json())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::engine::{GameMode, LevelStatus};

    #[test]
    fn test_sealed_meta_unsealing() {
        let eng = VolcanixEngine::new(None);
        assert_eq!(eng.get_sealed_meta(1), "https://volcanixcoins.com/privacy-policy.html");
        assert_eq!(eng.get_sealed_meta(2), "https://volcanixcoins.com/support.html");
        assert_eq!(eng.get_sealed_meta(3), "com.studio.volcanixcoins");
        assert_eq!(eng.get_sealed_meta(4), "com.studio.volcanixcoins");
        assert_eq!(eng.get_sealed_meta(5), "6842197460");
        assert_eq!(eng.get_sealed_meta(6), "Volcanix Coins");
        assert_eq!(eng.get_sealed_meta(7), "Volcanic Slots & Coin Rewards");
    }

    #[test]
    fn test_profile_seal_and_tamper_detection() {
        let mut eng = VolcanixEngine::new(None);
        eng.balance = 123_456;
        eng.player_rank = 7;
        eng.max_unlocked_level = 12;
        eng.disclaimer_accepted = true;
        let hex = eng.export_sealed_profile();

        let eng2 = VolcanixEngine::new(Some(&hex));
        assert_eq!(eng2.balance, 123_456);
        assert_eq!(eng2.player_rank, 7);
        assert_eq!(eng2.max_unlocked_level, 12);
        assert!(eng2.disclaimer_accepted);

        // Tamper one hex byte -> must reject and fall back to fresh profile
        let mut tampered = hex.into_bytes();
        tampered[20] = if tampered[20] == b'a' { b'b' } else { b'a' };
        let tampered_str = String::from_utf8(tampered).unwrap();
        let eng3 = VolcanixEngine::new(Some(&tampered_str));
        assert_eq!(eng3.balance, 5_000);
        assert_eq!(eng3.max_unlocked_level, 1);
    }

    #[test]
    fn test_buy_bonus_and_ultra_bonus_hold_and_win() {
        let mut eng = VolcanixEngine::new(None);
        eng.balance = 100_000;
        eng.set_bet(5); // 100
        eng.buy_bonus(true); // Ultra Bonus (75x = 7500)
        assert_eq!(eng.mode, GameMode::UltraBonus);
        assert!(eng.last_events.ultra_bonus_triggered);
        assert!(eng.last_events.volcano_erupted);
        assert_eq!(eng.respins_left, 3);

        let mut guard = 0;
        while eng.mode != GameMode::Base && guard < 100 {
            eng.spin();
            guard += 1;
        }
        assert_eq!(eng.mode, GameMode::Base);
        assert!(eng.last_events.bonus_ended);
        assert!(eng.last_win_coins > 0);
    }

    #[test]
    fn test_20_levels_20_ranks_20_upgrade_tiers() {
        let mut eng = VolcanixEngine::new(None);
        assert_eq!(eng.cfg.campaign_levels.len(), 20);
        assert_eq!(eng.cfg.xp_ranks.len(), 20);
        assert_eq!(eng.cfg.bets.len(), 21);

        eng.balance = 100_000_000;
        for track in 0..4 {
            for expected_tier in 1..=20 {
                eng.buy_upgrade(track);
                assert!(eng.last_events.ok);
                assert_eq!(eng.upgrade_tiers[track as usize], expected_tier);
            }
            // 21st attempt must fail cleanly
            eng.buy_upgrade(track);
            assert!(!eng.last_events.ok);
        }
    }

    #[test]
    fn test_campaign_level_start_and_json() {
        let mut eng = VolcanixEngine::new(None);
        eng.start_level(1);
        assert_eq!(eng.active_level, 1);
        assert_eq!(eng.level_status, LevelStatus::Playing);
        let state = eng.to_state_json();
        assert!(state.contains("\"active_level\":1"));
        let prob = eng.cfg.probability_tables_json();
        assert!(prob.contains("\"theoretical_rtp_pct\":95.66"));
        let mc = eng.run_monte_carlo(1000);
        assert!(mc.contains("\"spins\":1000"));
    }
}
