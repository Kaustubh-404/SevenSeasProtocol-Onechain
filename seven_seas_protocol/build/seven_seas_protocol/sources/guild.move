/// Guild System - Social Layer for Seven Seas Protocol
/// Replaces ArmadaGuild.sol (449 lines) with Sui Move
///
/// GuildRegistry is a shared object holding all guild data.
/// Interacts with GameState for gold deduction and treasury rewards.
module seven_seas::guild {
    use std::string::{Self, String};
    use one::table::{Self, Table};
    use one::clock::{Self, Clock};
    use one::event;
    use seven_seas::game::{Self, GameState};

    // === Error codes ===
    const E_INVALID_GUILD_NAME: u64 = 200;
    const E_ALREADY_IN_GUILD: u64 = 201;
    const E_NOT_IN_GUILD: u64 = 202;
    const E_GUILD_NOT_ACTIVE: u64 = 203;
    const E_INVALID_GUILD_ID: u64 = 204;
    const E_LEADER_CANNOT_LEAVE: u64 = 205;
    const E_ONLY_LEADER: u64 = 206;
    const E_NOT_ENOUGH_MEMBERS_FOR_WAR: u64 = 207;
    const E_CANNOT_WAR_SELF: u64 = 208;
    const E_WAR_ALREADY_COMPLETED: u64 = 209;
    const E_WAR_STILL_ONGOING: u64 = 210;
    const E_NO_TREASURY: u64 = 211;
    const E_NO_CONTRIBUTION: u64 = 212;
    const E_MEMBER_NOT_IN_GUILD: u64 = 213;
    #[allow(unused_const)]
    const E_NOT_ENOUGH_GOLD: u64 = 214;

    // === Constants ===
    const GUILD_CREATION_COST: u64 = 500;
    const MIN_MEMBERS_FOR_WAR: u64 = 3;
    const GUILD_WAR_DURATION: u64 = 604800; // 7 days in seconds
    const TREASURY_FEE_PERCENT: u64 = 10;

    // === Data Structures ===
    public struct GuildData has store, drop, copy {
        name: String,
        leader: address,
        created_at: u64,
        member_count: u64,
        treasury: u64,
        is_active: bool,
        total_battles_won: u64,
        logo: String,
        level: u64,
    }

    public struct GuildMember has store, drop, copy {
        member_address: address,
        joined_at: u64,
        contribution: u64,
        is_officer: bool,
        last_dividend_claim: u64,
    }

    public struct GuildWar has store, drop, copy {
        war_id: u64,
        guild1: u64,
        guild2: u64,
        score1: u64,
        score2: u64,
        start_time: u64,
        end_time: u64,
        completed: bool,
        winner: address,
    }

    /// Shared object holding all guild state
    public struct GuildRegistry has key {
        id: UID,
        guilds: Table<u64, GuildData>,
        player_to_guild: Table<address, u64>,
        guild_members: Table<u64, vector<GuildMember>>,
        member_contribution: Table<u64, Table<address, u64>>,
        guild_wars: Table<u64, GuildWar>,
        next_guild_id: u64,
        next_war_id: u64,
    }

    // === Events ===
    public struct GuildCreated has copy, drop {
        guild_id: u64,
        name: String,
        leader: address,
    }

    public struct MemberJoined has copy, drop {
        guild_id: u64,
        member: address,
    }

    public struct MemberLeft has copy, drop {
        guild_id: u64,
        member: address,
    }

    public struct TreasuryUpdated has copy, drop {
        guild_id: u64,
        amount: u64,
        contributor: address,
    }

    public struct DividendsClaimed has copy, drop {
        guild_id: u64,
        member: address,
        amount: u64,
    }

    public struct GuildWarStarted has copy, drop {
        war_id: u64,
        guild1: u64,
        guild2: u64,
    }

    public struct GuildWarEnded has copy, drop {
        war_id: u64,
        winner_guild: u64,
    }

    public struct GuildLevelUp has copy, drop {
        guild_id: u64,
        new_level: u64,
    }

    public struct LeadershipTransferred has copy, drop {
        guild_id: u64,
        old_leader: address,
        new_leader: address,
    }

    // === Init ===

    /// Initialize the guild registry. Called once after game initialization.
    public fun initialize(
        _admin: &seven_seas::game::AdminCap,
        ctx: &mut TxContext,
    ) {
        let registry = GuildRegistry {
            id: object::new(ctx),
            guilds: table::new(ctx),
            player_to_guild: table::new(ctx),
            guild_members: table::new(ctx),
            member_contribution: table::new(ctx),
            guild_wars: table::new(ctx),
            next_guild_id: 1,
            next_war_id: 1,
        };
        transfer::share_object(registry);
    }

    // === Entry functions ===

    /// Create a new guild (costs 500 gold, deducted from GameState)
    public fun create_guild(
        registry: &mut GuildRegistry,
        game: &mut GameState,
        name: String,
        logo: String,
        clock: &Clock,
        ctx: &mut TxContext,
    ) {
        let player = ctx.sender();
        let name_len = string::length(&name);
        assert!(name_len > 0 && name_len <= 20, E_INVALID_GUILD_NAME);
        assert!(!table::contains(&registry.player_to_guild, player), E_ALREADY_IN_GUILD);

        // Deduct 500 gold from player via game module
        game::deduct_gold(game, player, GUILD_CREATION_COST);

        let now = clock::timestamp_ms(clock) / 1000;
        let guild_id = registry.next_guild_id;

        let guild = GuildData {
            name,
            leader: player,
            created_at: now,
            member_count: 1,
            treasury: 0,
            is_active: true,
            total_battles_won: 0,
            logo,
            level: 1,
        };

        table::add(&mut registry.guilds, guild_id, guild);
        table::add(&mut registry.player_to_guild, player, guild_id);

        // Add creator as first member and officer
        let member = GuildMember {
            member_address: player,
            joined_at: now,
            contribution: 0,
            is_officer: true,
            last_dividend_claim: now,
        };
        let members = vector[member];
        table::add(&mut registry.guild_members, guild_id, members);

        // Initialize contribution table for this guild
        let contr_table = table::new(ctx);
        table::add(&mut registry.member_contribution, guild_id, contr_table);

        registry.next_guild_id = guild_id + 1;

        event::emit(GuildCreated { guild_id, name: *&table::borrow(&registry.guilds, guild_id).name, leader: player });
    }

    /// Join an existing guild
    public fun join_guild(
        registry: &mut GuildRegistry,
        guild_id: u64,
        clock: &Clock,
        ctx: &mut TxContext,
    ) {
        let player = ctx.sender();
        assert!(!table::contains(&registry.player_to_guild, player), E_ALREADY_IN_GUILD);
        assert!(guild_id > 0 && guild_id < registry.next_guild_id, E_INVALID_GUILD_ID);
        assert!(table::borrow(&registry.guilds, guild_id).is_active, E_GUILD_NOT_ACTIVE);

        let now = clock::timestamp_ms(clock) / 1000;

        let guild = table::borrow_mut(&mut registry.guilds, guild_id);
        guild.member_count = guild.member_count + 1;

        table::add(&mut registry.player_to_guild, player, guild_id);

        let member = GuildMember {
            member_address: player,
            joined_at: now,
            contribution: 0,
            is_officer: false,
            last_dividend_claim: now,
        };
        let members = table::borrow_mut(&mut registry.guild_members, guild_id);
        vector::push_back(members, member);

        event::emit(MemberJoined { guild_id, member: player });
    }

    /// Leave current guild
    public fun leave_guild(
        registry: &mut GuildRegistry,
        ctx: &mut TxContext,
    ) {
        let player = ctx.sender();
        assert!(table::contains(&registry.player_to_guild, player), E_NOT_IN_GUILD);

        let guild_id = *table::borrow(&registry.player_to_guild, player);
        let guild = table::borrow(&registry.guilds, guild_id);
        assert!(guild.leader != player, E_LEADER_CANNOT_LEAVE);

        // Decrement member count
        let guild_mut = table::borrow_mut(&mut registry.guilds, guild_id);
        guild_mut.member_count = guild_mut.member_count - 1;

        // Remove from members array
        let members = table::borrow_mut(&mut registry.guild_members, guild_id);
        let len = vector::length(members);
        let mut i = 0;
        while (i < len) {
            if (vector::borrow(members, i).member_address == player) {
                vector::swap_remove(members, i);
                break
            };
            i = i + 1;
        };

        // Reset contribution
        if (table::contains(table::borrow(&registry.member_contribution, guild_id), player)) {
            let contr_table = table::borrow_mut(&mut registry.member_contribution, guild_id);
            *table::borrow_mut(contr_table, player) = 0;
        };

        table::remove(&mut registry.player_to_guild, player);

        event::emit(MemberLeft { guild_id, member: player });
    }

    /// Add treasury reward when a guild member wins a battle
    /// Called by game module or directly by player after winning
    public fun add_treasury_reward(
        registry: &mut GuildRegistry,
        member_addr: address,
        gold_amount: u64,
    ) {
        if (!table::contains(&registry.player_to_guild, member_addr)) { return };
        let guild_id = *table::borrow(&registry.player_to_guild, member_addr);

        let guild = table::borrow_mut(&mut registry.guilds, guild_id);
        if (!guild.is_active) { return };

        // Add 10% of battle loot to treasury
        let treasury_amount = (gold_amount * TREASURY_FEE_PERCENT) / 100;
        guild.treasury = guild.treasury + treasury_amount;
        guild.total_battles_won = guild.total_battles_won + 1;

        // Track member contribution
        let contr_table = table::borrow_mut(&mut registry.member_contribution, guild_id);
        if (table::contains(contr_table, member_addr)) {
            let contr = table::borrow_mut(contr_table, member_addr);
            *contr = *contr + 1;
        } else {
            table::add(contr_table, member_addr, 1);
        };

        // Level up every 50 battles
        if (guild.total_battles_won % 50 == 0) {
            guild.level = guild.level + 1;
            event::emit(GuildLevelUp { guild_id, new_level: guild.level });
        };

        event::emit(TreasuryUpdated { guild_id, amount: treasury_amount, contributor: member_addr });
    }

    /// Claim guild dividends (proportional to contribution)
    public fun claim_guild_dividends(
        registry: &mut GuildRegistry,
        game: &mut GameState,
        ctx: &mut TxContext,
    ) {
        let player = ctx.sender();
        assert!(table::contains(&registry.player_to_guild, player), E_NOT_IN_GUILD);

        let guild_id = *table::borrow(&registry.player_to_guild, player);
        let guild = table::borrow(&registry.guilds, guild_id);
        assert!(guild.treasury > 0, E_NO_TREASURY);

        // Get member's contribution
        let contr_table = table::borrow(&registry.member_contribution, guild_id);
        assert!(table::contains(contr_table, player), E_NO_CONTRIBUTION);
        let member_contr = *table::borrow(contr_table, player);
        assert!(member_contr > 0, E_NO_CONTRIBUTION);

        // Calculate total contribution
        let members = table::borrow(&registry.guild_members, guild_id);
        let mut total_contr: u64 = 0;
        let len = vector::length(members);
        let mut i = 0;
        while (i < len) {
            let m = vector::borrow(members, i);
            if (table::contains(contr_table, m.member_address)) {
                total_contr = total_contr + *table::borrow(contr_table, m.member_address);
            };
            i = i + 1;
        };

        assert!(total_contr > 0, E_NO_CONTRIBUTION);

        // Calculate share
        let share = (guild.treasury * member_contr) / total_contr;
        assert!(share > 0, E_NO_CONTRIBUTION);

        // Deduct from treasury
        let guild_mut = table::borrow_mut(&mut registry.guilds, guild_id);
        guild_mut.treasury = guild_mut.treasury - share;

        // Reset member contribution
        let contr_table_mut = table::borrow_mut(&mut registry.member_contribution, guild_id);
        *table::borrow_mut(contr_table_mut, player) = 0;

        // Add gold to player via game module
        game::add_gold(game, player, share);

        event::emit(DividendsClaimed { guild_id, member: player, amount: share });
    }

    /// Start a guild war
    public fun start_guild_war(
        registry: &mut GuildRegistry,
        target_guild_id: u64,
        clock: &Clock,
        ctx: &mut TxContext,
    ) {
        let player = ctx.sender();
        assert!(table::contains(&registry.player_to_guild, player), E_NOT_IN_GUILD);

        let guild1_id = *table::borrow(&registry.player_to_guild, player);
        let guild1 = table::borrow(&registry.guilds, guild1_id);
        assert!(guild1.leader == player, E_ONLY_LEADER);
        assert!(guild1_id != target_guild_id, E_CANNOT_WAR_SELF);

        let members1 = table::borrow(&registry.guild_members, guild1_id);
        assert!(vector::length(members1) >= MIN_MEMBERS_FOR_WAR, E_NOT_ENOUGH_MEMBERS_FOR_WAR);

        let members2 = table::borrow(&registry.guild_members, target_guild_id);
        assert!(vector::length(members2) >= MIN_MEMBERS_FOR_WAR, E_NOT_ENOUGH_MEMBERS_FOR_WAR);

        let now = clock::timestamp_ms(clock) / 1000;
        let war_id = registry.next_war_id;

        let war = GuildWar {
            war_id,
            guild1: guild1_id,
            guild2: target_guild_id,
            score1: 0,
            score2: 0,
            start_time: now,
            end_time: now + GUILD_WAR_DURATION,
            completed: false,
            winner: @0x0,
        };

        table::add(&mut registry.guild_wars, war_id, war);
        registry.next_war_id = war_id + 1;

        event::emit(GuildWarStarted { war_id, guild1: guild1_id, guild2: target_guild_id });
    }

    /// End a guild war
    public fun end_guild_war(
        registry: &mut GuildRegistry,
        war_id: u64,
        clock: &Clock,
    ) {
        let now = clock::timestamp_ms(clock) / 1000;
        let war = table::borrow_mut(&mut registry.guild_wars, war_id);

        assert!(!war.completed, E_WAR_ALREADY_COMPLETED);
        assert!(now >= war.end_time, E_WAR_STILL_ONGOING);

        let winner_guild_id = if (war.score1 > war.score2) { war.guild1 } else { war.guild2 };

        war.completed = true;
        war.winner = table::borrow(&registry.guilds, winner_guild_id).leader;

        // Bonus battles for winner
        let winner_guild = table::borrow_mut(&mut registry.guilds, winner_guild_id);
        winner_guild.total_battles_won = winner_guild.total_battles_won + 10;

        event::emit(GuildWarEnded { war_id, winner_guild: winner_guild_id });
    }

    /// Transfer leadership
    public fun transfer_leadership(
        registry: &mut GuildRegistry,
        new_leader: address,
        ctx: &mut TxContext,
    ) {
        let player = ctx.sender();
        assert!(table::contains(&registry.player_to_guild, player), E_NOT_IN_GUILD);

        let guild_id = *table::borrow(&registry.player_to_guild, player);
        let guild = table::borrow(&registry.guilds, guild_id);
        assert!(guild.leader == player, E_ONLY_LEADER);
        assert!(table::contains(&registry.player_to_guild, new_leader), E_MEMBER_NOT_IN_GUILD);
        assert!(*table::borrow(&registry.player_to_guild, new_leader) == guild_id, E_MEMBER_NOT_IN_GUILD);

        let old_leader = player;
        let guild_mut = table::borrow_mut(&mut registry.guilds, guild_id);
        guild_mut.leader = new_leader;

        event::emit(LeadershipTransferred { guild_id, old_leader, new_leader });
    }

    /// Promote member to officer
    public fun promote_to_officer(
        registry: &mut GuildRegistry,
        member: address,
        ctx: &mut TxContext,
    ) {
        let player = ctx.sender();
        assert!(table::contains(&registry.player_to_guild, player), E_NOT_IN_GUILD);

        let guild_id = *table::borrow(&registry.player_to_guild, player);
        assert!(table::borrow(&registry.guilds, guild_id).leader == player, E_ONLY_LEADER);
        assert!(table::contains(&registry.player_to_guild, member), E_MEMBER_NOT_IN_GUILD);
        assert!(*table::borrow(&registry.player_to_guild, member) == guild_id, E_MEMBER_NOT_IN_GUILD);

        let members = table::borrow_mut(&mut registry.guild_members, guild_id);
        let len = vector::length(members);
        let mut i = 0;
        while (i < len) {
            if (vector::borrow(members, i).member_address == member) {
                vector::borrow_mut(members, i).is_officer = true;
                break
            };
            i = i + 1;
        };
    }

    // === View functions ===

    public fun get_guild(registry: &GuildRegistry, guild_id: u64): GuildData {
        *table::borrow(&registry.guilds, guild_id)
    }

    public fun get_guild_members(registry: &GuildRegistry, guild_id: u64): vector<GuildMember> {
        *table::borrow(&registry.guild_members, guild_id)
    }

    public fun get_player_guild(registry: &GuildRegistry, player: address): u64 {
        if (!table::contains(&registry.player_to_guild, player)) { return 0 };
        *table::borrow(&registry.player_to_guild, player)
    }

    public fun get_guild_war(registry: &GuildRegistry, war_id: u64): GuildWar {
        *table::borrow(&registry.guild_wars, war_id)
    }

    public fun get_member_contribution(registry: &GuildRegistry, member: address): u64 {
        if (!table::contains(&registry.player_to_guild, member)) { return 0 };
        let guild_id = *table::borrow(&registry.player_to_guild, member);
        let contr_table = table::borrow(&registry.member_contribution, guild_id);
        if (!table::contains(contr_table, member)) { return 0 };
        *table::borrow(contr_table, member)
    }

    public fun get_claimable_dividends(registry: &GuildRegistry, member: address): u64 {
        if (!table::contains(&registry.player_to_guild, member)) { return 0 };
        let guild_id = *table::borrow(&registry.player_to_guild, member);
        let guild = table::borrow(&registry.guilds, guild_id);
        if (guild.treasury == 0) { return 0 };

        let contr_table = table::borrow(&registry.member_contribution, guild_id);
        if (!table::contains(contr_table, member)) { return 0 };
        let member_contr = *table::borrow(contr_table, member);
        if (member_contr == 0) { return 0 };

        let members = table::borrow(&registry.guild_members, guild_id);
        let mut total_contr: u64 = 0;
        let len = vector::length(members);
        let mut i = 0;
        while (i < len) {
            let m = vector::borrow(members, i);
            if (table::contains(contr_table, m.member_address)) {
                total_contr = total_contr + *table::borrow(contr_table, m.member_address);
            };
            i = i + 1;
        };

        if (total_contr == 0) { return 0 };
        (guild.treasury * member_contr) / total_contr
    }

    public fun guild_count(registry: &GuildRegistry): u64 {
        registry.next_guild_id - 1
    }
}
