import Foundation
import VolcanixCore

/// Thin Swift FFI bridge over the obfuscated Rust core (VolcanixCore / LavaVM).
/// Contains ZERO game math, ZERO plaintext URLs, and ZERO economy constants.
final class RustBridge {
    private var handle: OpaquePointer?
    private let profileStorageKey = "vx_sealed_blob_v1"
    private let decoder = JSONDecoder()

    enum MetaKind: UInt32 {
        case privacyURL = 1
        case supportURL = 2
        case bundleID = 3
        case sku = 4
        case appleID = 5
        case appName = 6
        case subtitle = 7
    }

    init() {
        let savedHex = UserDefaults.standard.string(forKey: profileStorageKey)
        if let savedHex, !savedHex.isEmpty {
            self.handle = savedHex.withCString { vx_engine_create($0) }
        } else {
            self.handle = vx_engine_create(nil)
        }
    }

    deinit {
        if let handle {
            vx_engine_destroy(handle)
        }
    }

    private func takeString(_ ptr: UnsafeMutablePointer<CChar>?) -> String {
        guard let ptr else { return "" }
        defer { vx_string_free(ptr) }
        return String(cString: ptr)
    }

    private func persistSealedProfile() {
        guard let handle else { return }
        let hex = takeString(vx_export_sealed_profile(handle))
        if !hex.isEmpty {
            UserDefaults.standard.set(hex, forKey: profileStorageKey)
        }
    }

    private func decodeState(_ json: String) -> GameStateDTO? {
        guard let data = json.data(using: .utf8) else { return nil }
        return try? decoder.decode(GameStateDTO.self, from: data)
    }

    func fetchState() -> GameStateDTO? {
        guard let handle else { return nil }
        return decodeState(takeString(vx_get_state_json(handle)))
    }

    func fetchSealedMeta(_ kind: MetaKind) -> String {
        guard let handle else { return "" }
        return takeString(vx_get_sealed_meta(handle, kind.rawValue))
    }

    func spin() -> GameStateDTO? {
        guard let handle else { return nil }
        let res = decodeState(takeString(vx_action_spin(handle)))
        persistSealedProfile()
        return res
    }

    func buyBonus(isUltra: Bool) -> GameStateDTO? {
        guard let handle else { return nil }
        let res = decodeState(takeString(vx_action_buy_bonus(handle, isUltra ? 1 : 0)))
        persistSealedProfile()
        return res
    }

    func setBet(index: Int) -> GameStateDTO? {
        guard let handle else { return nil }
        let res = decodeState(takeString(vx_action_set_bet(handle, UInt32(max(0, index)))))
        persistSealedProfile()
        return res
    }

    func startLevel(_ level: Int) -> GameStateDTO? {
        guard let handle else { return nil }
        let res = decodeState(takeString(vx_action_start_level(handle, UInt32(max(0, level)))))
        persistSealedProfile()
        return res
    }

    func claimRefill() -> GameStateDTO? {
        guard let handle else { return nil }
        let res = decodeState(takeString(vx_action_claim_refill(handle)))
        persistSealedProfile()
        return res
    }

    func buyUpgrade(trackId: Int) -> GameStateDTO? {
        guard let handle else { return nil }
        let res = decodeState(takeString(vx_action_buy_upgrade(handle, UInt32(max(0, trackId)))))
        persistSealedProfile()
        return res
    }

    func buyCosmetic(id: Int) -> GameStateDTO? {
        guard let handle else { return nil }
        let res = decodeState(takeString(vx_action_buy_cosmetic(handle, UInt32(max(0, id)))))
        persistSealedProfile()
        return res
    }

    func selectCosmetic(id: Int) -> GameStateDTO? {
        guard let handle else { return nil }
        let res = decodeState(takeString(vx_action_select_cosmetic(handle, UInt32(max(0, id)))))
        persistSealedProfile()
        return res
    }

    func acceptDisclaimer() -> GameStateDTO? {
        guard let handle else { return nil }
        let res = decodeState(takeString(vx_action_accept_disclaimer(handle)))
        persistSealedProfile()
        return res
    }

    func resetProgress() -> GameStateDTO? {
        guard let handle else { return nil }
        let res = decodeState(takeString(vx_action_reset_progress(handle)))
        persistSealedProfile()
        return res
    }

    func fetchProbabilityTables() -> ProbabilityTablesDTO? {
        guard let handle else { return nil }
        let json = takeString(vx_get_probability_tables_json(handle))
        guard let data = json.data(using: .utf8) else { return nil }
        return try? decoder.decode(ProbabilityTablesDTO.self, from: data)
    }

    func runMonteCarlo(spins: Int) -> MonteCarloResultDTO? {
        guard let handle else { return nil }
        let json = takeString(vx_run_monte_carlo(handle, UInt32(max(100, spins))))
        guard let data = json.data(using: .utf8) else { return nil }
        return try? decoder.decode(MonteCarloResultDTO.self, from: data)
    }
}
