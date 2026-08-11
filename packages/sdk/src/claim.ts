import { Contract } from "ethers"
import type { ContractTransactionResponse, Signer } from "ethers"
import type { Identity } from "@semaphore-protocol/identity"
import type { Group } from "@semaphore-protocol/group"
import { generateClaimProof } from "@veilaid/semaphore"
import { ABIS } from "@veilaid/contracts"

export type ClaimResult = {
  claimId: bigint
  nullifierHash: bigint
  recipient: string
  amount: bigint
  tx: ContractTransactionResponse
  /** The tx hash that carried the anonymous claim. */
  txHash: string
}

/**
 * Student flow: generate a Semaphore membership proof locally, then submit the
 * anonymous claim. `recipient` is the fresh wallet that will receive the aid.
 *
 * The identity wallet is NOT used here; `submitter` is typically the fresh
 * wallet (or any relayer). The proof binds `recipient`, so nobody can redirect
 * the payout.
 */
export async function claimAnonymously(params: {
  campaign: Contract
  identity: Identity
  group: Group
  campaignId: bigint
  recipient: string
  submitter: Signer
  merkleTreeDepth?: number
}): Promise<ClaimResult> {
  const { campaign, identity, group, campaignId, recipient, submitter } = params

  const proof = await generateClaimProof({
    identity,
    group,
    campaignId,
    recipient,
    merkleTreeDepth: params.merkleTreeDepth,
  })

  const tx = await campaign.connect(submitter).claim(proof.nullifier, recipient, proof.points)
  await tx.wait()

  const claimId: bigint = await campaign.totalClaims()
  const cfg = await campaign.config()
  const amount: bigint = cfg.claimAmount as bigint

  return {
    claimId,
    nullifierHash: BigInt(proof.nullifier),
    recipient,
    amount,
    tx,
    txHash: tx.hash,
  }
}

export type { ContractTransactionResponse }
