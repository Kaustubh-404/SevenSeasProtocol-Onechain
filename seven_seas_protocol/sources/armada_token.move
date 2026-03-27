/// ARMADA Token - Game utility token for Seven Seas Protocol
/// Replaces ArmadaToken.sol (ERC-20) with Sui's native Coin framework
///
/// Key differences from Solidity version:
/// - Uses Sui Coin<ARMADA> instead of ERC-20
/// - TreasuryCap controls minting (no mapping-based minter auth)
/// - TreasuryCap is transferred to deployer, then wrapped into GameState
/// - No reentrancy guard needed (Move type system prevents it)
module seven_seas::armada_token {
    use one::coin::{Self, Coin, TreasuryCap};

    /// One-time witness for creating the ARMADA coin
    public struct ARMADA_TOKEN has drop {}

    /// Tracks total minted from gameplay (excluding initial supply)
    public struct TokenStats has key {
        id: UID,
        total_minted_from_gameplay: u64,
    }

    // === Minting limits (in token units, 9 decimals) ===
    const MAX_MINT_PER_BATTLE: u64 = 5_000_000_000;       // 5 ARMADA
    const MAX_MINT_PER_CHECKIN: u64 = 10_000_000_000;      // 10 ARMADA
    const MAX_MINT_PER_PASS_REWARD: u64 = 100_000_000_000; // 100 ARMADA

    // === Error codes ===
    const E_ZERO_AMOUNT: u64 = 1;

    /// Called once on module publish. Creates the ARMADA currency.
    /// TreasuryCap is sent to the publisher (admin) who will pass it
    /// to game::initialize_game to wrap into GameState.
    #[allow(deprecated_usage)]
    fun init(witness: ARMADA_TOKEN, ctx: &mut TxContext) {
        let (treasury_cap, metadata) = coin::create_currency(
            witness,
            9,                              // 9 decimals
            b"ARMADA",                      // symbol
            b"Armada Token",                // name
            b"Game utility token for Seven Seas Protocol on OneChain", // description
            option::none(),                 // icon url
            ctx,
        );

        // Freeze metadata so it cannot be modified
        transfer::public_freeze_object(metadata);

        // Transfer TreasuryCap to publisher - they will pass it to GameState
        transfer::public_transfer(treasury_cap, ctx.sender());

        // Create and share token stats tracker
        let stats = TokenStats {
            id: object::new(ctx),
            total_minted_from_gameplay: 0,
        };
        transfer::share_object(stats);
    }

    // === Friend module access ===
    // These functions are called by game.move, battle_pass.move, ship_nft.move
    // via the TreasuryCap stored in GameState

    /// Mint ARMADA tokens from gameplay actions.
    /// Called by game module which holds the TreasuryCap in GameState.
    public fun mint_gameplay_tokens(
        treasury_cap: &mut TreasuryCap<ARMADA_TOKEN>,
        stats: &mut TokenStats,
        amount: u64,
        ctx: &mut TxContext,
    ): Coin<ARMADA_TOKEN> {
        assert!(amount > 0, E_ZERO_AMOUNT);
        stats.total_minted_from_gameplay = stats.total_minted_from_gameplay + amount;
        coin::mint(treasury_cap, amount, ctx)
    }

    /// Mint initial supply (called once during setup)
    public fun mint_initial_supply(
        treasury_cap: &mut TreasuryCap<ARMADA_TOKEN>,
        amount: u64,
        ctx: &mut TxContext,
    ): Coin<ARMADA_TOKEN> {
        coin::mint(treasury_cap, amount, ctx)
    }

    // === View functions ===

    public fun total_minted_from_gameplay(stats: &TokenStats): u64 {
        stats.total_minted_from_gameplay
    }

    // === Constants accessors for other modules ===

    public fun max_mint_per_battle(): u64 { MAX_MINT_PER_BATTLE }
    public fun max_mint_per_checkin(): u64 { MAX_MINT_PER_CHECKIN }
    public fun max_mint_per_pass_reward(): u64 { MAX_MINT_PER_PASS_REWARD }

    // === Test helpers ===
    #[test_only]
    public fun init_for_testing(ctx: &mut TxContext) {
        init(ARMADA_TOKEN {}, ctx)
    }
}
