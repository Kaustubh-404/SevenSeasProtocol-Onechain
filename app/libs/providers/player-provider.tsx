"use client";

import { createContext, useContext, useState, useEffect, useRef, ReactNode } from "react";
import { useOneChain } from "../hooks/useOneChain";
import { usePlayerAccount } from "../hooks/useContracts";

// Import the PlayerAccount interface from UserBoatPanel
export interface PlayerAccount {
  boatName: string;
  isPirate: boolean;
  gold: number;
  diamonds: number;
  hp: number;
  maxHp: number;
  speed: number;
  attack: number;
  defense: number;
  crew: number;
  maxCrew: number;
  location: number;
  gpm: number;
  lastCheckIn: number;
  checkInStreak: number;
  lastWrecked: number;
  travelEnd: number;
  lastGPMClaim: number;
  repairEnd: number;
}

export interface PlayerContextType {
  // Player data
  playerAccount: PlayerAccount | null;
  isLoading: boolean;
  error: string | null;
  lastUpdated: Date | null;
  isRefreshing: boolean;

  // Computed states
  isTraveling: boolean;
  isWrecked: boolean;
  maxHp: number;
  level: number;

  // Actions
  refreshPlayerData: () => Promise<void>;
  forceRefresh: () => void;
  updatePlayerOptimistically: (updates: Partial<PlayerAccount>) => void;

  // Notifications
  notification: string | null;
  setNotification: (message: string | null) => void;
}

const PlayerContext = createContext<PlayerContextType | undefined>(undefined);

interface PlayerProviderProps {
  children: ReactNode;
}

export function PlayerProvider({ children }: PlayerProviderProps) {
  const { isConnected, address } = useOneChain();
  const { accountData, isLoading: accountLoading, refetch, hasAccount } = usePlayerAccount();

  const [playerAccount, setPlayerAccount] = useState<PlayerAccount | null>(null);
  const [isLoading, setIsLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [lastUpdated, setLastUpdated] = useState<Date | null>(null);
  const [isRefreshing, setIsRefreshing] = useState(false);
  const [notification, setNotification] = useState<string | null>(null);

  // Convert BigInt data from usePlayerAccount to number for UI compatibility
  // Use a fingerprint to avoid infinite re-renders from new object references
  const prevFingerprint = useRef<string>("");

  useEffect(() => {
    if (!isConnected || !address) {
      setPlayerAccount(null);
      setIsLoading(false);
      prevFingerprint.current = "";
      return;
    }

    if (accountLoading) {
      setIsLoading(true);
      return;
    }

    if (accountData && hasAccount) {
      // Build a fingerprint from the raw values to detect real changes
      const fingerprint = `${accountData.boatName}|${accountData.gold}|${accountData.diamonds}|${accountData.hp}|${accountData.maxHp}|${accountData.speed}|${accountData.attack}|${accountData.defense}|${accountData.crew}|${accountData.maxCrew}|${accountData.location}|${accountData.gpm}|${accountData.lastCheckIn}|${accountData.checkInStreak}|${accountData.lastWrecked}|${accountData.travelEnd}|${accountData.lastGPMClaim}|${accountData.repairEnd}`;

      if (fingerprint !== prevFingerprint.current) {
        prevFingerprint.current = fingerprint;
        const parsed: PlayerAccount = {
          boatName: accountData.boatName,
          isPirate: accountData.isPirate,
          gold: Number(accountData.gold),
          diamonds: Number(accountData.diamonds),
          hp: Number(accountData.hp),
          maxHp: Number(accountData.maxHp),
          speed: Number(accountData.speed),
          attack: Number(accountData.attack),
          defense: Number(accountData.defense),
          crew: Number(accountData.crew),
          maxCrew: Number(accountData.maxCrew),
          location: Number(accountData.location),
          gpm: Number(accountData.gpm),
          lastCheckIn: Number(accountData.lastCheckIn),
          checkInStreak: Number(accountData.checkInStreak),
          lastWrecked: Number(accountData.lastWrecked),
          travelEnd: Number(accountData.travelEnd),
          lastGPMClaim: Number(accountData.lastGPMClaim),
          repairEnd: Number(accountData.repairEnd),
        };
        setPlayerAccount(parsed);
        setLastUpdated(new Date());
      }
    } else if (playerAccount !== null) {
      setPlayerAccount(null);
      prevFingerprint.current = "";
    }
    setIsLoading(false);
    setError(null);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [isConnected, address, accountData, accountLoading, hasAccount]);

  // Computed states
  const isTraveling = playerAccount ? Date.now() / 1000 < playerAccount.travelEnd : false;
  const isWrecked = playerAccount ? playerAccount.hp === 0 : false;
  const maxHp = playerAccount ? playerAccount.maxHp : 100;
  const level = playerAccount ? playerAccount.attack + playerAccount.defense + playerAccount.speed : 0;

  // Manual refresh function with loading state
  const refreshPlayerData = async () => {
    setIsRefreshing(true);
    try {
      await refetch();
    } catch (err) {
      console.error("Error refreshing player data:", err);
    } finally {
      setIsRefreshing(false);
    }
  };

  // Force refresh trigger
  const forceRefresh = () => {
    refetch();
  };

  // Optimistic update function for immediate UI feedback
  const updatePlayerOptimistically = (updates: Partial<PlayerAccount>) => {
    if (!playerAccount) return;

    const updatedAccount = { ...playerAccount, ...updates };
    setPlayerAccount(updatedAccount);
    setLastUpdated(new Date());

    console.log("Optimistic update applied:", updates);
  };

  // Auto-clear notifications
  useEffect(() => {
    if (notification) {
      const timer = setTimeout(() => {
        setNotification(null);
      }, 3000);
      return () => clearTimeout(timer);
    }
  }, [notification]);

  const value: PlayerContextType = {
    // Player data
    playerAccount,
    isLoading,
    error,
    lastUpdated,
    isRefreshing,

    // Computed states
    isTraveling,
    isWrecked,
    maxHp,
    level,

    // Actions
    refreshPlayerData,
    forceRefresh,
    updatePlayerOptimistically,

    // Notifications
    notification,
    setNotification,
  };

  return (
    <PlayerContext.Provider value={value}>
      {children}
    </PlayerContext.Provider>
  );
}

// Custom hook to use player context
export function usePlayer() {
  const context = useContext(PlayerContext);
  if (context === undefined) {
    throw new Error("usePlayer must be used within a PlayerProvider");
  }
  return context;
}
