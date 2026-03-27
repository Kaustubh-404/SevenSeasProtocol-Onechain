"use client";

import { useCurrentAccount, useCurrentWallet, useSuiClientQuery } from "@onelabs/dapp-kit";
import { NETWORK_CONFIG } from "@/lib/config";

/**
 * Hook replacing useThirdweb - provides wallet connection state for OneChain
 */
export function useOneChain() {
  const account = useCurrentAccount();
  const wallet = useCurrentWallet();

  // Get OCT balance
  const { data: balanceData } = useSuiClientQuery("getBalance", {
    owner: account?.address || "",
  }, {
    enabled: !!account?.address,
    refetchInterval: 30000, // Refresh every 30s
  });

  const address = account?.address || null;

  return {
    isConnected: !!account,
    address,
    shortAddress: address
      ? `${address.slice(0, 6)}...${address.slice(-4)}`
      : null,
    balance: balanceData?.totalBalance
      ? (Number(balanceData.totalBalance) / 1e9).toFixed(4)
      : "0",
    wallet,
    networkName: NETWORK_CONFIG.name,
    explorerUrl: NETWORK_CONFIG.explorerUrl,
    nativeCurrency: NETWORK_CONFIG.nativeCurrency.symbol,
  };
}
