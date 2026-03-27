"use client";

import { useCurrentAccount, useSignAndExecuteTransaction, useSuiClient } from "@onelabs/dapp-kit";
import { Transaction } from "@onelabs/sui/transactions";
import { ONECHAIN_CONFIG, MOVE_TARGETS, GAME_CONSTANTS } from "@/lib/config";
import { useOneChain } from "./useOneChain";

const { gameStateId, tokenStatsId, guildRegistryId, clockObjectId } = ONECHAIN_CONFIG;

/**
 * Compatibility hook that provides the same API as the old Thirdweb-based useGameContract.
 * Used by many existing components (PlayerStatsSection, ShipArea, RepairModal, etc.)
 * All reads use SuiClient directly; all writes build Move Transactions.
 */
export function useGameContract() {
  const account = useCurrentAccount();
  const { isConnected } = useOneChain();
  const client = useSuiClient();
  const { mutateAsync: signAndExecute } = useSignAndExecuteTransaction();

  if (!account || !isConnected) {
    return {
      contract: null,
      isReady: false,
    } as any;
  }

  // === Helper: get Table object ID from GameState ===
  const getTableId = async (fieldName: string): Promise<string | null> => {
    try {
      const gameState = await client.getObject({
        id: gameStateId,
        options: { showContent: true },
      });
      if (!gameState?.data?.content || gameState.data.content.dataType !== "moveObject") return null;
      const fields = (gameState.data.content as any).fields;
      return fields?.[fieldName]?.fields?.id?.id || null;
    } catch {
      return null;
    }
  };

  // === READ FUNCTIONS ===

  const getPlayerAccount = async (address?: string) => {
    const playerAddress = address || account.address;
    try {
      const playersTableId = await getTableId("players");
      if (!playersTableId) return null;
      const result = await client.getDynamicFieldObject({
        parentId: playersTableId,
        name: { type: "address", value: playerAddress },
      });
      if (!result?.data?.content || result.data.content.dataType !== "moveObject") {
        return null;
      }
      const fields = (result.data.content as any).fields?.value?.fields;
      if (!fields) return null;
      // Return as tuple-like array for backward compatibility with parseAccountData
      return [
        fields.boat_name || "",
        fields.is_pirate || false,
        BigInt(fields.gold || 0),
        BigInt(fields.diamonds || 0),
        BigInt(fields.hp || 0),
        BigInt(fields.max_hp || 0),
        BigInt(fields.speed || 0),
        BigInt(fields.attack || 0),
        BigInt(fields.defense || 0),
        BigInt(fields.crew || 0),
        BigInt(fields.max_crew || 0),
        BigInt(fields.location || 0),
        BigInt(fields.gpm || 0),
        BigInt(fields.last_check_in || 0),
        BigInt(fields.check_in_streak || 0),
        BigInt(fields.last_wrecked || 0),
        BigInt(fields.travel_end || 0),
        BigInt(fields.last_gpm_claim || 0),
        BigInt(fields.repair_end || 0),
      ];
    } catch {
      return null;
    }
  };

  const getClaimableGold = async (playerAddress?: string) => {
    const addr = playerAddress || account.address;
    try {
      const accountData = await getPlayerAccount(addr);
      if (!accountData) return 0n;
      const gpm = Number(accountData[12]);
      const lastClaim = Number(accountData[17]);
      const hp = Number(accountData[4]);
      if (gpm === 0 || hp === 0) return 0n;
      const now = Math.floor(Date.now() / 1000);
      const elapsed = now - lastClaim;
      const goldPerSecond = gpm / 60;
      return BigInt(Math.floor(goldPerSecond * elapsed));
    } catch {
      return 0n;
    }
  };

  const getTimeUntilNextGPM = async (playerAddress?: string) => {
    const addr = playerAddress || account.address;
    try {
      const accountData = await getPlayerAccount(addr);
      if (!accountData) return 0n;
      const lastClaim = Number(accountData[17]);
      const now = Math.floor(Date.now() / 1000);
      const cycleTime = GAME_CONSTANTS.GPM_CYCLE_SECONDS;
      const elapsed = now - lastClaim;
      const remaining = cycleTime - (elapsed % cycleTime);
      return BigInt(remaining);
    } catch {
      return 0n;
    }
  };

  // Helper: get player_list from GameState
  const getPlayerList = async (): Promise<string[]> => {
    try {
      const gameState = await client.getObject({
        id: gameStateId,
        options: { showContent: true },
      });
      if (!gameState?.data?.content || gameState.data.content.dataType !== "moveObject") return [];
      const fields = (gameState.data.content as any).fields;
      return fields?.player_list || [];
    } catch {
      return [];
    }
  };

  const getShipsAtLocation = async (location: number) => {
    try {
      const playerList = await getPlayerList();
      const addresses: string[] = [];
      const names: string[] = [];
      const factions: bigint[] = [];

      // Fetch player data in batches of 5
      for (let i = 0; i < playerList.length; i += 5) {
        const batch = playerList.slice(i, i + 5);
        const results = await Promise.all(
          batch.map(addr => getPlayerAccount(addr))
        );
        results.forEach((data, idx) => {
          if (data && Number(data[11]) === location && Number(data[4]) > 0) {
            addresses.push(batch[idx]);
            names.push(data[0] as string);
            factions.push(data[1] ? 1n : 0n);
          }
        });
      }

      return [addresses, names, factions] as [string[], string[], bigint[]];
    } catch {
      return [[], [], []] as [string[], string[], bigint[]];
    }
  };

  const getTopPlayers = async (count: number = 10) => {
    try {
      const playerList = await getPlayerList();
      const playerScores: { address: string; score: bigint }[] = [];

      // Fetch all players in batches of 5
      for (let i = 0; i < playerList.length; i += 5) {
        const batch = playerList.slice(i, i + 5);
        const results = await Promise.all(
          batch.map(addr => getPlayerAccount(addr))
        );
        results.forEach((data, idx) => {
          if (data) {
            // Score = gold + (gpm * 100) + (attack + defense + speed) * 50
            const gold = data[2] as bigint;
            const gpm = data[12] as bigint;
            const attack = data[7] as bigint;
            const defense = data[8] as bigint;
            const speed = data[6] as bigint;
            const score = gold + (gpm * 100n) + (attack + defense + speed) * 50n;
            playerScores.push({ address: batch[idx], score });
          }
        });
      }

      // Sort by score descending and take top N
      playerScores.sort((a, b) => (b.score > a.score ? 1 : b.score < a.score ? -1 : 0));
      const top = playerScores.slice(0, count);

      return [
        top.map(p => p.address),
        top.map(p => p.score),
      ] as [string[], bigint[]];
    } catch {
      return [[], []] as [string[], bigint[]];
    }
  };

  const getPlayer = async (index: number) => {
    try {
      const playerList = await getPlayerList();
      if (index >= playerList.length) return "0x0";
      return playerList[index];
    } catch {
      return "0x0";
    }
  };

  const getUpgrade = async (upgradeId: number) => {
    try {
      const upgradesTableId = await getTableId("upgrades");
      if (!upgradesTableId) return null;
      const result = await client.getDynamicFieldObject({
        parentId: upgradesTableId,
        name: { type: "u64", value: String(upgradeId) },
      });
      if (!result?.data?.content || result.data.content.dataType !== "moveObject") {
        return null;
      }
      const fields = (result.data.content as any).fields?.value?.fields;
      if (!fields) return null;
      return [
        fields.name || "",
        BigInt(fields.cost || 0),
        BigInt(fields.gpm_bonus || 0),
        BigInt(fields.max_hp_bonus || 0),
        BigInt(fields.speed_bonus || 0),
        BigInt(fields.attack_bonus || 0),
        BigInt(fields.defense_bonus || 0),
        BigInt(fields.max_crew_bonus || 0),
      ];
    } catch {
      return null;
    }
  };

  const getUpgradeCost = async (upgradeId: number, playerAddress?: string) => {
    try {
      const upgrade = await getUpgrade(upgradeId);
      if (!upgrade) return 0n;
      const baseCost = upgrade[1] as bigint;
      const count = await getPurchaseCount(upgradeId, playerAddress);
      // Cost formula matches Move contract: baseCost * (15/10)^count
      if (count === 0n) return baseCost;
      let numerator = baseCost;
      let denominator = 1n;
      for (let i = 0n; i < count; i++) {
        numerator = numerator * 15n;
        denominator = denominator * 10n;
      }
      return numerator / denominator;
    } catch {
      return 0n;
    }
  };

  const getPurchaseCount = async (upgradeId: number, playerAddress?: string) => {
    try {
      const addr = playerAddress || account.address;
      const purchaseCountsTableId = await getTableId("purchase_counts");
      if (!purchaseCountsTableId) return 0n;
      const result = await client.getDynamicFieldObject({
        parentId: purchaseCountsTableId,
        name: { type: "address", value: addr },
      });
      if (!result?.data?.content || result.data.content.dataType !== "moveObject") return 0n;
      const counts = (result.data.content as any).fields?.value;
      if (!Array.isArray(counts) || upgradeId >= counts.length) return 0n;
      return BigInt(counts[upgradeId] || 0);
    } catch {
      return 0n;
    }
  };

  const getNextUpgradeId = async () => {
    try {
      const gameState = await client.getObject({
        id: gameStateId,
        options: { showContent: true },
      });
      if (!gameState?.data?.content || gameState.data.content.dataType !== "moveObject") return 0n;
      const fields = (gameState.data.content as any).fields;
      return BigInt(fields?.next_upgrade_id || 0);
    } catch {
      return 0n;
    }
  };

  const getRepairOptions = async (playerAddress?: string) => {
    // Calculate repair options based on player location
    const addr = playerAddress || account.address;
    try {
      const accountData = await getPlayerAccount(addr);
      if (!accountData) return [[0n, 0n, 0n], [0n, 0n, 0n]];
      const location = Number(accountData[11]);
      const isAtPort = GAME_CONSTANTS.PORTS.includes(location as 25 | 55 | 89);
      const baseTime = BigInt(GAME_CONSTANTS.BASE_REPAIR_TIME);
      const portTime = BigInt(GAME_CONSTANTS.PORT_REPAIR_TIME);
      const repairTime = isAtPort ? portTime : baseTime;
      return [
        [50n, 100n, 200n],  // costs in gold
        [repairTime, repairTime / 2n, 0n], // wait times
      ];
    } catch {
      return [[0n, 0n, 0n], [0n, 0n, 0n]];
    }
  };

  const isRepairReady = async (playerAddress?: string) => {
    const addr = playerAddress || account.address;
    try {
      const accountData = await getPlayerAccount(addr);
      if (!accountData) return false;
      const repairEnd = Number(accountData[18]);
      if (repairEnd === 0) return false;
      return Date.now() / 1000 >= repairEnd;
    } catch {
      return false;
    }
  };

  const getHireCrewCost = async (playerAddress?: string) => {
    const addr = playerAddress || account.address;
    try {
      const accountData = await getPlayerAccount(addr);
      if (!accountData) return 0n;
      const crew = Number(accountData[9]);
      // Cost increases with current crew: 50 * (crew + 1)
      return BigInt(50 * (crew + 1));
    } catch {
      return 0n;
    }
  };

  const isPort = async (location: number) => {
    return GAME_CONSTANTS.PORTS.includes(location as 25 | 55 | 89);
  };

  // Referral functions
  const getPlayerReferralCode = async (playerAddress?: string) => {
    try {
      const addr = playerAddress || account.address;
      const tableId = await getTableId("player_referral_code");
      if (!tableId) return "";
      const result = await client.getDynamicFieldObject({
        parentId: tableId,
        name: { type: "address", value: addr },
      });
      if (!result?.data?.content || result.data.content.dataType !== "moveObject") return "";
      return (result.data.content as any).fields?.value || "";
    } catch {
      return "";
    }
  };

  const getReferralStats = async (playerAddress?: string) => {
    try {
      const addr = playerAddress || account.address;
      const code = await getPlayerReferralCode(addr);
      const tableId = await getTableId("referral_data");
      if (!tableId) return [code, addr, 0n, 0n];
      const result = await client.getDynamicFieldObject({
        parentId: tableId,
        name: { type: "address", value: addr },
      });
      if (!result?.data?.content || result.data.content.dataType !== "moveObject") {
        return [code, addr, 0n, 0n];
      }
      const fields = (result.data.content as any).fields?.value?.fields;
      return [
        code,
        fields?.referrer || "0x0",
        BigInt(fields?.total_referrals || 0),
        BigInt(fields?.referral_rewards || 0),
      ];
    } catch {
      return ["", "0x0", 0n, 0n];
    }
  };

  const isValidReferralCode = async (code: string) => {
    try {
      const tableId = await getTableId("referral_codes");
      if (!tableId) return false;
      const result = await client.getDynamicFieldObject({
        parentId: tableId,
        name: { type: "0x1::string::String", value: code },
      });
      return !!result?.data?.content;
    } catch {
      return false;
    }
  };

  // === WRITE FUNCTIONS ===

  const createAccount = async (boatName: string, isPirate: boolean, startLocation: number) => {
    const tx = new Transaction();
    tx.moveCall({
      target: MOVE_TARGETS.createAccount,
      arguments: [
        tx.object(gameStateId),
        tx.object(tokenStatsId),
        tx.pure.string(boatName),
        tx.pure.bool(isPirate),
        tx.pure.u64(startLocation),
        tx.object(clockObjectId),
      ],
    });
    return signAndExecute({ transaction: tx });
  };

  const createAccountWithReferral = async (
    boatName: string,
    isPirate: boolean,
    startLocation: number,
    referralCode: string
  ) => {
    const tx = new Transaction();
    tx.moveCall({
      target: MOVE_TARGETS.createAccountWithReferral,
      arguments: [
        tx.object(gameStateId),
        tx.object(tokenStatsId),
        tx.pure.string(boatName),
        tx.pure.bool(isPirate),
        tx.pure.u64(startLocation),
        tx.pure.string(referralCode),
        tx.object(clockObjectId),
      ],
    });
    return signAndExecute({ transaction: tx });
  };

  const dailyCheckIn = async () => {
    const tx = new Transaction();
    tx.moveCall({
      target: MOVE_TARGETS.checkIn,
      arguments: [
        tx.object(gameStateId),
        tx.object(tokenStatsId),
        tx.object(clockObjectId),
      ],
    });
    return signAndExecute({ transaction: tx });
  };

  const claimGPM = async () => {
    const tx = new Transaction();
    tx.moveCall({
      target: MOVE_TARGETS.claimGPM,
      arguments: [
        tx.object(gameStateId),
        tx.object(clockObjectId),
      ],
    });
    return signAndExecute({ transaction: tx });
  };

  const attackPlayer = async (defenderAddress: string) => {
    const tx = new Transaction();
    tx.moveCall({
      target: MOVE_TARGETS.attackPlayer,
      arguments: [
        tx.object(gameStateId),
        tx.object(tokenStatsId),
        tx.pure.address(defenderAddress),
        tx.object(clockObjectId),
      ],
    });
    return signAndExecute({ transaction: tx });
  };

  const travelToLocation = async (toLocation: number, useFastTravel: boolean = false) => {
    const tx = new Transaction();
    tx.moveCall({
      target: MOVE_TARGETS.travel,
      arguments: [
        tx.object(gameStateId),
        tx.pure.u64(toLocation),
        tx.pure.bool(useFastTravel),
        tx.object(clockObjectId),
      ],
    });
    return signAndExecute({ transaction: tx });
  };

  const buyUpgrade = async (upgradeId: number) => {
    const tx = new Transaction();
    tx.moveCall({
      target: MOVE_TARGETS.buyUpgrade,
      arguments: [
        tx.object(gameStateId),
        tx.pure.u64(upgradeId),
        tx.object(clockObjectId),
      ],
    });
    return signAndExecute({ transaction: tx });
  };

  const repairShip = async (repairType: number) => {
    const tx = new Transaction();
    tx.moveCall({
      target: MOVE_TARGETS.repairShip,
      arguments: [
        tx.object(gameStateId),
        tx.pure.u8(repairType),
        tx.object(clockObjectId),
      ],
    });
    return signAndExecute({ transaction: tx });
  };

  const completeRepair = async () => {
    const tx = new Transaction();
    tx.moveCall({
      target: MOVE_TARGETS.completeRepair,
      arguments: [
        tx.object(gameStateId),
        tx.object(clockObjectId),
      ],
    });
    return signAndExecute({ transaction: tx });
  };

  const hireCrew = async () => {
    const tx = new Transaction();
    tx.moveCall({
      target: MOVE_TARGETS.hireCrew,
      arguments: [
        tx.object(gameStateId),
        tx.object(clockObjectId),
      ],
    });
    return signAndExecute({ transaction: tx });
  };

  // Diamond purchases - not available in OneChain (diamonds are earned via referrals & battle pass)
  const buyDiamonds = async (_packageType: 'small' | 'medium' | 'large') => {
    throw new Error("Diamonds are earned through gameplay (referrals, battle pass rewards). No direct purchase available.");
  };

  // === CONSTANTS AND HELPERS ===

  const GAME_CONSTANTS_OBJ = {
    LOCATIONS: {
      MIN: 0,
      MAX: 100,
      PORTS: [25, 55, 89],
    },
    REPAIR_TIMES: {
      BASE: 5 * 60 * 60,
      PORT: 1 * 60 * 60,
    },
    FACTIONS: {
      PIRATE: true,
      NAVY: false,
    },
    DIAMOND_PACKAGES: [
      { name: 'Small', cost: 10, diamonds: 1 },
      { name: 'Medium', cost: 45, diamonds: 5 },
      { name: 'Large', cost: 90, diamonds: 10 },
    ],
  };

  const isAtPort = (location: number) => {
    return GAME_CONSTANTS_OBJ.LOCATIONS.PORTS.includes(location);
  };

  const calculateTravelTime = (fromLocation: number, toLocation: number, speed: number) => {
    const distance = Math.abs(toLocation - fromLocation);
    const baseTime = distance * 60 * 60;
    const speedReduction = speed * 5 * 60 * distance;
    return Math.max(0, baseTime - speedReduction);
  };

  const calculateDailyReward = (crew: number, streak: number) => {
    return crew * 25 + 5 * streak;
  };

  return {
    isReady: true,
    playerAddress: account.address,

    // Account Management
    getPlayerAccount,
    createAccount,
    createAccountWithReferral,

    // Game Actions
    dailyCheckIn,
    claimGPM,
    getClaimableGold,
    getTimeUntilNextGPM,
    attackPlayer,
    travelToLocation,

    // Upgrades
    getUpgrade,
    getUpgradeCost,
    getPurchaseCount,
    buyUpgrade,
    getNextUpgradeId,

    // Ship Management
    repairShip,
    completeRepair,
    getRepairOptions,
    isRepairReady,

    // Crew Management
    hireCrew,
    getHireCrewCost,

    // World Interaction
    getShipsAtLocation,
    getTopPlayers,
    getPlayer,
    isPort,

    // Economy
    buyDiamonds,

    // Constants and Helpers
    GAME_CONSTANTS: GAME_CONSTANTS_OBJ,
    isAtPort,
    calculateTravelTime,
    calculateDailyReward,

    // Referral System
    getPlayerReferralCode,
    getReferralStats,
    isValidReferralCode,
  };
}
