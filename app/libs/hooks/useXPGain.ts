"use client";

import { useCallback } from "react";
import { useCurrentAccount, useSignAndExecuteTransaction } from "@onelabs/dapp-kit";
import { Transaction } from "@onelabs/sui/transactions";
import { ONECHAIN_CONFIG, MOVE_TARGETS } from "@/lib/config";

const { battlePassConfigId, clockObjectId } = ONECHAIN_CONFIG;

// XP amounts matching battle_pass.move constants
const XP_AMOUNTS = {
  battle_win: 10,
  checkin: 5,
  gpm_claim: 1,
  upgrade: 3,
} as const;

/**
 * Lightweight hook for awarding XP after game actions.
 * Call awardXP("checkin") after daily check-in, etc.
 * Silently fails if battle pass not initialized — XP is a bonus, not critical.
 */
export function useXPGain() {
  const account = useCurrentAccount();
  const { mutateAsync: signAndExecute } = useSignAndExecuteTransaction();

  const awardXP = useCallback(
    async (action: keyof typeof XP_AMOUNTS) => {
      if (!account?.address) return;
      const xp = XP_AMOUNTS[action];
      try {
        const tx = new Transaction();
        tx.moveCall({
          target: MOVE_TARGETS.gainExperience,
          arguments: [
            tx.object(battlePassConfigId),
            tx.pure.address(account.address),
            tx.pure.u64(xp),
            tx.pure.string(action),
            tx.object(clockObjectId),
          ],
        });
        await signAndExecute({ transaction: tx });
      } catch (err) {
        // Silently fail — XP gain is non-critical
        console.debug(`XP gain failed for ${action}:`, err);
      }
    },
    [account?.address, signAndExecute]
  );

  return { awardXP };
}
