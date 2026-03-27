/// Ship NFT - Yield-Bearing NFTs for Seven Seas Protocol
/// Replaces ShipNFT.sol (416 lines) with Sui Move
///
/// Ships are OWNED objects with `key, store` abilities,
/// making them true Sui NFTs that can be transferred and traded.
/// ShipRegistry is a shared object tracking all ships.
#[allow(lint(self_transfer), unused_field)]
module seven_seas::ship_nft {
    use std::string::{Self, String};
    use one::table::{Self, Table};
    use one::clock::{Self, Clock};
    use one::event;
    use seven_seas::armada_token::{Self, TokenStats};
    use seven_seas::game::{Self, GameState};

    // === Error codes ===
    const E_BATTLE_POWER_TOO_LOW: u64 = 400;
    const E_NO_YIELD_TO_CLAIM: u64 = 401;
    const E_ALREADY_STAKED: u64 = 402;
    const E_NOT_STAKED: u64 = 403;

    // === Constants ===
    const MIN_BATTLE_POWER: u64 = 10;
    const BASE_YIELD_RATE: u64 = 10;     // 0.1% per day in basis points
    const YIELD_MULTIPLIER: u64 = 1;     // 0.01% per 10 battle power
    const MAX_YIELD_RATE: u64 = 100;     // 1% per day max
    const SECONDS_PER_DAY: u64 = 86400;

    // Ship class thresholds
    #[allow(unused_const)]
    const SLOOP_THRESHOLD: u64 = 10;
    const BRIGANTINE_THRESHOLD: u64 = 50;
    const FRIGATE_THRESHOLD: u64 = 100;
    const MAN_OF_WAR_THRESHOLD: u64 = 200;

    // === Data Structures ===

    /// Ship NFT - an owned object (true Sui NFT)
    /// Players can transfer, trade, or sell these
    public struct ShipNFT has key, store {
        id: UID,
        token_id: u64,
        battle_power: u64,
        yield_rate: u64,         // basis points per day
        last_yield_claim: u64,   // timestamp
        total_yield_generated: u64,
        minted_at: u64,
        ship_class: String,
        is_staked: bool,
        owner_at_mint: address,
    }

    /// Shared registry tracking all ships
    public struct ShipRegistry has key {
        id: UID,
        total_ships_minted: u64,
        next_token_id: u64,
        ships_by_owner: Table<address, vector<u64>>, // owner => token_ids
    }

    // === Events ===
    public struct ShipMinted has copy, drop {
        owner: address,
        token_id: u64,
        battle_power: u64,
        ship_class: String,
    }

    public struct YieldClaimed has copy, drop {
        owner: address,
        token_id: u64,
        amount: u64,
    }

    public struct ShipPowerUpdated has copy, drop {
        token_id: u64,
        old_power: u64,
        new_power: u64,
    }

    public struct ShipStakedEvent has copy, drop {
        token_id: u64,
        staked: bool,
    }

    // === Init ===

    /// Initialize the ship registry
    public fun initialize(
        _admin: &seven_seas::game::AdminCap,
        ctx: &mut TxContext,
    ) {
        let registry = ShipRegistry {
            id: object::new(ctx),
            total_ships_minted: 0,
            next_token_id: 1,
            ships_by_owner: table::new(ctx),
        };
        transfer::share_object(registry);
    }

    // === Helper functions ===

    fun get_ship_class(battle_power: u64): String {
        if (battle_power >= MAN_OF_WAR_THRESHOLD) {
            string::utf8(b"Man-of-War")
        } else if (battle_power >= FRIGATE_THRESHOLD) {
            string::utf8(b"Frigate")
        } else if (battle_power >= BRIGANTINE_THRESHOLD) {
            string::utf8(b"Brigantine")
        } else {
            string::utf8(b"Sloop")
        }
    }

    fun calculate_yield_rate(battle_power: u64): u64 {
        let mut rate = BASE_YIELD_RATE + (battle_power / 10) * YIELD_MULTIPLIER;
        if (rate > MAX_YIELD_RATE) { rate = MAX_YIELD_RATE };
        rate
    }

    fun calculate_yield(ship: &ShipNFT, now: u64): u64 {
        let time_elapsed = now - ship.last_yield_claim;
        if (time_elapsed == 0) { return 0 };

        // Calculate with precision: (battle_power * yield_rate * time_elapsed) / (10000 * SECONDS_PER_DAY)
        // Result is in token units (9 decimals)
        let mut yield_amount = (
            (ship.battle_power as u128) *
            (ship.yield_rate as u128) *
            (time_elapsed as u128) *
            1_000_000_000  // 9 decimal precision
        ) / (
            (10000u128) * (SECONDS_PER_DAY as u128)
        );

        // 2x if staked
        if (ship.is_staked) {
            yield_amount = yield_amount * 2;
        };

        (yield_amount as u64)
    }

    // === Entry functions ===

    /// Mint a new ship NFT from player's battle power
    public fun mint_ship(
        registry: &mut ShipRegistry,
        game: &GameState,
        clock: &Clock,
        ctx: &mut TxContext,
    ) {
        let player = ctx.sender();
        let battle_power = game::get_player_battle_power(game, player);
        assert!(battle_power >= MIN_BATTLE_POWER, E_BATTLE_POWER_TOO_LOW);

        let now = clock::timestamp_ms(clock) / 1000;
        let token_id = registry.next_token_id;
        let yield_rate = calculate_yield_rate(battle_power);
        let ship_class = get_ship_class(battle_power);

        let ship = ShipNFT {
            id: object::new(ctx),
            token_id,
            battle_power,
            yield_rate,
            last_yield_claim: now,
            total_yield_generated: 0,
            minted_at: now,
            ship_class,
            is_staked: false,
            owner_at_mint: player,
        };

        // Track in registry
        registry.total_ships_minted = registry.total_ships_minted + 1;
        registry.next_token_id = token_id + 1;

        if (!table::contains(&registry.ships_by_owner, player)) {
            table::add(&mut registry.ships_by_owner, player, vector::empty());
        };
        let owner_ships = table::borrow_mut(&mut registry.ships_by_owner, player);
        vector::push_back(owner_ships, token_id);

        event::emit(ShipMinted { owner: player, token_id, battle_power, ship_class: get_ship_class(battle_power) });

        // Transfer ship to player (owned object)
        transfer::transfer(ship, player);
    }

    /// Claim yield from a ship NFT
    public fun claim_yield(
        ship: &mut ShipNFT,
        game: &mut GameState,
        stats: &mut TokenStats,
        clock: &Clock,
        ctx: &mut TxContext,
    ) {
        let player = ctx.sender();
        let now = clock::timestamp_ms(clock) / 1000;

        let yield_amount = calculate_yield(ship, now);
        assert!(yield_amount > 0, E_NO_YIELD_TO_CLAIM);

        ship.last_yield_claim = now;
        ship.total_yield_generated = ship.total_yield_generated + yield_amount;

        // Mint ARMADA tokens to owner
        let coin = armada_token::mint_gameplay_tokens(
            game::borrow_treasury_cap(game),
            stats,
            yield_amount,
            ctx,
        );
        transfer::public_transfer(coin, player);

        event::emit(YieldClaimed { owner: player, token_id: ship.token_id, amount: yield_amount });
    }

    /// Stake ship for 2x yield
    public fun stake_ship(
        ship: &mut ShipNFT,
        game: &mut GameState,
        stats: &mut TokenStats,
        clock: &Clock,
        ctx: &mut TxContext,
    ) {
        assert!(!ship.is_staked, E_ALREADY_STAKED);

        let player = ctx.sender();
        let now = clock::timestamp_ms(clock) / 1000;

        // Claim any pending yield first
        let yield_amount = calculate_yield(ship, now);
        if (yield_amount > 0) {
            ship.total_yield_generated = ship.total_yield_generated + yield_amount;
            let coin = armada_token::mint_gameplay_tokens(
                game::borrow_treasury_cap(game),
                stats,
                yield_amount,
                ctx,
            );
            transfer::public_transfer(coin, player);
        };

        ship.is_staked = true;
        ship.last_yield_claim = now;

        event::emit(ShipStakedEvent { token_id: ship.token_id, staked: true });
    }

    /// Unstake ship
    public fun unstake_ship(
        ship: &mut ShipNFT,
    ) {
        assert!(ship.is_staked, E_NOT_STAKED);
        ship.is_staked = false;
        event::emit(ShipStakedEvent { token_id: ship.token_id, staked: false });
    }

    // === View functions ===

    public fun get_ship_data(ship: &ShipNFT): (u64, u64, u64, u64, u64, u64, String, bool) {
        (
            ship.token_id,
            ship.battle_power,
            ship.yield_rate,
            ship.last_yield_claim,
            ship.total_yield_generated,
            ship.minted_at,
            ship.ship_class,
            ship.is_staked,
        )
    }

    public fun get_claimable_yield(ship: &ShipNFT, clock: &Clock): u64 {
        let now = clock::timestamp_ms(clock) / 1000;
        calculate_yield(ship, now)
    }

    public fun get_ship_apy(ship: &ShipNFT): u64 {
        let mut apy = ship.yield_rate * 365;
        if (ship.is_staked) { apy = apy * 2 };
        apy
    }

    public fun total_ships_minted(registry: &ShipRegistry): u64 {
        registry.total_ships_minted
    }

    public fun get_ships_by_owner(registry: &ShipRegistry, owner: address): vector<u64> {
        if (!table::contains(&registry.ships_by_owner, owner)) {
            return vector::empty()
        };
        *table::borrow(&registry.ships_by_owner, owner)
    }

    public fun min_battle_power(): u64 { MIN_BATTLE_POWER }
}
