"use client";

import { useState, useEffect } from 'react';
import { useRouter } from 'next/navigation';
import { usePlayer } from '../libs/providers/player-provider';
import {
  usePlayerShips,
  useShipNFTTransaction,
} from '../libs/hooks/useContracts';
import { useCurrentAccount } from '@onelabs/dapp-kit';
import Button from '../components/Button';
import Image from 'next/image';

/**
 * Ship NFT Page - Mint ships, view gallery, claim yield, stake ships
 * Matches pirate theme from existing UI
 */
export default function NFTsPage() {
  const router = useRouter();
  const { playerAccount, isLoading: playerLoading, refreshPlayerData } = usePlayer();
  const { ships, shipIds, refetch: refetchShips } = usePlayerShips();
  const {
    mintShip,
    claimYield,
    claimAllYields,
    stakeShip,
    isPending,
    isSuccess,
    isError,
    reset,
  } = useShipNFTTransaction();
  const account = useCurrentAccount();

  const [error, setError] = useState('');
  const [success, setSuccess] = useState('');
  const [selectedShips, setSelectedShips] = useState<string[]>([]);
  const [lastAction, setLastAction] = useState<'mint' | 'claim' | 'claimAll' | 'stake' | null>(null);
  const [txCount, setTxCount] = useState(0);

  // Watch for transaction success — hooks must be before any early return
  useEffect(() => {
    if (isSuccess && lastAction) {
      const messages: Record<string, string> = {
        mint: 'Ship NFT minted! Your ship is now a tradeable asset!',
        claim: 'Yield claimed!',
        claimAll: 'All yields claimed!',
        stake: 'Ship staked! Earning 2x yield now!',
      };
      setSuccess(messages[lastAction] || 'Success!');
      setTimeout(async () => {
        await refreshPlayerData();
        refetchShips();
        setSuccess('');
        setLastAction(null);
      }, 2000);
    }
  }, [isSuccess, txCount]);

  // Watch for transaction errors
  useEffect(() => {
    if (isError && lastAction) {
      setError('Transaction failed');
      setLastAction(null);
    }
  }, [isError, txCount]);

  if (playerLoading || !playerAccount) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-[url('/sea-bg.jpg')] bg-cover">
        <div className="ui1 p-8 text-white text-center">
          <p>Loading Ship NFTs...</p>
        </div>
      </div>
    );
  }

  const battlePower = Number(playerAccount.attack + playerAccount.defense + playerAccount.speed);
  const canMintNFT = battlePower >= 10;
  const powerProgress = (battlePower / 10) * 100;

  const handleMintNFT = () => {
    if (!canMintNFT) {
      setError('Your battle power must be at least 10 to mint an NFT');
      return;
    }
    if (!account?.address) {
      setError('Wallet not connected');
      return;
    }

    reset();
    setError('');
    setSuccess('');
    setLastAction('mint');
    setTxCount(c => c + 1);
    mintShip();
  };

  const handleClaimYield = (shipObjectId: string) => {
    reset();
    setError('');
    setSuccess('');
    setLastAction('claim');
    setTxCount(c => c + 1);
    claimYield(shipObjectId);
  };

  const handleClaimAllYields = () => {
    if (selectedShips.length === 0) {
      setError('No ships selected');
      return;
    }
    reset();
    setError('');
    setSuccess('');
    setLastAction('claimAll');
    setTxCount(c => c + 1);
    claimAllYields(selectedShips);
    setSelectedShips([]);
  };

  const handleStakeShip = (shipObjectId: string) => {
    reset();
    setError('');
    setSuccess('');
    setLastAction('stake');
    setTxCount(c => c + 1);
    stakeShip(shipObjectId);
  };

  const toggleShipSelection = (objectId: string) => {
    if (selectedShips.includes(objectId)) {
      setSelectedShips(selectedShips.filter(id => id !== objectId));
    } else {
      setSelectedShips([...selectedShips, objectId]);
    }
  };

  return (
    <div className="h-screen bg-[url('/sea-bg.jpg')] bg-cover p-4 overflow-y-auto">
      <div className="max-w-7xl mx-auto space-y-6 pb-20">
        {/* Header */}
        <div className="ui1 p-6">
          <div className="flex items-center justify-between">
            <div>
              <h1 className="text-4xl font-bold text-[#fbc988] mb-2">Ship NFT Gallery</h1>
              <p className="text-gray-300">Turn your ship into a yield-bearing NFT asset</p>
            </div>
            <Button variant="secondary" onClick={() => router.push('/')}>
              Back to Sea
            </Button>
          </div>
        </div>

        {/* Error/Success Messages */}
        {error && (
          <div className="ui2 p-4 border-2 border-red-500">
            <p className="text-red-300">{error}</p>
          </div>
        )}
        {success && (
          <div className="ui2 p-4 border-2 border-green-500">
            <p className="text-green-300">{success}</p>
          </div>
        )}

        {/* Mint Section */}
        <div className="ui1 p-6">
          <h2 className="text-2xl font-bold text-[#fbc988] mb-4">Mint Ship NFT</h2>

          <div className="grid md:grid-cols-2 gap-6">
            {/* Ship Preview */}
            <div className="ui2 p-6 text-center">
              <h3 className="text-lg font-bold text-white mb-4">{playerAccount.boatName}</h3>
              <div className="h-32 relative overflow-hidden flex items-center justify-center mb-4">
                <Image
                  src={`/ships/${battlePower >= 20 ? 2 : battlePower >= 10 ? 1 : 0}-${playerAccount.hp === 0 ? 'wrecked' : 'healed'}-${playerAccount.isPirate ? 'pirate' : 'navy'}.gif`}
                  alt="Your Ship"
                  width={256}
                  height={256}
                  className="min-h-64 absolute bottom-0"
                />
              </div>
              <div className="space-y-2 text-sm">
                <p className="text-gray-300">Attack: <span className="text-red-400 font-bold">{playerAccount.attack}</span></p>
                <p className="text-gray-300">Defense: <span className="text-blue-400 font-bold">{playerAccount.defense}</span></p>
                <p className="text-gray-300">Speed: <span className="text-yellow-400 font-bold">{playerAccount.speed}</span></p>
                <p className="text-gray-300">Total Power: <span className="text-purple-400 font-bold text-lg">{battlePower}</span></p>
              </div>
            </div>

            {/* Mint Requirements */}
            <div className="ui2 p-6">
              <h3 className="text-lg font-bold text-white mb-4">Requirements</h3>

              {/* Progress Bar */}
              <div className="mb-6">
                <div className="flex justify-between text-sm text-gray-300 mb-2">
                  <span>Battle Power</span>
                  <span className={canMintNFT ? 'text-green-400' : 'text-red-400'}>
                    {battlePower} / 10
                  </span>
                </div>
                <div className="w-full bg-gray-700 rounded-full h-6">
                  <div
                    className={`h-6 rounded-full transition-all duration-500 ${
                      canMintNFT ? 'bg-gradient-to-r from-green-500 to-emerald-500' : 'bg-gradient-to-r from-red-500 to-orange-500'
                    }`}
                    style={{ width: `${Math.min(powerProgress, 100)}%` }}
                  />
                </div>
              </div>

              {!canMintNFT && (
                <div className="bg-red-900/20 rounded p-4 mb-4 border border-red-500">
                  <p className="text-red-300 text-sm">
                    You need {10 - battlePower} more power to mint an NFT
                  </p>
                  <p className="text-xs text-gray-400 mt-2">
                    Tip: Upgrade your attack, defense, or speed in the main game
                  </p>
                </div>
              )}

              {canMintNFT && (
                <div className="bg-green-900/20 rounded p-4 mb-4 border border-green-500">
                  <p className="text-green-300 text-sm">
                    Your ship is ready to become an NFT!
                  </p>
                </div>
              )}

              <Button
                variant="primary"
                onClick={handleMintNFT}
                disabled={!canMintNFT || isPending}
                className="w-full"
              >
                {isPending ? 'Minting...' : canMintNFT ? 'Mint Ship NFT (FREE)' : 'Unlock at 10 Power'}
              </Button>

              {/* Benefits */}
              <div className="mt-6 space-y-2">
                <h4 className="text-sm font-bold text-[#fbc988]">NFT Benefits:</h4>
                <ul className="text-xs text-gray-300 space-y-1">
                  <li>Earn passive ARMADA yield based on ship power</li>
                  <li>Tradeable on secondary markets (future)</li>
                  <li>Stake for 2x yield multiplier</li>
                  <li>Unique on-chain asset you own forever</li>
                </ul>
              </div>
            </div>
          </div>
        </div>

        {/* Your Ships Gallery */}
        {ships.length > 0 && (
          <div className="ui1 p-6">
            <div className="flex items-center justify-between mb-4">
              <h2 className="text-2xl font-bold text-[#fbc988]">Your Fleet ({ships.length})</h2>
              {selectedShips.length > 0 && (
                <Button
                  variant="primary"
                  onClick={handleClaimAllYields}
                  disabled={isPending}
                >
                  Claim Selected ({selectedShips.length}) Yields
                </Button>
              )}
            </div>

            <div className="max-h-[600px] overflow-y-auto pr-2">
              <div className="grid md:grid-cols-2 lg:grid-cols-3 gap-4">
                {ships.map((ship: any) => {
                  const { objectId, tokenId, battlePower, yieldRate, shipClass, isStaked } = ship;
                  if (!objectId) return null;

                  const power = Number(battlePower);
                  const isSelected = selectedShips.includes(objectId);

                  let classColor = 'text-gray-400';
                  if (shipClass === 'Man-of-War') classColor = 'text-purple-400';
                  else if (shipClass === 'Frigate') classColor = 'text-blue-400';
                  else if (shipClass === 'Brigantine') classColor = 'text-green-400';

                  return (
                    <div
                      key={objectId}
                      className={`ui2 p-4 cursor-pointer transition-all hover:scale-[1.02] ${
                        isSelected ? 'border-2 border-yellow-400' : ''
                      }`}
                      onClick={() => toggleShipSelection(objectId)}
                    >
                      <div className="flex items-center justify-between mb-3">
                        <h3 className="text-lg font-bold text-white">Ship #{String(tokenId) || '?'}</h3>
                        {isStaked && <span className="text-xs bg-purple-600 px-2 py-1 rounded">STAKED</span>}
                      </div>

                      <p className={`text-sm ${classColor} mb-3`}>{shipClass}</p>

                      <div className="space-y-1 text-xs mb-3">
                        <p className="text-gray-300">Battle Power: <span className="text-purple-400 font-bold">{power}</span></p>
                        <p className="text-gray-300">Yield Rate: <span className="text-green-400">{(Number(yieldRate) / 100).toFixed(2)}% daily</span></p>
                      </div>

                      <div className="space-y-2">
                        <Button
                          variant="primary"
                          onClick={(e: any) => {
                            e.stopPropagation();
                            handleClaimYield(objectId);
                          }}
                          disabled={isPending}
                          className="w-full text-xs"
                        >
                          Claim Yield
                        </Button>
                        {!isStaked && (
                          <Button
                            variant="secondary"
                            onClick={(e: any) => {
                              e.stopPropagation();
                              handleStakeShip(objectId);
                            }}
                            disabled={isPending}
                            className="w-full text-xs"
                          >
                            Stake (2x Yield)
                          </Button>
                        )}
                      </div>
                    </div>
                  );
                })}
              </div>
            </div>
          </div>
        )}

        {ships.length === 0 && (
          <div className="ui2 p-6 text-center">
            <p className="text-gray-300 mb-2">You don't have any Ship NFTs yet</p>
            <p className="text-sm text-gray-400">
              Upgrade your ship to 10+ power and mint your first NFT above!
            </p>
          </div>
        )}

        {/* Yield System Info */}
        <div className="ui2 p-6">
          <h3 className="text-lg font-bold text-[#fbc988] mb-3">Yield System</h3>
          <div className="grid md:grid-cols-2 gap-4">
            <div>
              <h4 className="text-sm font-bold text-white mb-2">Ship Classes</h4>
              <div className="space-y-2 text-sm">
                <div className="flex justify-between text-gray-300">
                  <span>Sloop:</span>
                  <span className="text-gray-400">Power 10-49</span>
                </div>
                <div className="flex justify-between text-gray-300">
                  <span>Brigantine:</span>
                  <span className="text-green-400">Power 50-99</span>
                </div>
                <div className="flex justify-between text-gray-300">
                  <span>Frigate:</span>
                  <span className="text-blue-400">Power 100-199</span>
                </div>
                <div className="flex justify-between text-gray-300">
                  <span>Man-of-War:</span>
                  <span className="text-purple-400">Power 200+</span>
                </div>
              </div>
            </div>
            <div>
              <h4 className="text-sm font-bold text-white mb-2">Staking</h4>
              <p className="text-sm text-gray-300">
                Stake your ship to earn 2x yield! Staked ships cannot be transferred but generate double rewards.
              </p>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
