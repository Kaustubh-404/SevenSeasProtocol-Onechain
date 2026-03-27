"use client";

import { SuiClientProvider, WalletProvider, createNetworkConfig } from "@onelabs/dapp-kit";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import type { ReactNode } from "react";
import "@onelabs/dapp-kit/dist/index.css";

interface OneChainProviderProps {
  children: ReactNode;
}

const queryClient = new QueryClient();

// OneChain network configuration
const { networkConfig } = createNetworkConfig({
  testnet: {
    url: "https://rpc-testnet.onelabs.cc:443",
  },
});

export function OneChainProvider({ children }: OneChainProviderProps) {
  return (
    <QueryClientProvider client={queryClient}>
      <SuiClientProvider networks={networkConfig} defaultNetwork="testnet">
        <WalletProvider autoConnect>
          {children}
        </WalletProvider>
      </SuiClientProvider>
    </QueryClientProvider>
  );
}
