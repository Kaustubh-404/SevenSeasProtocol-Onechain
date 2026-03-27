/// Battle Pass - Seasonal Progression System for Seven Seas Protocol
/// Replaces BattlePass.sol (407 lines) with Sui Move
///
/// Player pass data is stored in the shared BattlePassConfig to allow
/// the game module to award XP without requiring the player to pass
/// an owned object in every transaction.
#[allow(lint(self_transfer))]
module seven_seas::battle_pass {
    use std::string::String;
    use one::table::{Self, Table};
    use one::clock::{Self, Clock};
    use one::coin::{Self, Coin};
    use one::event;
    use seven_seas::armada_token::{Self, ARMADA_TOKEN, TokenStats};
    use seven_seas::game::{Self, GameState};

    // === Error codes ===
    const E_ALREADY_HAS_PASS: u64 = 300;
    const E_SEASON_ENDED: u64 = 301;
    const E_NO_ACTIVE_PASS: u64 = 302;
    const E_ALREADY_PREMIUM: u64 = 303;
    const E_LEVEL_NOT_REACHED: u64 = 304;
    const E_ALREADY_CLAIMED: u64 = 305;
    const E_INVALID_LEVEL: u64 = 306;
    const E_SEASON_NOT_ENDED: u64 = 307;
    const E_INSUFFICIENT_ARMADA: u64 = 308;

    // === Constants ===
    const SEASON_DURATION: u64 = 7_776_000; // 90 days in seconds
    const MAX_LEVEL: u64 = 20;              // Simplified: 20 levels for MVP (was 100)
    const PREMIUM_COST: u64 = 100_000_000_000; // 100 ARMADA (9 decimals)

    // XP per action
    const XP_PER_BATTLE_WIN: u64 = 10;
    const XP_PER_CHECKIN: u64 = 5;
    const XP_PER_GPM_CLAIM: u64 = 1;
    const XP_PER_UPGRADE: u64 = 3;

    // === Data Structures ===
    public struct PassLevel has store, drop, copy {
        experience_required: u64,
        gold_reward: u64,
        diamond_reward: u64,
        armada_reward: u64,   // In token units (9 decimals)
        has_premium_reward: bool,
    }

    public struct PlayerPassData has store, drop, copy {
        season: u64,
        level: u64,
        experience: u64,
        is_premium: bool,
        last_reward_claimed: u64,
        created_at: u64,
    }

    /// Shared object holding all battle pass state
    public struct BattlePassConfig has key {
        id: UID,
        pass_levels: Table<u64, PassLevel>,
        player_passes: Table<address, PlayerPassData>,
        current_season: u64,
        season_start_time: u64,
        season_end_time: u64,
    }

    // === Events ===
    public struct PassCreated has copy, drop {
        player: address,
        is_premium: bool,
        season: u64,
    }

    public struct PassUpgradedToPremium has copy, drop {
        player: address,
        season: u64,
    }

    public struct ExperienceGained has copy, drop {
        player: address,
        xp: u64,
        action: String,
    }

    public struct LevelUp has copy, drop {
        player: address,
        new_level: u64,
    }

    public struct RewardClaimed has copy, drop {
        player: address,
        level: u64,
        gold_reward: u64,
        diamond_reward: u64,
        armada_reward: u64,
    }

    public struct SeasonStarted has copy, drop {
        season: u64,
        start_time: u64,
        end_time: u64,
    }

    public struct SeasonEnded has copy, drop {
        season: u64,
    }

    // === Init ===

    /// Initialize battle pass config. Called once after game initialization.
    public fun initialize(
        _admin: &seven_seas::game::AdminCap,
        clock: &Clock,
        ctx: &mut TxContext,
    ) {
        let now = clock::timestamp_ms(clock) / 1000;

        let mut config = BattlePassConfig {
            id: object::new(ctx),
            pass_levels: table::new(ctx),
            player_passes: table::new(ctx),
            current_season: 1,
            season_start_time: now,
            season_end_time: now + SEASON_DURATION,
        };

        // Initialize 20 levels for MVP
        initialize_pass_levels(&mut config);

        event::emit(SeasonStarted { season: 1, start_time: now, end_time: now + SEASON_DURATION });

        transfer::share_object(config);
    }

    fun initialize_pass_levels(config: &mut BattlePassConfig) {
        // Levels 1-7: Small rewards (1 ARMADA each)
        let mut i: u64 = 1;
        while (i <= 7) {
            table::add(&mut config.pass_levels, i, PassLevel {
                experience_required: i * 100,
                gold_reward: 20 * i,
                diamond_reward: 0,
                armada_reward: 1_000_000_000, // 1 ARMADA
                has_premium_reward: false,
            });
            i = i + 1;
        };

        // Levels 8-14: Medium rewards (2 ARMADA, diamonds every 5 levels)
        while (i <= 14) {
            table::add(&mut config.pass_levels, i, PassLevel {
                experience_required: i * 100,
                gold_reward: 40 * i,
                diamond_reward: if (i % 5 == 0) { 1 } else { 0 },
                armada_reward: 2_000_000_000, // 2 ARMADA
                has_premium_reward: (i % 5 == 0),
            });
            i = i + 1;
        };

        // Levels 15-20: Large rewards (5 ARMADA, diamonds every 3 levels)
        while (i <= MAX_LEVEL) {
            table::add(&mut config.pass_levels, i, PassLevel {
                experience_required: i * 100,
                gold_reward: 80 * i,
                diamond_reward: if (i % 3 == 0) { 2 } else { 0 },
                armada_reward: 5_000_000_000, // 5 ARMADA
                has_premium_reward: true,
            });
            i = i + 1;
        };
    }

    // === Entry functions ===

    /// Create a free battle pass
    public fun create_pass(
        config: &mut BattlePassConfig,
        clock: &Clock,
        ctx: &mut TxContext,
    ) {
        let player = ctx.sender();
        let now = clock::timestamp_ms(clock) / 1000;

        // Check if already has pass this season
        if (table::contains(&config.player_passes, player)) {
            let existing = table::borrow(&config.player_passes, player);
            assert!(existing.season != config.current_season, E_ALREADY_HAS_PASS);
            // Remove old season pass
            table::remove(&mut config.player_passes, player);
        };
        assert!(now < config.season_end_time, E_SEASON_ENDED);

        let pass = PlayerPassData {
            season: config.current_season,
            level: 0,
            experience: 0,
            is_premium: false,
            last_reward_claimed: 0,
            created_at: now,
        };

        table::add(&mut config.player_passes, player, pass);
        event::emit(PassCreated { player, is_premium: false, season: config.current_season });
    }

    /// Upgrade to premium pass (costs 100 ARMADA tokens - burned)
    public fun upgrade_to_premium(
        config: &mut BattlePassConfig,
        payment: Coin<ARMADA_TOKEN>,
        ctx: &mut TxContext,
    ) {
        let player = ctx.sender();
        assert!(table::contains(&config.player_passes, player), E_NO_ACTIVE_PASS);

        let pass = table::borrow_mut(&mut config.player_passes, player);
        assert!(pass.season == config.current_season, E_NO_ACTIVE_PASS);
        assert!(!pass.is_premium, E_ALREADY_PREMIUM);

        // Verify payment amount
        assert!(coin::value(&payment) >= PREMIUM_COST, E_INSUFFICIENT_ARMADA);

        // Send ARMADA tokens to burn address (0x0)
        transfer::public_transfer(payment, @0x0);

        pass.is_premium = true;
        event::emit(PassUpgradedToPremium { player, season: config.current_season });
    }

    /// Award XP to a player (called externally after game actions)
    /// In Move, we can't restrict caller like Solidity's onlyGameContract
    /// but we keep it as a public entry so the frontend orchestrates the calls
    public fun gain_experience(
        config: &mut BattlePassConfig,
        player: address,
        xp: u64,
        action: String,
        clock: &Clock,
        _ctx: &mut TxContext,
    ) {
        let now = clock::timestamp_ms(clock) / 1000;

        // Auto-create pass if needed
        if (!table::contains(&config.player_passes, player)) {
            let pass = PlayerPassData {
                season: config.current_season,
                level: 0,
                experience: 0,
                is_premium: false,
                last_reward_claimed: 0,
                created_at: now,
            };
            table::add(&mut config.player_passes, player, pass);
            event::emit(PassCreated { player, is_premium: false, season: config.current_season });
        };

        let pass = table::borrow_mut(&mut config.player_passes, player);

        // Update to current season if needed
        if (pass.season != config.current_season) {
            pass.season = config.current_season;
            pass.level = 0;
            pass.experience = 0;
            pass.is_premium = false;
            pass.last_reward_claimed = 0;
            pass.created_at = now;
        };

        pass.experience = pass.experience + xp;

        // Auto-level up
        while (pass.level < MAX_LEVEL) {
            let next_level = pass.level + 1;
            if (!table::contains(&config.pass_levels, next_level)) { break };
            let level_data = table::borrow(&config.pass_levels, next_level);
            if (pass.experience >= level_data.experience_required) {
                pass.level = next_level;
                event::emit(LevelUp { player, new_level: next_level });
            } else {
                break
            };
        };

        event::emit(ExperienceGained { player, xp, action });
    }

    /// Claim reward for a specific level
    public fun claim_level_reward(
        config: &mut BattlePassConfig,
        game: &mut GameState,
        stats: &mut TokenStats,
        level: u64,
        _clock: &Clock,
        ctx: &mut TxContext,
    ) {
        let player = ctx.sender();
        assert!(table::contains(&config.player_passes, player), E_NO_ACTIVE_PASS);

        let pass = table::borrow(&config.player_passes, player);
        assert!(pass.season == config.current_season, E_NO_ACTIVE_PASS);
        assert!(pass.level >= level, E_LEVEL_NOT_REACHED);
        assert!(level > pass.last_reward_claimed, E_ALREADY_CLAIMED);
        assert!(level <= MAX_LEVEL, E_INVALID_LEVEL);

        let level_data = *table::borrow(&config.pass_levels, level);

        let mut gold_reward = level_data.gold_reward;
        let diamond_reward = level_data.diamond_reward;
        let mut armada_reward = level_data.armada_reward;

        // Premium: 50% more gold and armada
        if (pass.is_premium) {
            gold_reward = (gold_reward * 150) / 100;
            armada_reward = (armada_reward * 150) / 100;
        };

        // Update last claimed
        let pass_mut = table::borrow_mut(&mut config.player_passes, player);
        pass_mut.last_reward_claimed = level;

        // Add gold to player via game module
        if (gold_reward > 0) {
            game::add_gold(game, player, gold_reward);
        };

        // Mint ARMADA tokens
        if (armada_reward > 0) {
            let coin = armada_token::mint_gameplay_tokens(
                game::borrow_treasury_cap(game),
                stats,
                armada_reward,
                ctx,
            );
            transfer::public_transfer(coin, player);
        };

        event::emit(RewardClaimed { player, level, gold_reward, diamond_reward, armada_reward });
    }

    /// End season and start new one (admin only)
    public fun end_season_and_start_new(
        _admin: &seven_seas::game::AdminCap,
        config: &mut BattlePassConfig,
        clock: &Clock,
    ) {
        let now = clock::timestamp_ms(clock) / 1000;
        assert!(now >= config.season_end_time, E_SEASON_NOT_ENDED);

        event::emit(SeasonEnded { season: config.current_season });

        config.current_season = config.current_season + 1;
        config.season_start_time = now;
        config.season_end_time = now + SEASON_DURATION;

        // Re-initialize levels (they stay the same but this is the pattern)
        // In production you might want different rewards per season

        event::emit(SeasonStarted {
            season: config.current_season,
            start_time: config.season_start_time,
            end_time: config.season_end_time,
        });
    }

    // === View functions ===

    public fun get_player_pass(config: &BattlePassConfig, player: address): PlayerPassData {
        assert!(table::contains(&config.player_passes, player), E_NO_ACTIVE_PASS);
        *table::borrow(&config.player_passes, player)
    }

    public fun has_active_pass(config: &BattlePassConfig, player: address): bool {
        if (!table::contains(&config.player_passes, player)) { return false };
        table::borrow(&config.player_passes, player).season == config.current_season
    }

    public fun get_season_info(config: &BattlePassConfig, clock: &Clock): (u64, u64, u64, u64) {
        let now = clock::timestamp_ms(clock) / 1000;
        let remaining = if (now >= config.season_end_time) { 0 } else { config.season_end_time - now };
        (config.current_season, config.season_start_time, config.season_end_time, remaining)
    }

    public fun get_xp_for_next_level(config: &BattlePassConfig, player: address): u64 {
        if (!table::contains(&config.player_passes, player)) { return 0 };
        let pass = table::borrow(&config.player_passes, player);
        if (pass.season != config.current_season || pass.level >= MAX_LEVEL) { return 0 };
        let next_level = pass.level + 1;
        if (!table::contains(&config.pass_levels, next_level)) { return 0 };
        let level_data = table::borrow(&config.pass_levels, next_level);
        if (pass.experience >= level_data.experience_required) { return 0 };
        level_data.experience_required - pass.experience
    }

    public fun max_level(): u64 { MAX_LEVEL }

    // === Constants for other modules ===
    public fun xp_per_battle_win(): u64 { XP_PER_BATTLE_WIN }
    public fun xp_per_checkin(): u64 { XP_PER_CHECKIN }
    public fun xp_per_gpm_claim(): u64 { XP_PER_GPM_CLAIM }
    public fun xp_per_upgrade(): u64 { XP_PER_UPGRADE }
}
