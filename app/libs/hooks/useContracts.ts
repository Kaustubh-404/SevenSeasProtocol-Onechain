"use client";

import { useCallback, useEffect, useState } from "react";
import {
  useCurrentAccount,
  useSuiClient,
  useSuiClientQuery,
  useSignAndExecuteTransaction,
} from "@onelabs/dapp-kit";
import { Transaction } from "@onelabs/sui/transactions";
import { ONECHAIN_CONFIG, MOVE_TARGETS } from "@/lib/config";

const { gameStateId, tokenStatsId, guildRegistryId, battlePassConfigId, shipRegistryId, clockObjectId } = ONECHAIN_CONFIG;

// Helper to get a Table ID from the GuildRegistry shared object
async function getGuildRegistryTableId(client: any, fieldName: string): Promise<string | null> {
  try {
    const data = await client.getObject({ id: guildRegistryId, options: { showContent: true } });
    if (!data?.data?.content || data.data.content.dataType !== "moveObject") return null;
    const fields = (data.data.content as any).fields;
    return fields?.[fieldName]?.fields?.id?.id || null;
  } catch { return null; }
}

// ============================================================
// READ HOOKS — use devInspectTransactionBlock or getDynamicFieldObject
// ============================================================

// Hook to get player account data via devInspect
export function usePlayerAccount() {
  const account = useCurrentAccount();

  // Step 1: Fetch GameState to get the players Table ID
  const { data: gameStateData, isLoading: loadingGameState, refetch: refetchGameState } = useSuiClientQuery(
    "getObject",
    {
      id: gameStateId,
      options: { showContent: true },
    },
    { enabled: !!account?.address, refetchInterval: 30000 }
  );

  // Extract the players Table's internal object ID
  const playersTableId = (() => {
    if (!gameStateData?.data?.content || gameStateData.data.content.dataType !== "moveObject") return null;
    const fields = (gameStateData.data.content as any).fields;
    return fields?.players?.fields?.id?.id || null;
  })();

  // Step 2: Query the players Table for this player's data
  const { data: playerField, isLoading: loadingPlayer, refetch: refetchPlayer } = useSuiClientQuery(
    "getDynamicFieldObject",
    {
      parentId: playersTableId || "0x0",
      name: {
        type: "address",
        value: account?.address || "0x0",
      },
    },
    { enabled: !!account?.address && !!playersTableId, refetchInterval: 10000 }
  );

  // Parse player data from the dynamic field content
  const parsePlayerData = () => {
    if (!playerField?.data?.content || playerField.data.content.dataType !== "moveObject") {
      return null;
    }
    const fields = (playerField.data.content as any).fields?.value?.fields;
    if (!fields) return null;
    return {
      boatName: fields.boat_name || "",
      isPirate: fields.is_pirate || false,
      gold: BigInt(fields.gold || 0),
      diamonds: BigInt(fields.diamonds || 0),
      hp: BigInt(fields.hp || 0),
      maxHp: BigInt(fields.max_hp || 0),
      speed: BigInt(fields.speed || 0),
      attack: BigInt(fields.attack || 0),
      defense: BigInt(fields.defense || 0),
      crew: BigInt(fields.crew || 0),
      maxCrew: BigInt(fields.max_crew || 0),
      location: BigInt(fields.location || 0),
      gpm: BigInt(fields.gpm || 0),
      lastCheckIn: BigInt(fields.last_check_in || 0),
      checkInStreak: BigInt(fields.check_in_streak || 0),
      lastWrecked: BigInt(fields.last_wrecked || 0),
      travelEnd: BigInt(fields.travel_end || 0),
      lastGPMClaim: BigInt(fields.last_gpm_claim || 0),
      repairEnd: BigInt(fields.repair_end || 0),
    };
  };

  const accountData = parsePlayerData();

  return {
    accountData,
    isLoading: loadingGameState || loadingPlayer,
    refetch: () => { refetchGameState(); refetchPlayer(); },
    hasAccount: !!accountData && (accountData.hp > 0n || accountData.crew > 0n),
  };
}

// Hook to get ARMADA token balance
export function useTokenBalance() {
  const account = useCurrentAccount();

  const { data: coins, isLoading, refetch } = useSuiClientQuery(
    "getCoins",
    {
      owner: account?.address || "",
      coinType: `${ONECHAIN_CONFIG.packageId}::armada_token::ARMADA_TOKEN`,
    },
    { enabled: !!account?.address, refetchInterval: 15000 }
  );

  // Sum all ARMADA coin balances
  const balance = coins?.data?.reduce(
    (sum, coin) => sum + BigInt(coin.balance),
    0n
  ) || 0n;

  return { balance, isLoading, refetch };
}

// Helper: get a Table's internal object ID from a parent shared object
function useTableId(parentObjectId: string, fieldName: string, enabled: boolean) {
  const { data } = useSuiClientQuery(
    "getObject",
    { id: parentObjectId, options: { showContent: true } },
    { enabled }
  );
  if (!data?.data?.content || data.data.content.dataType !== "moveObject") return null;
  const fields = (data.data.content as any).fields;
  return fields?.[fieldName]?.fields?.id?.id || null;
}

// Hook to get player's guild
export function usePlayerGuild() {
  const account = useCurrentAccount();
  const playerToGuildTableId = useTableId(guildRegistryId, "player_to_guild", !!account?.address);

  const { data: guildField, isLoading: loadingGuildId, refetch: refetchGuildId } = useSuiClientQuery(
    "getDynamicFieldObject",
    {
      parentId: playerToGuildTableId || "0x0",
      name: { type: "address", value: account?.address || "0x0" },
    },
    { enabled: !!account?.address && !!playerToGuildTableId, refetchInterval: 15000 }
  );

  const guildId = guildField?.data?.content?.dataType === "moveObject"
    ? BigInt((guildField.data.content as any).fields?.value || 0)
    : 0n;

  // Fetch guild data if player is in a guild
  const guildsTableId = useTableId(guildRegistryId, "guilds", guildId > 0n);

  const { data: guildDataField, isLoading: loadingGuild, refetch: refetchGuild } = useSuiClientQuery(
    "getDynamicFieldObject",
    {
      parentId: guildsTableId || "0x0",
      name: { type: "u64", value: String(guildId) },
    },
    { enabled: guildId > 0n && !!guildsTableId, refetchInterval: 15000 }
  );

  const guildData = (() => {
    if (!guildDataField?.data?.content || guildDataField.data.content.dataType !== "moveObject") return null;
    const fields = (guildDataField.data.content as any).fields?.value?.fields;
    if (!fields) return null;
    return {
      name: fields.name || "",
      leader: fields.leader || "0x0",
      createdAt: BigInt(fields.created_at || 0),
      memberCount: BigInt(fields.member_count || 0),
      treasury: BigInt(fields.treasury || 0),
      isActive: fields.is_active || false,
      totalBattlesWon: BigInt(fields.total_battles_won || 0),
      logo: fields.logo || "",
      level: BigInt(fields.level || 0),
    };
  })();

  return {
    guildId,
    guildData,
    isLoading: loadingGuildId || loadingGuild,
    inGuild: guildId > 0n,
    refetch: () => { refetchGuildId(); refetchGuild(); },
  };
}

// Hook to get player's battle pass
export function usePlayerBattlePass() {
  const account = useCurrentAccount();
  const playerPassesTableId = useTableId(battlePassConfigId, "player_passes", !!account?.address);

  // Fetch season info from BattlePassConfig
  const { data: configData, isLoading: loadingConfig } = useSuiClientQuery(
    "getObject",
    { id: battlePassConfigId, options: { showContent: true } },
    { enabled: !!account?.address, refetchInterval: 30000 }
  );

  const seasonInfo = (() => {
    if (!configData?.data?.content || configData.data.content.dataType !== "moveObject") return null;
    const fields = (configData.data.content as any).fields;
    return {
      currentSeason: BigInt(fields?.current_season || 0),
      seasonStartTime: BigInt(fields?.season_start_time || 0),
      seasonEndTime: BigInt(fields?.season_end_time || 0),
    };
  })();

  // Fetch player pass data
  const { data: passField, isLoading: loadingPass, refetch } = useSuiClientQuery(
    "getDynamicFieldObject",
    {
      parentId: playerPassesTableId || "0x0",
      name: { type: "address", value: account?.address || "0x0" },
    },
    { enabled: !!account?.address && !!playerPassesTableId, refetchInterval: 15000 }
  );

  const passData = (() => {
    if (!passField?.data?.content || passField.data.content.dataType !== "moveObject") return null;
    const fields = (passField.data.content as any).fields?.value?.fields;
    if (!fields) return null;
    return {
      season: BigInt(fields.season || 0),
      level: BigInt(fields.level || 0),
      experience: BigInt(fields.experience || 0),
      isPremium: fields.is_premium || false,
      lastRewardClaimed: BigInt(fields.last_reward_claimed || 0),
      createdAt: BigInt(fields.created_at || 0),
    };
  })();

  return {
    passData,
    seasonInfo,
    isLoading: loadingConfig || loadingPass,
    refetch,
    hasActivePass: !!passData && seasonInfo ? passData.season === seasonInfo.currentSeason : false,
  };
}

// Hook to get player's ship NFTs
export function usePlayerShips() {
  const account = useCurrentAccount();

  // Query owned ShipNFT objects
  const { data: ownedObjects, isLoading, refetch } = useSuiClientQuery(
    "getOwnedObjects",
    {
      owner: account?.address || "",
      filter: {
        StructType: `${ONECHAIN_CONFIG.packageId}::ship_nft::ShipNFT`,
      },
      options: { showContent: true },
    },
    { enabled: !!account?.address, refetchInterval: 15000 }
  );

  const rawShips = ownedObjects?.data || [];

  const ships = rawShips.map((obj: any) => {
    const fields = obj.data?.content?.fields;
    if (!fields) return null;
    return {
      objectId: obj.data?.objectId || "",
      tokenId: BigInt(fields.token_id || 0),
      battlePower: BigInt(fields.battle_power || 0),
      yieldRate: BigInt(fields.yield_rate || 0),
      lastYieldClaim: BigInt(fields.last_yield_claim || 0),
      totalYieldGenerated: BigInt(fields.total_yield_generated || 0),
      mintedAt: BigInt(fields.minted_at || 0),
      shipClass: fields.ship_class || "Sloop",
      isStaked: fields.is_staked || false,
    };
  }).filter(Boolean);

  const shipIds = ships.map((s: any) => s.tokenId);

  // Calculate total claimable yield across all ships
  const now = BigInt(Math.floor(Date.now() / 1000));
  const totalYield = ships.reduce((sum: bigint, ship: any) => {
    const elapsed = now - ship.lastYieldClaim;
    if (elapsed <= 0n) return sum;
    let yieldAmount = (ship.battlePower * ship.yieldRate * elapsed * 1_000_000_000n) /
      (10000n * 86400n);
    if (ship.isStaked) yieldAmount *= 2n;
    return sum + yieldAmount;
  }, 0n);

  return {
    shipIds,
    ships,
    totalYield,
    shipCount: ships.length,
    isLoading,
    refetch,
  };
}

// Hook to get claimable gold (calculated client-side from player data)
export function useClaimableGold() {
  const { accountData, isLoading, refetch } = usePlayerAccount();

  const claimableGold = (() => {
    if (!accountData) return 0n;
    const gpm = accountData.gpm;
    const lastClaim = accountData.lastGPMClaim;
    const hp = accountData.hp;
    if (gpm === 0n || hp === 0n) return 0n;
    const now = BigInt(Math.floor(Date.now() / 1000));
    const elapsed = now - lastClaim;
    const cycles = elapsed / 10n; // GPM_CYCLE_SECONDS = 10
    return gpm * cycles;
  })();

  return { claimableGold, isLoading, refetch };
}

// Hook to get guild dividends
export function useClaimableDividends() {
  const account = useCurrentAccount();
  const { guildId } = usePlayerGuild();
  const client = useSuiClient();

  const [dividends, setDividends] = useState(0n);
  const [isLoading, setIsLoading] = useState(false);

  const fetchDividends = useCallback(async () => {
    if (!account?.address || guildId <= 0n) { setDividends(0n); return; }
    setIsLoading(true);
    try {
      // Read guild treasury
      const guildsTableId = await getGuildRegistryTableId(client, "guilds");
      if (!guildsTableId) { setDividends(0n); return; }
      const guildResult = await client.getDynamicFieldObject({
        parentId: guildsTableId,
        name: { type: "u64", value: String(guildId) },
      });
      if (!guildResult?.data?.content || guildResult.data.content.dataType !== "moveObject") { setDividends(0n); return; }
      const guildFields = (guildResult.data.content as any).fields?.value?.fields;
      const treasury = BigInt(guildFields?.treasury || 0);
      if (treasury === 0n) { setDividends(0n); return; }

      // Read member contribution
      const memberContrTableId = await getGuildRegistryTableId(client, "member_contribution");
      if (!memberContrTableId) { setDividends(0n); return; }
      const guildContrResult = await client.getDynamicFieldObject({
        parentId: memberContrTableId,
        name: { type: "u64", value: String(guildId) },
      });
      if (!guildContrResult?.data?.content || guildContrResult.data.content.dataType !== "moveObject") { setDividends(0n); return; }
      const innerTableId = (guildContrResult.data.content as any).fields?.value?.fields?.id?.id;
      if (!innerTableId) { setDividends(0n); return; }

      // Get my contribution
      const myContrResult = await client.getDynamicFieldObject({
        parentId: innerTableId,
        name: { type: "address", value: account.address },
      });
      if (!myContrResult?.data?.content || myContrResult.data.content.dataType !== "moveObject") { setDividends(0n); return; }
      const myContr = BigInt((myContrResult.data.content as any).fields?.value || 0);
      if (myContr === 0n) { setDividends(0n); return; }

      // Get guild members to calculate total contribution
      const guildMembersTableId = await getGuildRegistryTableId(client, "guild_members");
      if (!guildMembersTableId) { setDividends(treasury); return; }
      const membersResult = await client.getDynamicFieldObject({
        parentId: guildMembersTableId,
        name: { type: "u64", value: String(guildId) },
      });
      let totalContr = myContr;
      if (membersResult?.data?.content?.dataType === "moveObject") {
        const membersArray = (membersResult.data.content as any).fields?.value || [];
        // Fetch each member's contribution
        const contrPromises = membersArray
          .map((m: any) => m?.fields?.member_address)
          .filter((addr: string) => addr && addr !== account.address)
          .map((addr: string) =>
            client.getDynamicFieldObject({
              parentId: innerTableId,
              name: { type: "address", value: addr },
            }).then(r => {
              if (r?.data?.content?.dataType === "moveObject") {
                return BigInt((r.data.content as any).fields?.value || 0);
              }
              return 0n;
            }).catch(() => 0n)
          );
        const otherContrs = await Promise.all(contrPromises);
        totalContr = otherContrs.reduce((sum: bigint, c: bigint) => sum + c, myContr);
      }

      const share = totalContr > 0n ? (treasury * myContr) / totalContr : 0n;
      setDividends(share);
    } catch {
      setDividends(0n);
    } finally {
      setIsLoading(false);
    }
  }, [account?.address, guildId, client]);

  useEffect(() => { fetchDividends(); }, [fetchDividends]);

  return { dividends, isLoading, refetch: fetchDividends };
}

// Hook for unclaimed battle pass rewards
export function useUnclaimedRewards() {
  const { passData, seasonInfo } = usePlayerBattlePass();
  const MAX_LEVEL = 20;

  const unclaimedLevels = (() => {
    if (!passData || !seasonInfo || passData.season !== seasonInfo.currentSeason) return [];
    const currentLevel = Number(passData.level);
    const lastClaimed = Number(passData.lastRewardClaimed);
    const levels: number[] = [];
    for (let i = lastClaimed + 1; i <= currentLevel && i <= MAX_LEVEL; i++) {
      levels.push(i);
    }
    return levels;
  })();

  // Calculate rewards per level (matches battle_pass.move initialize_pass_levels)
  let totalGold = 0n, totalDiamonds = 0n, totalArmada = 0n;
  const isPremium = passData?.isPremium || false;
  for (const level of unclaimedLevels) {
    let gold: bigint, diamonds: bigint, armada: bigint;
    if (level <= 7) {
      gold = BigInt(20 * level);
      diamonds = 0n;
      armada = 1_000_000_000n;
    } else if (level <= 14) {
      gold = BigInt(40 * level);
      diamonds = level % 5 === 0 ? 1n : 0n;
      armada = 2_000_000_000n;
    } else {
      gold = BigInt(80 * level);
      diamonds = level % 3 === 0 ? 2n : 0n;
      armada = 5_000_000_000n;
    }
    if (isPremium) {
      gold = (gold * 150n) / 100n;
      armada = (armada * 150n) / 100n;
    }
    totalGold += gold;
    totalDiamonds += diamonds;
    totalArmada += armada;
  }

  return {
    levels: unclaimedLevels,
    totalGold,
    totalDiamonds,
    totalArmada,
    isLoading: false,
    refetch: () => {},
  };
}

// Hook for top guilds
export function useTopGuilds(count: number = 10) {
  const client = useSuiClient();
  const [guilds, setGuilds] = useState<{ guildIds: bigint[]; scores: bigint[] }>({ guildIds: [], scores: [] });
  const [isLoading, setIsLoading] = useState(false);

  const fetchGuilds = useCallback(async () => {
    setIsLoading(true);
    try {
      // Get next_guild_id to know how many guilds exist
      const registryData = await client.getObject({ id: guildRegistryId, options: { showContent: true } });
      if (!registryData?.data?.content || registryData.data.content.dataType !== "moveObject") return;
      const registryFields = (registryData.data.content as any).fields;
      const nextGuildId = Number(registryFields?.next_guild_id || 1);
      const guildsTableId = registryFields?.guilds?.fields?.id?.id;
      if (!guildsTableId || nextGuildId <= 1) { setGuilds({ guildIds: [], scores: [] }); return; }

      const guildScores: { id: bigint; score: bigint }[] = [];
      for (let i = 1; i < nextGuildId; i++) {
        try {
          const result = await client.getDynamicFieldObject({
            parentId: guildsTableId,
            name: { type: "u64", value: String(i) },
          });
          if (result?.data?.content?.dataType === "moveObject") {
            const fields = (result.data.content as any).fields?.value?.fields;
            if (fields?.is_active) {
              const score = BigInt(fields.total_battles_won || 0) * 100n + BigInt(fields.member_count || 0) * 10n + BigInt(fields.treasury || 0);
              guildScores.push({ id: BigInt(i), score });
            }
          }
        } catch { /* skip */ }
      }

      guildScores.sort((a, b) => (b.score > a.score ? 1 : b.score < a.score ? -1 : 0));
      const top = guildScores.slice(0, count);
      setGuilds({ guildIds: top.map(g => g.id), scores: top.map(g => g.score) });
    } catch {
      setGuilds({ guildIds: [], scores: [] });
    } finally {
      setIsLoading(false);
    }
  }, [client, count]);

  useEffect(() => { fetchGuilds(); }, [fetchGuilds]);

  return { ...guilds, isLoading, refetch: fetchGuilds };
}

// Hook for rankings (top players by score)
export function useRanking(count: number = 10) {
  const client = useSuiClient();
  const [ranking, setRanking] = useState<{ addresses: string[]; scores: bigint[] }>({ addresses: [], scores: [] });
  const [isLoading, setIsLoading] = useState(false);

  const fetchRanking = useCallback(async () => {
    setIsLoading(true);
    try {
      const gameState = await client.getObject({ id: gameStateId, options: { showContent: true } });
      if (!gameState?.data?.content || gameState.data.content.dataType !== "moveObject") return;
      const fields = (gameState.data.content as any).fields;
      const playerList: string[] = fields?.player_list || [];
      const playersTableId = fields?.players?.fields?.id?.id;
      if (!playersTableId || playerList.length === 0) { setRanking({ addresses: [], scores: [] }); return; }

      const playerScores: { address: string; score: bigint }[] = [];
      for (let i = 0; i < playerList.length; i += 5) {
        const batch = playerList.slice(i, i + 5);
        const results = await Promise.all(batch.map(addr =>
          client.getDynamicFieldObject({
            parentId: playersTableId,
            name: { type: "address", value: addr },
          }).catch(() => null)
        ));
        results.forEach((result, idx) => {
          if (!result?.data?.content || result.data.content.dataType !== "moveObject") return;
          const f = (result.data.content as any).fields?.value?.fields;
          if (!f) return;
          const gold = BigInt(f.gold || 0);
          const gpm = BigInt(f.gpm || 0);
          const attack = BigInt(f.attack || 0);
          const defense = BigInt(f.defense || 0);
          const speed = BigInt(f.speed || 0);
          const score = gold + gpm * 100n + (attack + defense + speed) * 50n;
          playerScores.push({ address: batch[idx], score });
        });
      }

      playerScores.sort((a, b) => (b.score > a.score ? 1 : b.score < a.score ? -1 : 0));
      const top = playerScores.slice(0, count);
      setRanking({ addresses: top.map(p => p.address), scores: top.map(p => p.score) });
    } catch {
      setRanking({ addresses: [], scores: [] });
    } finally {
      setIsLoading(false);
    }
  }, [client, count]);

  useEffect(() => { fetchRanking(); }, [fetchRanking]);

  return { ...ranking, isLoading, refetch: fetchRanking };
}

// ============================================================
// WRITE HOOKS — build Programmable Transaction Blocks
// ============================================================

export function useGameTransaction() {
  const { mutate: signAndExecute, isPending, isSuccess, isError, error } =
    useSignAndExecuteTransaction();

  const createAccount = useCallback(
    (boatName: string, isPirate: boolean, startLocation: number) => {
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
    },
    [signAndExecute]
  );

  const checkIn = useCallback(() => {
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
  }, [signAndExecute]);

  const claimGPM = useCallback(() => {
    const tx = new Transaction();
    tx.moveCall({
      target: MOVE_TARGETS.claimGPM,
      arguments: [
        tx.object(gameStateId),
        tx.object(clockObjectId),
      ],
    });
    return signAndExecute({ transaction: tx });
  }, [signAndExecute]);

  const buyUpgrade = useCallback(
    (upgradeId: number) => {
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
    },
    [signAndExecute]
  );

  const attack = useCallback(
    (defenderAddress: string) => {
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
    },
    [signAndExecute]
  );

  const travel = useCallback(
    (toLocation: number, fast: boolean) => {
      const tx = new Transaction();
      tx.moveCall({
        target: MOVE_TARGETS.travel,
        arguments: [
          tx.object(gameStateId),
          tx.pure.u64(toLocation),
          tx.pure.bool(fast),
          tx.object(clockObjectId),
        ],
      });
      return signAndExecute({ transaction: tx });
    },
    [signAndExecute]
  );

  const repairShip = useCallback(
    (repairType: number) => {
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
    },
    [signAndExecute]
  );

  const completeRepair = useCallback(() => {
    const tx = new Transaction();
    tx.moveCall({
      target: MOVE_TARGETS.completeRepair,
      arguments: [
        tx.object(gameStateId),
        tx.object(clockObjectId),
      ],
    });
    return signAndExecute({ transaction: tx });
  }, [signAndExecute]);

  const hireCrew = useCallback(() => {
    const tx = new Transaction();
    tx.moveCall({
      target: MOVE_TARGETS.hireCrew,
      arguments: [
        tx.object(gameStateId),
        tx.object(clockObjectId),
      ],
    });
    return signAndExecute({ transaction: tx });
  }, [signAndExecute]);

  return {
    createAccount,
    checkIn,
    claimGPM,
    buyUpgrade,
    attack,
    batchAttack: attack, // Single attack for MVP (no batch in Move)
    travel,
    repairShip,
    completeRepair,
    hireCrew,
    isPending,
    isSuccess,
    isError,
    error,
  };
}

// Hook for guild transactions
export function useGuildTransaction() {
  const { mutate: signAndExecute, isPending, isSuccess, isError } =
    useSignAndExecuteTransaction();

  const createGuild = useCallback(
    (name: string, logo: string = "") => {
      const tx = new Transaction();
      tx.moveCall({
        target: MOVE_TARGETS.createGuild,
        arguments: [
          tx.object(guildRegistryId),
          tx.object(gameStateId),
          tx.pure.string(name),
          tx.pure.string(logo),
          tx.object(clockObjectId),
        ],
      });
      return signAndExecute({ transaction: tx });
    },
    [signAndExecute]
  );

  const joinGuild = useCallback(
    (guildId: number) => {
      const tx = new Transaction();
      tx.moveCall({
        target: MOVE_TARGETS.joinGuild,
        arguments: [
          tx.object(guildRegistryId),
          tx.pure.u64(guildId),
          tx.object(clockObjectId),
        ],
      });
      return signAndExecute({ transaction: tx });
    },
    [signAndExecute]
  );

  const leaveGuild = useCallback(() => {
    const tx = new Transaction();
    tx.moveCall({
      target: MOVE_TARGETS.leaveGuild,
      arguments: [tx.object(guildRegistryId)],
    });
    return signAndExecute({ transaction: tx });
  }, [signAndExecute]);

  const claimDividends = useCallback(() => {
    const tx = new Transaction();
    tx.moveCall({
      target: MOVE_TARGETS.claimGuildDividends,
      arguments: [
        tx.object(guildRegistryId),
        tx.object(gameStateId),
      ],
    });
    return signAndExecute({ transaction: tx });
  }, [signAndExecute]);

  const addTreasuryReward = useCallback(
    (memberAddress: string, goldAmount: number) => {
      const tx = new Transaction();
      tx.moveCall({
        target: MOVE_TARGETS.addTreasuryReward,
        arguments: [
          tx.object(guildRegistryId),
          tx.pure.address(memberAddress),
          tx.pure.u64(goldAmount),
        ],
      });
      return signAndExecute({ transaction: tx });
    },
    [signAndExecute]
  );

  const startGuildWar = useCallback(
    (targetGuildId: number) => {
      const tx = new Transaction();
      tx.moveCall({
        target: MOVE_TARGETS.startGuildWar,
        arguments: [
          tx.object(guildRegistryId),
          tx.pure.u64(targetGuildId),
          tx.object(clockObjectId),
        ],
      });
      return signAndExecute({ transaction: tx });
    },
    [signAndExecute]
  );

  const endGuildWar = useCallback(
    (warId: number) => {
      const tx = new Transaction();
      tx.moveCall({
        target: MOVE_TARGETS.endGuildWar,
        arguments: [
          tx.object(guildRegistryId),
          tx.pure.u64(warId),
          tx.object(clockObjectId),
        ],
      });
      return signAndExecute({ transaction: tx });
    },
    [signAndExecute]
  );

  const transferLeadership = useCallback(
    (newLeader: string) => {
      const tx = new Transaction();
      tx.moveCall({
        target: MOVE_TARGETS.transferLeadership,
        arguments: [
          tx.object(guildRegistryId),
          tx.pure.address(newLeader),
        ],
      });
      return signAndExecute({ transaction: tx });
    },
    [signAndExecute]
  );

  const promoteToOfficer = useCallback(
    (member: string) => {
      const tx = new Transaction();
      tx.moveCall({
        target: MOVE_TARGETS.promoteToOfficer,
        arguments: [
          tx.object(guildRegistryId),
          tx.pure.address(member),
        ],
      });
      return signAndExecute({ transaction: tx });
    },
    [signAndExecute]
  );

  return {
    createGuild, joinGuild, leaveGuild, claimDividends,
    addTreasuryReward, startGuildWar, endGuildWar, transferLeadership, promoteToOfficer,
    isPending, isSuccess, isError,
  };
}

// Hook for battle pass transactions
export function useBattlePassTransaction() {
  const { mutate: signAndExecute, isPending, isSuccess, isError } =
    useSignAndExecuteTransaction();

  const createPass = useCallback(() => {
    const tx = new Transaction();
    tx.moveCall({
      target: MOVE_TARGETS.createPass,
      arguments: [
        tx.object(battlePassConfigId),
        tx.object(clockObjectId),
      ],
    });
    return signAndExecute({ transaction: tx });
  }, [signAndExecute]);

  const upgradeToPremium = useCallback(
    (armadaCoinId: string) => {
      const tx = new Transaction();
      tx.moveCall({
        target: MOVE_TARGETS.upgradeToPremium,
        arguments: [
          tx.object(battlePassConfigId),
          tx.object(armadaCoinId), // Player's ARMADA coin object
        ],
      });
      return signAndExecute({ transaction: tx });
    },
    [signAndExecute]
  );

  const claimReward = useCallback(
    (level: number) => {
      const tx = new Transaction();
      tx.moveCall({
        target: MOVE_TARGETS.claimLevelReward,
        arguments: [
          tx.object(battlePassConfigId),
          tx.object(gameStateId),
          tx.object(tokenStatsId),
          tx.pure.u64(level),
          tx.object(clockObjectId),
        ],
      });
      return signAndExecute({ transaction: tx });
    },
    [signAndExecute]
  );

  // Claim multiple: just call claimReward in a loop within a single PTB
  const claimMultipleRewards = useCallback(
    (levels: number[]) => {
      const tx = new Transaction();
      levels.forEach((level) => {
        tx.moveCall({
          target: MOVE_TARGETS.claimLevelReward,
          arguments: [
            tx.object(battlePassConfigId),
            tx.object(gameStateId),
            tx.object(tokenStatsId),
            tx.pure.u64(level),
            tx.object(clockObjectId),
          ],
        });
      });
      return signAndExecute({ transaction: tx });
    },
    [signAndExecute]
  );

  const gainExperience = useCallback(
    (playerAddress: string, xp: number, action: string) => {
      const tx = new Transaction();
      tx.moveCall({
        target: MOVE_TARGETS.gainExperience,
        arguments: [
          tx.object(battlePassConfigId),
          tx.pure.address(playerAddress),
          tx.pure.u64(xp),
          tx.pure.string(action),
          tx.object(clockObjectId),
        ],
      });
      return signAndExecute({ transaction: tx });
    },
    [signAndExecute]
  );

  return { createPass, upgradeToPremium, claimReward, claimMultipleRewards, gainExperience, isPending, isSuccess, isError };
}

// Hook for ship NFT transactions
export function useShipNFTTransaction() {
  const { mutate: signAndExecute, isPending, isSuccess, isError, reset } =
    useSignAndExecuteTransaction();

  const mintShip = useCallback(() => {
    const tx = new Transaction();
    tx.moveCall({
      target: MOVE_TARGETS.mintShip,
      arguments: [
        tx.object(shipRegistryId),
        tx.object(gameStateId),
        tx.object(clockObjectId),
      ],
    });
    return signAndExecute({ transaction: tx });
  }, [signAndExecute]);

  const claimYield = useCallback(
    (shipObjectId: string) => {
      const tx = new Transaction();
      tx.moveCall({
        target: MOVE_TARGETS.claimYield,
        arguments: [
          tx.object(shipObjectId),
          tx.object(gameStateId),
          tx.object(tokenStatsId),
          tx.object(clockObjectId),
        ],
      });
      return signAndExecute({ transaction: tx });
    },
    [signAndExecute]
  );

  const stakeShip = useCallback(
    (shipObjectId: string) => {
      const tx = new Transaction();
      tx.moveCall({
        target: MOVE_TARGETS.stakeShip,
        arguments: [
          tx.object(shipObjectId),
          tx.object(gameStateId),
          tx.object(tokenStatsId),
          tx.object(clockObjectId),
        ],
      });
      return signAndExecute({ transaction: tx });
    },
    [signAndExecute]
  );

  const claimAllYields = useCallback(
    (shipObjectIds: string[]) => {
      const tx = new Transaction();
      shipObjectIds.forEach((id) => {
        tx.moveCall({
          target: MOVE_TARGETS.claimYield,
          arguments: [
            tx.object(id),
            tx.object(gameStateId),
            tx.object(tokenStatsId),
            tx.object(clockObjectId),
          ],
        });
      });
      return signAndExecute({ transaction: tx });
    },
    [signAndExecute]
  );

  const unstakeShip = useCallback(
    (shipObjectId: string) => {
      const tx = new Transaction();
      tx.moveCall({
        target: MOVE_TARGETS.unstakeShip,
        arguments: [
          tx.object(shipObjectId),
        ],
      });
      return signAndExecute({ transaction: tx });
    },
    [signAndExecute]
  );

  return { mintShip, claimYield, claimAllYields, stakeShip, unstakeShip, isPending, isSuccess, isError, reset };
}
