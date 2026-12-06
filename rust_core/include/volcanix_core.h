#ifndef VOLCANIX_CORE_H
#define VOLCANIX_CORE_H

#include <stdint.h>
#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

// Opaque handle to the Rust game core & LavaVM engine
typedef struct VolcanixEngine VolcanixEngine;

// Lifecycle
VolcanixEngine* vx_engine_create(const char* sealed_profile_hex);
void vx_engine_destroy(VolcanixEngine* engine);

// Memory deallocation for strings returned by Rust
void vx_string_free(char* ptr);

// State snapshot & encrypted profile export (caller frees returned char*)
char* vx_get_state_json(VolcanixEngine* engine);
char* vx_export_sealed_profile(VolcanixEngine* engine);

// Sealed metadata / URLs (decrypted on demand in Rust; never stored in Swift)
// kind: 1=PrivacyURL, 2=SupportURL, 3=BundleID, 4=SKU, 5=AppleID, 6=AppName, 7=Subtitle
char* vx_get_sealed_meta(VolcanixEngine* engine, uint32_t kind);

// Core Gameplay Actions (return full JSON payload with events + updated state)
char* vx_action_spin(VolcanixEngine* engine);
char* vx_action_buy_bonus(VolcanixEngine* engine, uint32_t is_ultra);
char* vx_action_set_bet(VolcanixEngine* engine, uint32_t bet_index);
char* vx_action_start_level(VolcanixEngine* engine, uint32_t level_number); // 0 = Free Play, 1..20 = Campaign Level
char* vx_action_claim_refill(VolcanixEngine* engine);

// Shop Actions (virtual coins only)
char* vx_action_buy_upgrade(VolcanixEngine* engine, uint32_t track_id);
char* vx_action_buy_cosmetic(VolcanixEngine* engine, uint32_t cosmetic_id);
char* vx_action_select_cosmetic(VolcanixEngine* engine, uint32_t cosmetic_id);

// Probability Tables & Live Educational Monte Carlo Simulator
char* vx_get_probability_tables_json(VolcanixEngine* engine);
char* vx_run_monte_carlo(VolcanixEngine* engine, uint32_t spin_count);

// Preferences & Reset
char* vx_action_accept_disclaimer(VolcanixEngine* engine);
char* vx_action_reset_progress(VolcanixEngine* engine);

#ifdef __cplusplus
}
#endif

#endif /* VOLCANIX_CORE_H */
