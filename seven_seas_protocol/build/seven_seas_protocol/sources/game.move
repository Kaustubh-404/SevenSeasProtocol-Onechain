/// Core Game Module - Seven Seas Protocol
/// Replaces MantleArmada.sol (940 lines) with Sui Move
///
/// All player state lives in the shared GameState object.
/// PvP attacks mutate both attacker & defender atomically.
/// TreasuryCap<ARMADA_TOKEN> is wrapped here for minting game rewards.
#[allow(lint(self_transfer))]
module seven_seas::game {
    use std::string::{Self, String};
    use one::coin::TreasuryCap;
    use one::table::{Self, Table};
    use one::clock::{Self, Clock};
    use one::event;
    use seven_seas::armada_token::{Self, ARMADA_TOKEN, TokenStats};

    // === Error codes ===
    const E_INVALID_BOAT_NAME: u64 = 100;
    const E_INVALID_LOCATION: u64 = 101;
    const E_ALREADY_HAS_ACCOUNT: u64 = 102;
    const E_NO_ACCOUNT: u64 = 103;
    const E_SHIP_WRECKED: u64 = 104;
    const E_ALREADY_CHECKED_IN: u64 = 105;
    const E_NO_GPM: u64 = 106;
    const E_NO_GOLD_TO_CLAIM: u64 = 107;
    const E_UPGRADE_NOT_EXIST: u64 = 108;
    const E_NOT_ENOUGH_GOLD: u64 = 109;
    const E_NAVY_CANNOT_ATTACK_NAVY: u64 = 110;
    const E_NOT_SAME_LOCATION: u64 = 111;
    const E_IN_TRAVEL: u64 = 112;
    const E_CANNOT_ATTACK_AT_PORT: u64 = 113;
    const E_ONE_SHIP_WRECKED: u64 = 114;
    const E_ALREADY_TRAVELING: u64 = 115;
    const E_SAME_LOCATION: u64 = 116;
    const E_NOT_ENOUGH_DIAMONDS: u64 = 117;
    const E_SHIP_NOT_WRECKED: u64 = 118;
    const E_REPAIR_IN_PROGRESS: u64 = 119;
    const E_NOT_AT_PORT: u64 = 120;
    const E_REPAIR_NOT_READY: u64 = 121;
    const E_NO_REPAIR_IN_PROGRESS: u64 = 122;
    const E_CREW_AT_MAX: u64 = 123;
    const E_INVALID_REFERRAL: u64 = 124;
    const E_CANNOT_REFER_SELF: u64 = 125;
    const E_REFERRER_NO_ACCOUNT: u64 = 126;
    const E_INVALID_REPAIR_TYPE: u64 = 127;

    // === Constants ===
    const GPM_CYCLE_SECONDS: u64 = 10;           // 10-second cycles for OneChain
    const SECONDS_PER_DAY: u64 = 86400;
    const SECONDS_PER_HOUR: u64 = 3600;
    const SECONDS_PER_MINUTE: u64 = 60;

    const PORT25: u64 = 25;
    const PORT55: u64 = 55;
    const PORT89: u64 = 89;

    // Token amounts (9 decimals)
    const ARMADA_PER_BATTLE_WIN: u64 = 1_000_000_000;   // 1 ARMADA
    const ARMADA_PER_CHECKIN: u64 = 1_000_000_000;       // 1 ARMADA
    const REFERRER_ARMADA_REWARD: u64 = 50_000_000_000;  // 50 ARMADA
    const REFEREE_ARMADA_REWARD: u64 = 100_000_000_000;  // 100 ARMADA
    const REFERRER_DIAMOND_REWARD: u64 = 1;
    const REFEREE_GOLD_REWARD: u64 = 200;
    const REFEREE_DIAMOND_REWARD: u64 = 1;

    // Repair types
    const REPAIR_FREE: u8 = 0;
    const REPAIR_GOLD: u8 = 1;
    const REPAIR_DIAMOND: u8 = 2;

    // === Capability ===
    public struct AdminCap has key, store {
        id: UID,
    }

    // === Data Structures ===
    public struct PlayerData has store, drop, copy {
        boat_name: String,
        is_pirate: bool,
        gold: u64,
        diamonds: u64,
        hp: u64,
        max_hp: u64,
        speed: u64,
        attack: u64,
        defense: u64,
        crew: u64,
        max_crew: u64,
        location: u64,
        gpm: u64,
        last_check_in: u64,
        check_in_streak: u64,
        last_wrecked: u64,
        travel_end: u64,
        last_gpm_claim: u64,
        repair_end: u64,
    }

    public struct ReferralData has store, drop, copy {
        referrer: address,
        total_referrals: u64,
        referral_rewards: u64,
    }

    public struct Upgrade has store, drop, copy {
        name: String,
        cost: u64,
        gpm_bonus: u64,
        max_hp_bonus: u64,
        speed_bonus: u64,
        attack_bonus: u64,
        defense_bonus: u64,
        max_crew_bonus: u64,
    }

    /// Shared object holding all game state
    public struct GameState has key {
        id: UID,
        players: Table<address, PlayerData>,
        player_list: vector<address>,
        upgrades: Table<u64, Upgrade>,
        next_upgrade_id: u64,
        purchase_counts: Table<address, vector<u64>>, // player => vec of counts per upgrade
        referral_codes: Table<String, address>,
        player_referral_code: Table<address, String>,
        referral_data: Table<address, ReferralData>,
        treasury_cap: TreasuryCap<ARMADA_TOKEN>,
        referral_counter: u64,
    }

    // === Events ===
    public struct AccountCreated has copy, drop {
        player: address,
        boat_name: String,
        is_pirate: bool,
    }

    public struct CheckInEvent has copy, drop {
        player: address,
        streak: u64,
        reward: u64,
    }

    public struct GPMClaimed has copy, drop {
        player: address,
        amount: u64,
        time_elapsed: u64,
    }

    public struct ShipAttacked has copy, drop {
        attacker: address,
        defender: address,
        destroyed: bool,
    }

    public struct TravelStarted has copy, drop {
        player: address,
        to_location: u64,
        arrive_at: u64,
        fast: bool,
    }

    public struct UpgradePurchased has copy, drop {
        player: address,
        upgrade_id: u64,
    }

    public struct ShipRepaired has copy, drop {
        player: address,
        repair_type: u8,
        cost: u64,
        wait_time: u64,
    }

    public struct CrewHired has copy, drop {
        player: address,
        crew_hired: u64,
        cost: u64,
    }

    public struct ReferralCodeGenerated has copy, drop {
        player: address,
        code: String,
    }

    public struct ReferralUsed has copy, drop {
        referrer: address,
        referee: address,
        code: String,
    }

    public struct ArmadaTokenMinted has copy, drop {
        player: address,
        amount: u64,
        reason: String,
    }

    // === Init ===
    fun init(ctx: &mut TxContext) {
        let admin_cap = AdminCap { id: object::new(ctx) };
        transfer::transfer(admin_cap, ctx.sender());
    }

    /// Initialize the game state. Called once after publishing.
    /// Admin passes in the TreasuryCap received from armada_token init.
    public fun initialize_game(
        _admin: &AdminCap,
        treasury_cap: TreasuryCap<ARMADA_TOKEN>,
        ctx: &mut TxContext,
    ) {
        let game_state = GameState {
            id: object::new(ctx),
            players: table::new(ctx),
            player_list: vector::empty(),
            upgrades: table::new(ctx),
            next_upgrade_id: 0,
            purchase_counts: table::new(ctx),
            referral_codes: table::new(ctx),
            player_referral_code: table::new(ctx),
            referral_data: table::new(ctx),
            treasury_cap,
            referral_counter: 0,
        };
        transfer::share_object(game_state);
    }

    // === Helper functions ===

    fun is_port(location: u64): bool {
        location == PORT25 || location == PORT55 || location == PORT89
    }

    fun get_nearest_port(location: u64): u64 {
        let d25 = if (location > PORT25) { location - PORT25 } else { PORT25 - location };
        let d55 = if (location > PORT55) { location - PORT55 } else { PORT55 - location };
        let d89 = if (location > PORT89) { location - PORT89 } else { PORT89 - location };

        if (d25 <= d55 && d25 <= d89) {
            PORT25
        } else if (d55 <= d89) {
            PORT55
        } else {
            PORT89
        }
    }

    fun generate_referral_code(game: &mut GameState): String {
        game.referral_counter = game.referral_counter + 1;
        let num = game.referral_counter;
        // Simple format: REF_<number>
        let mut code = string::utf8(b"REF_");
        string::append(&mut code, u64_to_string(num));
        code
    }

    fun u64_to_string(mut val: u64): String {
        if (val == 0) {
            return string::utf8(b"0")
        };
        let mut bytes = vector::empty<u8>();
        while (val > 0) {
            vector::push_back(&mut bytes, ((48 + val % 10) as u8));
            val = val / 10;
        };
        vector::reverse(&mut bytes);
        string::utf8(bytes)
    }

    fun calculate_upgrade_cost(base_cost: u64, purchase_count: u64): u64 {
        if (purchase_count == 0) {
            return base_cost
        };
        let mut numerator = base_cost;
        let mut denominator: u64 = 1;
        let mut i = 0;
        while (i < purchase_count) {
            numerator = numerator * 15;
            denominator = denominator * 10;
            i = i + 1;
        };
        numerator / denominator
    }

    fun auto_claim_gpm(player_data: &mut PlayerData, now: u64) {
        if (player_data.hp == 0 || player_data.gpm == 0) {
            return
        };
        let time_elapsed = now - player_data.last_gpm_claim;
        if (time_elapsed == 0) { return };
        let cycles = time_elapsed / GPM_CYCLE_SECONDS;
        let claimable = player_data.gpm * cycles;
        if (claimable > 0) {
            player_data.last_gpm_claim = now;
            player_data.gold = player_data.gold + claimable;
        }
    }

    fun get_purchase_count(game: &GameState, player: address, upgrade_id: u64): u64 {
        if (!table::contains(&game.purchase_counts, player)) {
            return 0
        };
        let counts = table::borrow(&game.purchase_counts, player);
        if ((upgrade_id as u64) >= vector::length(counts)) {
            return 0
        };
        *vector::borrow(counts, (upgrade_id as u64))
    }

    fun increment_purchase_count(game: &mut GameState, player: address, upgrade_id: u64) {
        if (!table::contains(&game.purchase_counts, player)) {
            table::add(&mut game.purchase_counts, player, vector::empty());
        };
        let counts = table::borrow_mut(&mut game.purchase_counts, player);
        // Extend vector if needed
        while (vector::length(counts) <= (upgrade_id as u64)) {
            vector::push_back(counts, 0);
        };
        let count = vector::borrow_mut(counts, (upgrade_id as u64));
        *count = *count + 1;
    }

    fun mint_and_transfer(
        game: &mut GameState,
        stats: &mut TokenStats,
        amount: u64,
        recipient: address,
        ctx: &mut TxContext,
    ) {
        let coin = armada_token::mint_gameplay_tokens(
            &mut game.treasury_cap,
            stats,
            amount,
            ctx,
        );
        transfer::public_transfer(coin, recipient);
    }

    // === Entry functions ===

    /// Create a new player account
    public fun create_account(
        game: &mut GameState,
        _stats: &mut TokenStats,
        boat_name: String,
        is_pirate: bool,
        start_location: u64,
        clock: &Clock,
        ctx: &mut TxContext,
    ) {
        let player = ctx.sender();
        let name_len = string::length(&boat_name);
        assert!(name_len > 0 && name_len <= 12, E_INVALID_BOAT_NAME);
        assert!(start_location <= 100, E_INVALID_LOCATION);
        assert!(!table::contains(&game.players, player), E_ALREADY_HAS_ACCOUNT);

        let now = clock::timestamp_ms(clock) / 1000;

        let player_data = PlayerData {
            boat_name,
            is_pirate,
            gold: 100,
            diamonds: 0,
            hp: 100,
            max_hp: 100,
            speed: 1,
            attack: 1,
            defense: 1,
            crew: 1,
            max_crew: 10,
            location: start_location,
            gpm: 0,
            last_check_in: 0,
            check_in_streak: 0,
            last_wrecked: 0,
            travel_end: 0,
            last_gpm_claim: now,
            repair_end: 0,
        };

        table::add(&mut game.players, player, player_data);
        vector::push_back(&mut game.player_list, player);

        // Generate referral code
        let code = generate_referral_code(game);
        table::add(&mut game.referral_codes, code, player);
        table::add(&mut game.player_referral_code, player, code);

        event::emit(AccountCreated { player, boat_name: *&table::borrow(&game.players, player).boat_name, is_pirate });
        event::emit(ReferralCodeGenerated { player, code: *table::borrow(&game.player_referral_code, player) });
    }

    /// Create account with referral code
    public fun create_account_with_referral(
        game: &mut GameState,
        stats: &mut TokenStats,
        boat_name: String,
        is_pirate: bool,
        start_location: u64,
        referral_code: String,
        clock: &Clock,
        ctx: &mut TxContext,
    ) {
        let player = ctx.sender();
        let name_len = string::length(&boat_name);
        assert!(name_len > 0 && name_len <= 12, E_INVALID_BOAT_NAME);
        assert!(start_location <= 100, E_INVALID_LOCATION);
        assert!(!table::contains(&game.players, player), E_ALREADY_HAS_ACCOUNT);

        // Validate referral code
        assert!(table::contains(&game.referral_codes, referral_code), E_INVALID_REFERRAL);
        let referrer = *table::borrow(&game.referral_codes, referral_code);
        assert!(referrer != player, E_CANNOT_REFER_SELF);
        assert!(table::contains(&game.players, referrer), E_REFERRER_NO_ACCOUNT);

        let now = clock::timestamp_ms(clock) / 1000;

        // Create account with referral bonuses
        let player_data = PlayerData {
            boat_name,
            is_pirate,
            gold: 100 + REFEREE_GOLD_REWARD,       // +200 gold
            diamonds: REFEREE_DIAMOND_REWARD,        // +1 diamond
            hp: 100,
            max_hp: 100,
            speed: 1,
            attack: 1,
            defense: 1,
            crew: 1,
            max_crew: 10,
            location: start_location,
            gpm: 0,
            last_check_in: 0,
            check_in_streak: 0,
            last_wrecked: 0,
            travel_end: 0,
            last_gpm_claim: now,
            repair_end: 0,
        };

        table::add(&mut game.players, player, player_data);
        vector::push_back(&mut game.player_list, player);

        // Generate referral code for new player
        let code = generate_referral_code(game);
        table::add(&mut game.referral_codes, code, player);
        table::add(&mut game.player_referral_code, player, code);

        // Track referral data
        let ref_data = ReferralData {
            referrer,
            total_referrals: 0,
            referral_rewards: 0,
        };
        table::add(&mut game.referral_data, player, ref_data);

        // Update referrer stats
        if (table::contains(&game.referral_data, referrer)) {
            let referrer_data = table::borrow_mut(&mut game.referral_data, referrer);
            referrer_data.total_referrals = referrer_data.total_referrals + 1;
            referrer_data.referral_rewards = referrer_data.referral_rewards + REFERRER_ARMADA_REWARD;
        };

        // Reward referrer: +1 diamond
        let referrer_player = table::borrow_mut(&mut game.players, referrer);
        referrer_player.diamonds = referrer_player.diamonds + REFERRER_DIAMOND_REWARD;

        // Mint ARMADA rewards
        // Referee gets 100 ARMADA
        mint_and_transfer(game, stats, REFEREE_ARMADA_REWARD, player, ctx);
        // Referrer gets 50 ARMADA
        mint_and_transfer(game, stats, REFERRER_ARMADA_REWARD, referrer, ctx);

        event::emit(AccountCreated { player, boat_name: *&table::borrow(&game.players, player).boat_name, is_pirate });
        event::emit(ReferralUsed { referrer, referee: player, code: referral_code });
    }

    /// Daily check-in for rewards
    public fun check_in(
        game: &mut GameState,
        stats: &mut TokenStats,
        clock: &Clock,
        ctx: &mut TxContext,
    ) {
        let player = ctx.sender();
        assert!(table::contains(&game.players, player), E_NO_ACCOUNT);

        let now = clock::timestamp_ms(clock) / 1000;
        let player_data = table::borrow_mut(&mut game.players, player);
        assert!(player_data.hp > 0, E_SHIP_WRECKED);

        let today = now / SECONDS_PER_DAY;
        let last_day = player_data.last_check_in / SECONDS_PER_DAY;
        assert!(last_day < today, E_ALREADY_CHECKED_IN);

        // Update streak
        if (last_day == today - 1) {
            player_data.check_in_streak = player_data.check_in_streak + 1;
        } else {
            player_data.check_in_streak = 1;
        };

        player_data.last_check_in = now;
        let reward = player_data.crew * 25 + 5 * player_data.check_in_streak;
        player_data.gold = player_data.gold + reward;

        event::emit(CheckInEvent { player, streak: player_data.check_in_streak, reward });

        // Mint 1 ARMADA token
        mint_and_transfer(game, stats, ARMADA_PER_CHECKIN, player, ctx);
        event::emit(ArmadaTokenMinted {
            player,
            amount: ARMADA_PER_CHECKIN,
            reason: string::utf8(b"daily_checkin"),
        });
    }

    /// Claim passive gold income (10-second cycles)
    public fun claim_gpm(
        game: &mut GameState,
        clock: &Clock,
        ctx: &mut TxContext,
    ) {
        let player = ctx.sender();
        assert!(table::contains(&game.players, player), E_NO_ACCOUNT);

        let now = clock::timestamp_ms(clock) / 1000;
        let player_data = table::borrow_mut(&mut game.players, player);
        assert!(player_data.hp > 0, E_SHIP_WRECKED);
        assert!(player_data.gpm > 0, E_NO_GPM);

        let time_elapsed = now - player_data.last_gpm_claim;
        let cycles = time_elapsed / GPM_CYCLE_SECONDS;
        let claimable = player_data.gpm * cycles;
        assert!(claimable > 0, E_NO_GOLD_TO_CLAIM);

        player_data.last_gpm_claim = now;
        player_data.gold = player_data.gold + claimable;

        event::emit(GPMClaimed { player, amount: claimable, time_elapsed });
    }

    /// Buy an upgrade with gold
    public fun buy_upgrade(
        game: &mut GameState,
        upgrade_id: u64,
        clock: &Clock,
        ctx: &mut TxContext,
    ) {
        let player = ctx.sender();
        assert!(table::contains(&game.players, player), E_NO_ACCOUNT);
        assert!(table::contains(&game.upgrades, upgrade_id), E_UPGRADE_NOT_EXIST);

        let now = clock::timestamp_ms(clock) / 1000;

        // Auto-claim GPM first
        let player_data = table::borrow_mut(&mut game.players, player);
        auto_claim_gpm(player_data, now);

        // Calculate cost
        let purchase_count = get_purchase_count(game, player, upgrade_id);
        let upgrade = *table::borrow(&game.upgrades, upgrade_id);
        let actual_cost = calculate_upgrade_cost(upgrade.cost, purchase_count);

        let player_data = table::borrow_mut(&mut game.players, player);
        assert!(player_data.gold >= actual_cost, E_NOT_ENOUGH_GOLD);

        player_data.gold = player_data.gold - actual_cost;
        player_data.gpm = player_data.gpm + upgrade.gpm_bonus;
        player_data.max_hp = player_data.max_hp + upgrade.max_hp_bonus;
        player_data.hp = player_data.hp + upgrade.max_hp_bonus;
        player_data.speed = player_data.speed + upgrade.speed_bonus;
        player_data.attack = player_data.attack + upgrade.attack_bonus;
        player_data.defense = player_data.defense + upgrade.defense_bonus;
        player_data.max_crew = player_data.max_crew + upgrade.max_crew_bonus;
        if (player_data.crew > player_data.max_crew) {
            player_data.crew = player_data.max_crew;
        };

        increment_purchase_count(game, player, upgrade_id);

        event::emit(UpgradePurchased { player, upgrade_id });
    }

    /// Attack another player (PvP combat)
    public fun attack_player(
        game: &mut GameState,
        stats: &mut TokenStats,
        defender_addr: address,
        clock: &Clock,
        ctx: &mut TxContext,
    ) {
        let attacker_addr = ctx.sender();
        assert!(table::contains(&game.players, attacker_addr), E_NO_ACCOUNT);
        assert!(table::contains(&game.players, defender_addr), E_NO_ACCOUNT);

        let now = clock::timestamp_ms(clock) / 1000;

        // Read attacker and defender data
        let atk = *table::borrow(&game.players, attacker_addr);
        let def = *table::borrow(&game.players, defender_addr);

        assert!(atk.hp > 0 && def.hp > 0, E_ONE_SHIP_WRECKED);
        assert!(atk.is_pirate || def.is_pirate, E_NAVY_CANNOT_ATTACK_NAVY);
        assert!(atk.location == def.location, E_NOT_SAME_LOCATION);
        assert!(now >= atk.travel_end && now >= def.travel_end, E_IN_TRAVEL);
        assert!(!is_port(atk.location), E_CANNOT_ATTACK_AT_PORT);

        // Calculate damage
        let damage_to_def = if (atk.attack > def.defense) { atk.attack - def.defense } else { 0 };
        let damage_to_atk = if (def.attack > atk.defense) { def.attack - atk.defense } else { 0 };

        // Apply damage to defender
        let mut def_hp = def.hp;
        if (damage_to_def >= def_hp) {
            def_hp = 0;
        } else {
            def_hp = def_hp - damage_to_def;
        };

        // Apply damage to attacker
        let mut atk_hp = atk.hp;
        if (damage_to_atk >= atk_hp) {
            atk_hp = 0;
        } else {
            atk_hp = atk_hp - damage_to_atk;
        };

        let mut destroyed = false;

        // Handle defender destruction
        if (def_hp == 0) {
            let def_data = table::borrow_mut(&mut game.players, defender_addr);
            def_data.hp = 0;
            def_data.crew = 1;
            def_data.last_wrecked = now;
            def_data.location = get_nearest_port(def.location);

            let mut steal = atk.crew * 50;
            if (steal > def_data.gold) { steal = def_data.gold };
            def_data.gold = def_data.gold - steal;

            let atk_data = table::borrow_mut(&mut game.players, attacker_addr);
            atk_data.hp = atk_hp;
            atk_data.gold = atk_data.gold + steal;

            destroyed = true;

            // Mint ARMADA reward to attacker
            mint_and_transfer(game, stats, ARMADA_PER_BATTLE_WIN, attacker_addr, ctx);
        } else {
            // Update defender HP
            let def_data = table::borrow_mut(&mut game.players, defender_addr);
            def_data.hp = def_hp;

            // Update attacker HP
            let atk_data = table::borrow_mut(&mut game.players, attacker_addr);
            atk_data.hp = atk_hp;
        };

        // Handle attacker wrecked
        if (atk_hp == 0) {
            let atk_data = table::borrow_mut(&mut game.players, attacker_addr);
            atk_data.hp = 0;
            atk_data.crew = 1;
            atk_data.last_wrecked = now;
            atk_data.location = get_nearest_port(atk.location);
        };

        event::emit(ShipAttacked { attacker: attacker_addr, defender: defender_addr, destroyed });
    }

    /// Travel to a new location
    public fun travel(
        game: &mut GameState,
        to_location: u64,
        fast: bool,
        clock: &Clock,
        ctx: &mut TxContext,
    ) {
        let player = ctx.sender();
        assert!(table::contains(&game.players, player), E_NO_ACCOUNT);

        let now = clock::timestamp_ms(clock) / 1000;
        let player_data = table::borrow_mut(&mut game.players, player);

        assert!(player_data.hp > 0, E_SHIP_WRECKED);
        assert!(now >= player_data.travel_end, E_ALREADY_TRAVELING);
        assert!(to_location <= 100, E_INVALID_LOCATION);
        assert!(to_location != player_data.location, E_SAME_LOCATION);

        let distance = if (to_location > player_data.location) {
            to_location - player_data.location
        } else {
            player_data.location - to_location
        };

        // Travel time: distance * 1 hour - speed * 5 min * distance
        let mut time = distance * SECONDS_PER_HOUR;
        let discount = player_data.speed * 5 * SECONDS_PER_MINUTE * distance;
        if (discount >= time) {
            time = 0;
        } else {
            time = time - discount;
        };

        if (fast) {
            let mut diamonds_needed = time / SECONDS_PER_HOUR;
            if (diamonds_needed == 0) { diamonds_needed = 1 };
            assert!(player_data.diamonds >= diamonds_needed, E_NOT_ENOUGH_DIAMONDS);
            player_data.diamonds = player_data.diamonds - diamonds_needed;
            time = 0;
        };

        player_data.travel_end = now + time;
        player_data.location = to_location;

        event::emit(TravelStarted { player, to_location, arrive_at: now + time, fast });
    }

    /// Repair a wrecked ship
    public fun repair_ship(
        game: &mut GameState,
        repair_type: u8,
        clock: &Clock,
        ctx: &mut TxContext,
    ) {
        let player = ctx.sender();
        assert!(table::contains(&game.players, player), E_NO_ACCOUNT);

        let now = clock::timestamp_ms(clock) / 1000;
        let player_data = table::borrow_mut(&mut game.players, player);

        assert!(player_data.hp == 0, E_SHIP_NOT_WRECKED);
        assert!(now >= player_data.repair_end, E_REPAIR_IN_PROGRESS);
        assert!(is_port(player_data.location), E_NOT_AT_PORT);

        let base_time_units = (player_data.max_hp + 24) / 25;

        if (repair_type == REPAIR_FREE) {
            let wait_time = base_time_units * 30 * SECONDS_PER_MINUTE;
            player_data.repair_end = now + wait_time;
            event::emit(ShipRepaired { player, repair_type, cost: 0, wait_time });
        } else if (repair_type == REPAIR_GOLD) {
            let cost = player_data.max_hp * 20;
            let wait_time = base_time_units * 5 * SECONDS_PER_MINUTE;

            auto_claim_gpm(player_data, now);
            assert!(player_data.gold >= cost, E_NOT_ENOUGH_GOLD);

            player_data.gold = player_data.gold - cost;
            player_data.repair_end = now + wait_time;
            event::emit(ShipRepaired { player, repair_type, cost, wait_time });
        } else if (repair_type == REPAIR_DIAMOND) {
            assert!(player_data.diamonds >= 1, E_NOT_ENOUGH_DIAMONDS);
            player_data.diamonds = player_data.diamonds - 1;
            player_data.repair_end = now;
            event::emit(ShipRepaired { player, repair_type, cost: 1, wait_time: 0 });
        } else {
            abort E_INVALID_REPAIR_TYPE
        };
    }

    /// Complete ship repair after waiting
    public fun complete_repair(
        game: &mut GameState,
        clock: &Clock,
        ctx: &mut TxContext,
    ) {
        let player = ctx.sender();
        assert!(table::contains(&game.players, player), E_NO_ACCOUNT);

        let now = clock::timestamp_ms(clock) / 1000;
        let player_data = table::borrow_mut(&mut game.players, player);

        assert!(player_data.hp == 0, E_SHIP_NOT_WRECKED);
        assert!(now >= player_data.repair_end, E_REPAIR_NOT_READY);
        assert!(player_data.repair_end > 0, E_NO_REPAIR_IN_PROGRESS);

        // Determine crew based on repair type (instant = full crew, free = half)
        // Must read last_wrecked before resetting it
        let time_taken = player_data.repair_end - player_data.last_wrecked;

        player_data.hp = player_data.max_hp;
        player_data.last_wrecked = 0;
        if (time_taken == 0) {
            player_data.crew = player_data.max_crew;
        } else {
            let base_time_units = (player_data.max_hp + 24) / 25;
            let free_repair_time = base_time_units * 30 * SECONDS_PER_MINUTE;
            if (time_taken >= free_repair_time) {
                player_data.crew = (player_data.max_crew + 1) / 2;
                if (player_data.crew < 1) { player_data.crew = 1 };
            } else {
                player_data.crew = player_data.max_crew;
            };
        };

        player_data.repair_end = 0;
    }

    /// Hire crew at a port
    public fun hire_crew(
        game: &mut GameState,
        clock: &Clock,
        ctx: &mut TxContext,
    ) {
        let player = ctx.sender();
        assert!(table::contains(&game.players, player), E_NO_ACCOUNT);

        let now = clock::timestamp_ms(clock) / 1000;
        let player_data = table::borrow_mut(&mut game.players, player);

        assert!(player_data.hp > 0, E_SHIP_WRECKED);
        assert!(is_port(player_data.location), E_NOT_AT_PORT);
        assert!(player_data.crew < player_data.max_crew, E_CREW_AT_MAX);

        auto_claim_gpm(player_data, now);

        let crew_needed = player_data.max_crew - player_data.crew;
        let total_cost = crew_needed * 10;
        assert!(player_data.gold >= total_cost, E_NOT_ENOUGH_GOLD);

        player_data.gold = player_data.gold - total_cost;
        player_data.crew = player_data.max_crew;

        event::emit(CrewHired { player, crew_hired: crew_needed, cost: total_cost });
    }

    // === Admin functions ===

    /// Add a new upgrade (admin only)
    public fun add_upgrade(
        _admin: &AdminCap,
        game: &mut GameState,
        name: String,
        cost: u64,
        gpm_bonus: u64,
        max_hp_bonus: u64,
        speed_bonus: u64,
        attack_bonus: u64,
        defense_bonus: u64,
        max_crew_bonus: u64,
    ) {
        let id = game.next_upgrade_id;
        let upgrade = Upgrade {
            name,
            cost,
            gpm_bonus,
            max_hp_bonus,
            speed_bonus,
            attack_bonus,
            defense_bonus,
            max_crew_bonus,
        };
        table::add(&mut game.upgrades, id, upgrade);
        game.next_upgrade_id = id + 1;
    }

    /// Admin: add gold to a player (testing)
    public fun admin_add_gold(
        _admin: &AdminCap,
        game: &mut GameState,
        player: address,
        amount: u64,
    ) {
        assert!(table::contains(&game.players, player), E_NO_ACCOUNT);
        let player_data = table::borrow_mut(&mut game.players, player);
        player_data.gold = player_data.gold + amount;
    }

    /// Admin: add diamonds to a player (testing)
    public fun admin_add_diamonds(
        _admin: &AdminCap,
        game: &mut GameState,
        player: address,
        amount: u64,
    ) {
        assert!(table::contains(&game.players, player), E_NO_ACCOUNT);
        let player_data = table::borrow_mut(&mut game.players, player);
        player_data.diamonds = player_data.diamonds + amount;
    }

    // === View functions (callable via devInspect) ===

    /// Get player data
    public fun get_player(game: &GameState, player: address): PlayerData {
        assert!(table::contains(&game.players, player), E_NO_ACCOUNT);
        *table::borrow(&game.players, player)
    }

    /// Check if player has an account
    public fun has_account(game: &GameState, player: address): bool {
        table::contains(&game.players, player)
    }

    /// Get claimable gold from GPM
    public fun get_claimable_gold(game: &GameState, player: address, clock: &Clock): u64 {
        if (!table::contains(&game.players, player)) { return 0 };
        let p = table::borrow(&game.players, player);
        if (p.hp == 0 || p.gpm == 0) { return 0 };
        let now = clock::timestamp_ms(clock) / 1000;
        let time_elapsed = now - p.last_gpm_claim;
        let cycles = time_elapsed / GPM_CYCLE_SECONDS;
        p.gpm * cycles
    }

    /// Get player battle power
    public fun get_player_battle_power(game: &GameState, player: address): u64 {
        assert!(table::contains(&game.players, player), E_NO_ACCOUNT);
        let p = table::borrow(&game.players, player);
        p.attack + p.defense + p.speed
    }

    /// Get player referral code
    public fun get_player_referral_code(game: &GameState, player: address): String {
        assert!(table::contains(&game.player_referral_code, player), E_NO_ACCOUNT);
        *table::borrow(&game.player_referral_code, player)
    }

    /// Check if referral code is valid
    public fun is_valid_referral_code(game: &GameState, code: String): bool {
        table::contains(&game.referral_codes, code)
    }

    /// Get number of players
    public fun player_count(game: &GameState): u64 {
        vector::length(&game.player_list)
    }

    /// Get player address by index (for rankings)
    public fun get_player_at(game: &GameState, index: u64): address {
        *vector::borrow(&game.player_list, index)
    }

    /// Get upgrade cost for a player
    public fun get_upgrade_cost(game: &GameState, upgrade_id: u64, player: address): u64 {
        assert!(table::contains(&game.upgrades, upgrade_id), E_UPGRADE_NOT_EXIST);
        let upgrade = table::borrow(&game.upgrades, upgrade_id);
        let count = get_purchase_count(game, player, upgrade_id);
        calculate_upgrade_cost(upgrade.cost, count)
    }

    // === Friend module accessors ===
    // These allow guild, battle_pass, and ship_nft modules to interact

    /// Deduct gold from a player (used by guild module for creation cost)
    public(package) fun deduct_gold(game: &mut GameState, player: address, amount: u64) {
        assert!(table::contains(&game.players, player), E_NO_ACCOUNT);
        let player_data = table::borrow_mut(&mut game.players, player);
        assert!(player_data.gold >= amount, E_NOT_ENOUGH_GOLD);
        player_data.gold = player_data.gold - amount;
    }

    /// Add gold to a player (used by guild dividends)
    public(package) fun add_gold(game: &mut GameState, player: address, amount: u64) {
        assert!(table::contains(&game.players, player), E_NO_ACCOUNT);
        let player_data = table::borrow_mut(&mut game.players, player);
        player_data.gold = player_data.gold + amount;
    }

    /// Get mutable reference to treasury cap (for other modules to mint)
    public(package) fun borrow_treasury_cap(game: &mut GameState): &mut TreasuryCap<ARMADA_TOKEN> {
        &mut game.treasury_cap
    }

    /// Get player gold (for guild to check affordability)
    public(package) fun get_player_gold(game: &GameState, player: address): u64 {
        assert!(table::contains(&game.players, player), E_NO_ACCOUNT);
        table::borrow(&game.players, player).gold
    }

    // === Test helpers ===
    #[test_only]
    public fun init_for_testing(ctx: &mut TxContext) {
        init(ctx)
    }
}
