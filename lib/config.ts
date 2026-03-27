// OneChain Configuration for Seven Seas Protocol
// All contract interactions use Move package IDs and shared object IDs

// === OneChain Object IDs ===
// These are populated after deploying the Move package to OneChain testnet
// Run: `one client publish --gas-budget 100000000`
// Then run initialization transactions and record the object IDs

export const ONECHAIN_CONFIG = {
  // Deployed Move package ID
  packageId: process.env.NEXT_PUBLIC_PACKAGE_ID || '0x7fb9c555a6c9333f4ca93646b87805171c7802b8fe2b77d1198f055eceeca67f',

  // Shared object IDs (created during initialization)
  gameStateId: process.env.NEXT_PUBLIC_GAME_STATE_ID || '0xeea4dc88de3cde6a684dc5c30db021b0d973190abd4000aa1850aa66a8dd5d9f',
  tokenStatsId: process.env.NEXT_PUBLIC_TOKEN_STATS_ID || '0xd93da8fecb041135021928a80961b169bcb6f43b2567c9ad7bd89f01a05047fb',
  guildRegistryId: process.env.NEXT_PUBLIC_GUILD_REGISTRY_ID || '0x65a1afc7c519fac0a718fa18796801bb23a39efce46886b3e033fa9f4fc8c055',
  battlePassConfigId: process.env.NEXT_PUBLIC_BATTLE_PASS_CONFIG_ID || '0xf1977b02b25d232f9ceb60786ea3f7276e44b5ca75264bb850443e9d3f1e3486',
  shipRegistryId: process.env.NEXT_PUBLIC_SHIP_REGISTRY_ID || '0xbd4fc658ab814e894adedeeea69953abcc6beb356f878154b87dab916f22ca99',

  // Network
  rpcUrl: 'https://rpc-testnet.onelabs.cc:443',
  explorerUrl: 'https://onescan.cc/testnet',
  faucetUrl: 'https://faucet-testnet.onelabs.cc:443',

  // System objects
  clockObjectId: '0x6', // Sui Clock object (always 0x6)
} as const;

// === Move module targets ===
export const MOVE_TARGETS = {
  // Game module
  createAccount: `${ONECHAIN_CONFIG.packageId}::game::create_account`,
  createAccountWithReferral: `${ONECHAIN_CONFIG.packageId}::game::create_account_with_referral`,
  checkIn: `${ONECHAIN_CONFIG.packageId}::game::check_in`,
  claimGPM: `${ONECHAIN_CONFIG.packageId}::game::claim_gpm`,
  buyUpgrade: `${ONECHAIN_CONFIG.packageId}::game::buy_upgrade`,
  attackPlayer: `${ONECHAIN_CONFIG.packageId}::game::attack_player`,
  travel: `${ONECHAIN_CONFIG.packageId}::game::travel`,
  repairShip: `${ONECHAIN_CONFIG.packageId}::game::repair_ship`,
  completeRepair: `${ONECHAIN_CONFIG.packageId}::game::complete_repair`,
  hireCrew: `${ONECHAIN_CONFIG.packageId}::game::hire_crew`,

  // Guild module
  initializeGuild: `${ONECHAIN_CONFIG.packageId}::guild::initialize`,
  createGuild: `${ONECHAIN_CONFIG.packageId}::guild::create_guild`,
  joinGuild: `${ONECHAIN_CONFIG.packageId}::guild::join_guild`,
  leaveGuild: `${ONECHAIN_CONFIG.packageId}::guild::leave_guild`,
  addTreasuryReward: `${ONECHAIN_CONFIG.packageId}::guild::add_treasury_reward`,
  claimGuildDividends: `${ONECHAIN_CONFIG.packageId}::guild::claim_guild_dividends`,
  startGuildWar: `${ONECHAIN_CONFIG.packageId}::guild::start_guild_war`,
  endGuildWar: `${ONECHAIN_CONFIG.packageId}::guild::end_guild_war`,
  transferLeadership: `${ONECHAIN_CONFIG.packageId}::guild::transfer_leadership`,
  promoteToOfficer: `${ONECHAIN_CONFIG.packageId}::guild::promote_to_officer`,

  // Battle Pass module
  createPass: `${ONECHAIN_CONFIG.packageId}::battle_pass::create_pass`,
  upgradeToPremium: `${ONECHAIN_CONFIG.packageId}::battle_pass::upgrade_to_premium`,
  gainExperience: `${ONECHAIN_CONFIG.packageId}::battle_pass::gain_experience`,
  claimLevelReward: `${ONECHAIN_CONFIG.packageId}::battle_pass::claim_level_reward`,

  // Ship NFT module
  mintShip: `${ONECHAIN_CONFIG.packageId}::ship_nft::mint_ship`,
  claimYield: `${ONECHAIN_CONFIG.packageId}::ship_nft::claim_yield`,
  stakeShip: `${ONECHAIN_CONFIG.packageId}::ship_nft::stake_ship`,
  unstakeShip: `${ONECHAIN_CONFIG.packageId}::ship_nft::unstake_ship`,
} as const;

// === Game constants (unchanged from Mantle version) ===
export const GAME_CONSTANTS = {
  GPM_CYCLE_SECONDS: 10,
  BASE_REPAIR_TIME: 5 * 3600,
  PORT_REPAIR_TIME: 1 * 3600,
  PORTS: [25, 55, 89] as const,
  MAX_LOCATION: 100,
  MIN_LOCATION: 0,
  GUILD_CREATION_COST: 500,
  BATTLE_PASS_PREMIUM_COST: 100,
  SHIP_NFT_MIN_POWER: 10,
  DIAMOND_PACKAGES: [
    { cost: 10, diamonds: 1 },
    { cost: 45, diamonds: 5 },
    { cost: 90, diamonds: 10 },
  ] as const,
} as const;

// === Reward constants ===
export const REWARDS = {
  ARMADA_PER_BATTLE_WIN: 1,
  ARMADA_PER_CHECKIN: 1,
  XP_PER_BATTLE_WIN: 10,
  XP_PER_CHECKIN: 5,
  XP_PER_GPM_CLAIM: 1,
  XP_PER_UPGRADE: 3,
} as const;

// === Network info ===
export const NETWORK_CONFIG = {
  name: 'OneChain Testnet',
  nativeCurrency: {
    name: 'OCT',
    symbol: 'OCT',
    decimals: 9,
  },
  explorerUrl: 'https://onescan.cc/testnet',
  rpcUrl: 'https://rpc-testnet.onelabs.cc:443',
} as const;

// Helper to build explorer URL for an object/transaction
export function getExplorerUrl(type: 'object' | 'txblock' | 'address', id: string): string {
  return `${NETWORK_CONFIG.explorerUrl}/${type}/${id}`;
}

// Helper to generate Move call targets dynamically
export function getMoveTarget(module: string, fn: string): string {
  return `${ONECHAIN_CONFIG.packageId}::${module}::${fn}`;
}
