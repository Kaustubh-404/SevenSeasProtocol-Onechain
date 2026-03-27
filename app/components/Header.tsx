"use client";

import { ConnectButton } from "@onelabs/dapp-kit";
import { useOneChain } from "../libs/hooks/useOneChain";
import { Logo } from "./Logo";

export const Header = () => {
  const { isConnected, address, shortAddress } = useOneChain();

  return (
    <header className="flex items-start justify-between p-10 w-screen">
      {(isConnected && address) ? <Logo className="scale-80 origin-top-left"/> : <div className="h-[256px]"/>}

      {isConnected && address && <div className="flex items-center gap-4">
        <div className="ui1 p-6 text-white">
          <div className="flex items-center gap-2">
            <div className="w-[10px] h-[10px] bg-green-300 "/>
            {shortAddress}
          </div>
        </div>
      </div>}
    </header>
  );
};
