#[test_only]
module seven_seas::game_tests {
    use sui::test_scenario::{Self as ts};
    use sui::clock::{Self};
    use sui::coin::TreasuryCap;
    use std::string;
    use seven_seas::armada_token::{Self, ARMADA_TOKEN, TokenStats};
    use seven_seas::game::{Self, GameState, AdminCap};

    const ADMIN: address = @0xAD;
    const PLAYER1: address = @0x1;
    const PLAYER2: address = @0x2;

    // === Helper to set up game state ===
    fun setup_game(scenario: &mut ts::Scenario) {
        // Init armada_token module (creates TreasuryCap + TokenStats)
        ts::next_tx(scenario, ADMIN);
        {
            armada_token::init_for_testing(ts::ctx(scenario));
        };

        // Init game module (creates AdminCap)
        ts::next_tx(scenario, ADMIN);
        {
            game::init_for_testing(ts::ctx(scenario));
        };

        // Initialize game with TreasuryCap
        ts::next_tx(scenario, ADMIN);
        {
            let admin_cap = ts::take_from_sender<AdminCap>(scenario);
            let treasury_cap = ts::take_from_sender<TreasuryCap<ARMADA_TOKEN>>(scenario);
            game::initialize_game(&admin_cap, treasury_cap, ts::ctx(scenario));
            ts::return_to_sender(scenario, admin_cap);
        };
    }

    fun create_clock(scenario: &mut ts::Scenario): clock::Clock {
        let mut clock = clock::create_for_testing(ts::ctx(scenario));
        clock::set_for_testing(&mut clock, 1000000); // 1000 seconds in ms
        clock
    }

    // === Tests ===

    #[test]
    fun test_create_account() {
        let mut scenario = ts::begin(ADMIN);
        setup_game(&mut scenario);

        let mut clock = create_clock(&mut scenario);

        // Player1 creates account
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);

            game::create_account(
                &mut game,
                &mut stats,
                string::utf8(b"TestShip"),
                true, // pirate
                50,   // location
                &clock,
                ts::ctx(&mut scenario),
            );

            assert!(game::has_account(&game, PLAYER1));
            assert!(game::player_count(&game) == 1);

            let player = game::get_player(&game, PLAYER1);
            // PlayerData has copy so we can read fields via accessors if available
            // For now just verify account exists

            ts::return_shared(game);
            ts::return_shared(stats);
        };

        clock::destroy_for_testing(clock);
        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = game::E_ALREADY_HAS_ACCOUNT)]
    fun test_create_account_twice_fails() {
        let mut scenario = ts::begin(ADMIN);
        setup_game(&mut scenario);
        let mut clock = create_clock(&mut scenario);

        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::create_account(&mut game, &mut stats, string::utf8(b"Ship1"), true, 50, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        // Second attempt should fail
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::create_account(&mut game, &mut stats, string::utf8(b"Ship2"), false, 25, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        clock::destroy_for_testing(clock);
        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = game::E_INVALID_BOAT_NAME)]
    fun test_empty_name_fails() {
        let mut scenario = ts::begin(ADMIN);
        setup_game(&mut scenario);
        let mut clock = create_clock(&mut scenario);

        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::create_account(&mut game, &mut stats, string::utf8(b""), true, 50, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        clock::destroy_for_testing(clock);
        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = game::E_INVALID_LOCATION)]
    fun test_invalid_location_fails() {
        let mut scenario = ts::begin(ADMIN);
        setup_game(&mut scenario);
        let mut clock = create_clock(&mut scenario);

        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::create_account(&mut game, &mut stats, string::utf8(b"Ship"), true, 150, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        clock::destroy_for_testing(clock);
        ts::end(scenario);
    }

    #[test]
    fun test_daily_checkin() {
        let mut scenario = ts::begin(ADMIN);
        setup_game(&mut scenario);
        let mut clock = create_clock(&mut scenario);

        // Create account
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::create_account(&mut game, &mut stats, string::utf8(b"Pirate"), true, 50, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        // Advance clock to next day (86400 seconds = 86400000 ms)
        clock::set_for_testing(&mut clock, 86400000 + 1000000);

        // Check in
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::check_in(&mut game, &mut stats, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        clock::destroy_for_testing(clock);
        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = game::E_ALREADY_CHECKED_IN)]
    fun test_double_checkin_fails() {
        let mut scenario = ts::begin(ADMIN);
        setup_game(&mut scenario);
        let mut clock = create_clock(&mut scenario);

        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::create_account(&mut game, &mut stats, string::utf8(b"Pirate"), true, 50, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        clock::set_for_testing(&mut clock, 86400000 + 1000000);

        // First check-in
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::check_in(&mut game, &mut stats, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        // Second check-in same day should fail
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::check_in(&mut game, &mut stats, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        clock::destroy_for_testing(clock);
        ts::end(scenario);
    }

    #[test]
    fun test_buy_upgrade() {
        let mut scenario = ts::begin(ADMIN);
        setup_game(&mut scenario);
        let mut clock = create_clock(&mut scenario);

        // Admin adds upgrade
        ts::next_tx(&mut scenario, ADMIN);
        {
            let admin_cap = ts::take_from_sender<AdminCap>(&scenario);
            let mut game = ts::take_shared<GameState>(&scenario);
            game::add_upgrade(
                &admin_cap, &mut game,
                string::utf8(b"Cannon"), // name
                50,   // cost (gold)
                1,    // gpm_bonus
                10,   // max_hp_bonus
                0,    // speed_bonus
                5,    // attack_bonus
                3,    // defense_bonus
                2,    // max_crew_bonus
            );
            ts::return_to_sender(&scenario, admin_cap);
            ts::return_shared(game);
        };

        // Create player
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::create_account(&mut game, &mut stats, string::utf8(b"Buyer"), true, 25, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        // Buy upgrade (player starts with 100 gold, upgrade costs 50)
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            game::buy_upgrade(&mut game, 0, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
        };

        clock::destroy_for_testing(clock);
        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = game::E_NOT_ENOUGH_GOLD)]
    fun test_buy_upgrade_insufficient_gold() {
        let mut scenario = ts::begin(ADMIN);
        setup_game(&mut scenario);
        let mut clock = create_clock(&mut scenario);

        // Admin adds expensive upgrade
        ts::next_tx(&mut scenario, ADMIN);
        {
            let admin_cap = ts::take_from_sender<AdminCap>(&scenario);
            let mut game = ts::take_shared<GameState>(&scenario);
            game::add_upgrade(&admin_cap, &mut game, string::utf8(b"Expensive"), 999, 1, 0, 0, 0, 0, 0);
            ts::return_to_sender(&scenario, admin_cap);
            ts::return_shared(game);
        };

        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::create_account(&mut game, &mut stats, string::utf8(b"Broke"), true, 25, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        // Should fail - only 100 gold, upgrade costs 999
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            game::buy_upgrade(&mut game, 0, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
        };

        clock::destroy_for_testing(clock);
        ts::end(scenario);
    }

    #[test]
    fun test_travel() {
        let mut scenario = ts::begin(ADMIN);
        setup_game(&mut scenario);
        let mut clock = create_clock(&mut scenario);

        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::create_account(&mut game, &mut stats, string::utf8(b"Sailor"), false, 25, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        // Travel from 25 to 55
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            game::travel(&mut game, 55, false, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
        };

        clock::destroy_for_testing(clock);
        ts::end(scenario);
    }

    #[test]
    fun test_referral_system() {
        let mut scenario = ts::begin(ADMIN);
        setup_game(&mut scenario);
        let mut clock = create_clock(&mut scenario);

        // Player1 creates account (gets a referral code)
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::create_account(&mut game, &mut stats, string::utf8(b"Referrer"), true, 50, &clock, ts::ctx(&mut scenario));

            // Verify referral code was generated
            let code = game::get_player_referral_code(&game, PLAYER1);
            assert!(game::is_valid_referral_code(&game, code));

            ts::return_shared(game);
            ts::return_shared(stats);
        };

        // Player2 creates account with Player1's referral code
        ts::next_tx(&mut scenario, PLAYER2);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);

            let code = game::get_player_referral_code(&game, PLAYER1);
            game::create_account_with_referral(
                &mut game, &mut stats,
                string::utf8(b"Referee"), true, 50,
                code, &clock, ts::ctx(&mut scenario),
            );

            assert!(game::has_account(&game, PLAYER2));
            assert!(game::player_count(&game) == 2);

            ts::return_shared(game);
            ts::return_shared(stats);
        };

        clock::destroy_for_testing(clock);
        ts::end(scenario);
    }

    #[test]
    fun test_attack_pirate_vs_navy() {
        let mut scenario = ts::begin(ADMIN);
        setup_game(&mut scenario);
        let mut clock = create_clock(&mut scenario);

        // Create pirate at location 50 (not a port)
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::create_account(&mut game, &mut stats, string::utf8(b"Pirate"), true, 50, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        // Create navy at same location
        ts::next_tx(&mut scenario, PLAYER2);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::create_account(&mut game, &mut stats, string::utf8(b"Navy"), false, 50, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        // Pirate attacks Navy (valid: one is pirate)
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::attack_player(&mut game, &mut stats, PLAYER2, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        clock::destroy_for_testing(clock);
        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = game::E_NAVY_CANNOT_ATTACK_NAVY)]
    fun test_navy_vs_navy_fails() {
        let mut scenario = ts::begin(ADMIN);
        setup_game(&mut scenario);
        let mut clock = create_clock(&mut scenario);

        // Two navy players at same non-port location
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::create_account(&mut game, &mut stats, string::utf8(b"Navy1"), false, 50, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };
        ts::next_tx(&mut scenario, PLAYER2);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::create_account(&mut game, &mut stats, string::utf8(b"Navy2"), false, 50, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        // Navy attacking Navy should fail
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::attack_player(&mut game, &mut stats, PLAYER2, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        clock::destroy_for_testing(clock);
        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = game::E_CANNOT_ATTACK_AT_PORT)]
    fun test_attack_at_port_fails() {
        let mut scenario = ts::begin(ADMIN);
        setup_game(&mut scenario);
        let mut clock = create_clock(&mut scenario);

        // Two players at port 25
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::create_account(&mut game, &mut stats, string::utf8(b"Pirate"), true, 25, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };
        ts::next_tx(&mut scenario, PLAYER2);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::create_account(&mut game, &mut stats, string::utf8(b"Victim"), false, 25, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        // Attack at port should fail
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::attack_player(&mut game, &mut stats, PLAYER2, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        clock::destroy_for_testing(clock);
        ts::end(scenario);
    }

    #[test]
    fun test_repair_ship() {
        let mut scenario = ts::begin(ADMIN);
        setup_game(&mut scenario);
        let mut clock = create_clock(&mut scenario);

        // Create two players at non-port, pirate has high attack
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::create_account(&mut game, &mut stats, string::utf8(b"Strong"), true, 50, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        // Admin boosts player1 attack
        ts::next_tx(&mut scenario, ADMIN);
        {
            let admin_cap = ts::take_from_sender<AdminCap>(&scenario);
            let mut game = ts::take_shared<GameState>(&scenario);
            // Add attack upgrade
            game::add_upgrade(&admin_cap, &mut game, string::utf8(b"BigGun"), 10, 0, 0, 0, 200, 0, 0);
            ts::return_to_sender(&scenario, admin_cap);
            ts::return_shared(game);
        };

        // Player1 buys upgrade to get massive attack
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            game::buy_upgrade(&mut game, 0, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
        };

        ts::next_tx(&mut scenario, PLAYER2);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::create_account(&mut game, &mut stats, string::utf8(b"Weak"), false, 50, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        // Player1 attacks Player2 (should wreck them)
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::attack_player(&mut game, &mut stats, PLAYER2, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        // Player2 is now wrecked and at nearest port. Start free repair.
        ts::next_tx(&mut scenario, PLAYER2);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            game::repair_ship(&mut game, 0, &clock, ts::ctx(&mut scenario)); // 0 = free repair
            ts::return_shared(game);
        };

        // Advance clock past repair time (max_hp=100, base_time_units=4, free_repair = 4*30*60 = 7200s)
        clock::set_for_testing(&mut clock, 1000000 + 7200 * 1000 + 1000);

        // Complete repair
        ts::next_tx(&mut scenario, PLAYER2);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            game::complete_repair(&mut game, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
        };

        clock::destroy_for_testing(clock);
        ts::end(scenario);
    }

    #[test]
    fun test_admin_add_gold() {
        let mut scenario = ts::begin(ADMIN);
        setup_game(&mut scenario);
        let mut clock = create_clock(&mut scenario);

        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::create_account(&mut game, &mut stats, string::utf8(b"Rich"), true, 50, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        ts::next_tx(&mut scenario, ADMIN);
        {
            let admin_cap = ts::take_from_sender<AdminCap>(&scenario);
            let mut game = ts::take_shared<GameState>(&scenario);
            game::admin_add_gold(&admin_cap, &mut game, PLAYER1, 1000);
            game::admin_add_diamonds(&admin_cap, &mut game, PLAYER1, 5);
            ts::return_to_sender(&scenario, admin_cap);
            ts::return_shared(game);
        };

        clock::destroy_for_testing(clock);
        ts::end(scenario);
    }

    #[test]
    fun test_hire_crew() {
        let mut scenario = ts::begin(ADMIN);
        setup_game(&mut scenario);
        let mut clock = create_clock(&mut scenario);

        // Create player at port 25
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::create_account(&mut game, &mut stats, string::utf8(b"Captain"), true, 25, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        // Give extra gold for hiring
        ts::next_tx(&mut scenario, ADMIN);
        {
            let admin_cap = ts::take_from_sender<AdminCap>(&scenario);
            let mut game = ts::take_shared<GameState>(&scenario);
            game::admin_add_gold(&admin_cap, &mut game, PLAYER1, 500);
            ts::return_to_sender(&scenario, admin_cap);
            ts::return_shared(game);
        };

        // Hire crew (player starts with crew=1, max_crew=10, needs 9 crew at 10 gold each = 90 gold)
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            game::hire_crew(&mut game, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
        };

        clock::destroy_for_testing(clock);
        ts::end(scenario);
    }

    #[test]
    fun test_claim_gpm() {
        let mut scenario = ts::begin(ADMIN);
        setup_game(&mut scenario);
        let mut clock = create_clock(&mut scenario);

        // Add a GPM upgrade
        ts::next_tx(&mut scenario, ADMIN);
        {
            let admin_cap = ts::take_from_sender<AdminCap>(&scenario);
            let mut game = ts::take_shared<GameState>(&scenario);
            game::add_upgrade(&admin_cap, &mut game, string::utf8(b"Mine"), 50, 5, 0, 0, 0, 0, 0); // 5 gpm
            ts::return_to_sender(&scenario, admin_cap);
            ts::return_shared(game);
        };

        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let mut stats = ts::take_shared<TokenStats>(&scenario);
            game::create_account(&mut game, &mut stats, string::utf8(b"Miner"), true, 50, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
            ts::return_shared(stats);
        };

        // Buy GPM upgrade
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            game::buy_upgrade(&mut game, 0, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
        };

        // Advance time by 100 seconds (10 GPM cycles)
        clock::set_for_testing(&mut clock, 1000000 + 100 * 1000);

        // Claim GPM
        ts::next_tx(&mut scenario, PLAYER1);
        {
            let mut game = ts::take_shared<GameState>(&scenario);
            let claimable = game::get_claimable_gold(&game, PLAYER1, &clock);
            assert!(claimable == 50); // 5 gpm * 10 cycles = 50 gold

            game::claim_gpm(&mut game, &clock, ts::ctx(&mut scenario));
            ts::return_shared(game);
        };

        clock::destroy_for_testing(clock);
        ts::end(scenario);
    }
}
