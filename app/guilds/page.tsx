"use client";

import { useState, useEffect } from 'react';
import { useRouter } from 'next/navigation';
import { usePlayer } from '../libs/providers/player-provider';
import {
  usePlayerGuild,
  useTopGuilds,
  useClaimableDividends,
  useGuildTransaction,
} from '../libs/hooks/useContracts';
import Button from '../components/Button';
import { AnimatedGoldCounter } from '../components/AnimatedGoldCounter';

/**
 * Guild Page - Create, browse, join guilds and claim dividends
 * Matches pirate theme from existing UI
 */
export default function GuildsPage() {
  const router = useRouter();
  const { playerAccount, isLoading: playerLoading, refreshPlayerData } = usePlayer();
  const { guildId, guildData, inGuild, refetch: refetchGuild } = usePlayerGuild();
  const { dividends, refetch: refetchDividends } = useClaimableDividends();
  const { guildIds, scores } = useTopGuilds(20);
  const {
    createGuild: txCreateGuild,
    joinGuild: txJoinGuild,
    leaveGuild: txLeaveGuild,
    claimDividends: txClaimDividends,
    isPending,
    isSuccess,
    isError,
  } = useGuildTransaction();

  const [guildName, setGuildName] = useState('');
  const [guildLogo, setGuildLogo] = useState('');
  const [error, setError] = useState('');
  const [success, setSuccess] = useState('');
  const [lastAction, setLastAction] = useState<'create' | 'join' | 'leave' | 'claim' | null>(null);

  const handleCreateGuild = () => {
    if (!playerAccount) {
      setError('Player account not found');
      return;
    }
    if (!guildName.trim()) {
      setError('Guild name cannot be empty');
      return;
    }
    if (guildName.length > 32) {
      setError('Guild name must be 32 characters or less');
      return;
    }
    if (playerAccount.gold < 500) {
      setError('You need 500 gold to create a guild');
      return;
    }

    setError('');
    setSuccess('');
    setLastAction('create');
    try {
      txCreateGuild(guildName.trim(), guildLogo.trim());
      setGuildName('');
      setGuildLogo('');
    } catch (err) {
      setError('Failed to create guild: ' + (err as Error).message);
      setLastAction(null);
    }
  };

  const handleJoinGuild = (targetGuildId: number) => {
    setError('');
    setSuccess('');
    setLastAction('join');
    try {
      txJoinGuild(targetGuildId);
    } catch (err) {
      setError('Failed to join guild: ' + (err as Error).message);
      setLastAction(null);
    }
  };

  const handleLeaveGuild = () => {
    if (!confirm('Are you sure you want to leave your guild?')) return;
    setError('');
    setSuccess('');
    setLastAction('leave');
    try {
      txLeaveGuild();
    } catch (err) {
      setError('Failed to leave guild: ' + (err as Error).message);
      setLastAction(null);
    }
  };

  const handleClaimDividends = () => {
    setError('');
    setSuccess('');
    setLastAction('claim');
    try {
      txClaimDividends();
    } catch (err) {
      setError('Failed to claim dividends: ' + (err as Error).message);
      setLastAction(null);
    }
  };

  // Watch for transaction success
  useEffect(() => {
    if (isSuccess && lastAction) {
      const messages: Record<string, string> = {
        create: 'Guild created successfully!',
        join: 'Joined guild successfully!',
        leave: 'Left guild successfully',
        claim: 'Dividends claimed!',
      };
      setSuccess(messages[lastAction] || 'Success!');
      setTimeout(async () => {
        await refreshPlayerData();
        refetchGuild();
        refetchDividends();
        setSuccess('');
        setLastAction(null);
      }, 2000);
    }
  }, [isSuccess]);

  // Watch for transaction errors
  useEffect(() => {
    if (isError && lastAction) {
      setError('Transaction failed');
      setLastAction(null);
    }
  }, [isError]);

  if (playerLoading || !playerAccount) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-[url('/sea-bg.jpg')] bg-cover">
        <div className="ui1 p-8 text-white text-center">
          <p>Loading Guilds...</p>
        </div>
      </div>
    );
  }

  return (
    <div className="h-screen bg-[url('/sea-bg.jpg')] bg-cover p-4 overflow-y-auto">
      <div className="max-w-7xl mx-auto space-y-6 pb-20">
        {/* Header */}
        <div className="ui1 p-6">
          <div className="flex items-center justify-between">
            <div>
              <h1 className="text-4xl font-bold text-[#fbc988] mb-2">Guild Hall</h1>
              <p className="text-gray-300">Unite with fellow pirates and conquer the seas together</p>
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

        {/* Your Guild Section (if in guild) */}
        {inGuild && (
          <div className="ui1 p-6">
            <h2 className="text-2xl font-bold text-[#fbc988] mb-4">Your Guild</h2>
            <div className="grid md:grid-cols-2 gap-4">
              <div className="ui2 p-4 space-y-2">
                <h3 className="text-xl font-bold text-white">Guild #{guildId.toString()}</h3>
                <div className="text-sm space-y-1">
                  <p className="text-gray-300">Status: <span className="text-green-400 font-bold">Active Member</span></p>
                </div>
              </div>

              <div className="ui2 p-4 space-y-3">
                <div>
                  <p className="text-gray-300 text-sm mb-2">Claimable Dividends:</p>
                  <p className="text-3xl font-bold text-yellow-400">{dividends.toString()} gold</p>
                </div>
                <Button
                  variant="primary"
                  onClick={handleClaimDividends}
                  disabled={isPending || dividends === 0n}
                  className="w-full"
                >
                  {isPending ? 'Claiming...' : 'Claim Dividends'}
                </Button>
                <Button
                  variant="danger"
                  onClick={handleLeaveGuild}
                  disabled={isPending}
                  className="w-full"
                >
                  Leave Guild
                </Button>
              </div>
            </div>
          </div>
        )}

        {/* Create Guild Section (if not in guild) */}
        {!inGuild && (
          <div className="ui1 p-6">
            <h2 className="text-2xl font-bold text-[#fbc988] mb-4">Create a Guild</h2>
            <div className="bg-blue-900/30 rounded-lg p-4 mb-4">
              <p className="text-sm text-gray-300">
                Cost: <span className="text-yellow-400 font-bold">500 gold</span> |
                Your gold: <span className="text-white font-bold"><AnimatedGoldCounter /></span>
              </p>
            </div>
            <div className="grid md:grid-cols-2 gap-4">
              <div>
                <label className="block text-sm text-gray-300 mb-2">Guild Name *</label>
                <input
                  type="text"
                  value={guildName}
                  onChange={(e) => setGuildName(e.target.value)}
                  placeholder="Enter guild name..."
                  maxLength={32}
                  className="w-full p-3 bg-[#3a2414] border-2 border-[#7a4f2f] rounded text-white placeholder-gray-500"
                />
                <p className="text-xs text-gray-400 mt-1">{guildName.length}/32 characters</p>
              </div>
              <div>
                <label className="block text-sm text-gray-300 mb-2">Logo (emoji or URL)</label>
                <input
                  type="text"
                  value={guildLogo}
                  onChange={(e) => setGuildLogo(e.target.value)}
                  placeholder="e.g. anchor or https://..."
                  className="w-full p-3 bg-[#3a2414] border-2 border-[#7a4f2f] rounded text-white placeholder-gray-500"
                />
              </div>
            </div>
            <div className="mt-4">
              <Button
                variant="primary"
                onClick={handleCreateGuild}
                disabled={isPending || !guildName.trim() || (playerAccount.gold < 500)}
                className="w-full md:w-auto"
              >
                {isPending ? 'Creating...' : 'Create Guild (500 gold)'}
              </Button>
            </div>
          </div>
        )}

        {/* Browse Guilds */}
        <div className="ui1 p-6">
          <h2 className="text-2xl font-bold text-[#fbc988] mb-4">All Guilds</h2>
          <div className="space-y-3 max-h-[600px] overflow-y-auto">
            {guildIds.length === 0 ? (
              <div className="ui2 p-4 text-center">
                <p className="text-gray-300">No guilds yet. Be the first to create one!</p>
              </div>
            ) : (
              guildIds.map((id, index) => (
                <div
                  key={id.toString()}
                  className="ui2 p-4 flex items-center justify-between"
                >
                  <div>
                    <h3 className="text-lg font-bold text-white">Guild #{id.toString()}</h3>
                    <div className="text-xs text-gray-300">
                      Score: {scores[index]?.toString() || '0'}
                    </div>
                  </div>
                  {!inGuild && (
                    <Button
                      variant="primary"
                      onClick={() => handleJoinGuild(Number(id))}
                      disabled={isPending}
                    >
                      Join
                    </Button>
                  )}
                </div>
              ))
            )}
          </div>
        </div>

        {/* Guild Info */}
        <div className="ui2 p-6">
          <h3 className="text-lg font-bold text-[#fbc988] mb-3">Guild Benefits</h3>
          <ul className="text-sm text-gray-300 space-y-2">
            <li><span className="text-white">Treasury System:</span> 10% of all member battle wins go to guild treasury</li>
            <li><span className="text-white">Dividend Rewards:</span> Claim your share of the treasury based on contributions</li>
            <li><span className="text-white">Guild Wars:</span> Compete with other guilds for bonus rewards (future)</li>
            <li><span className="text-white">Social Network:</span> Find allies and coordinate attacks</li>
          </ul>
        </div>
      </div>
    </div>
  );
}
