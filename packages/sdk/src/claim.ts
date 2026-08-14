import { Contract } from "ethers"
import type { ContractRunner, ContractTransactionResponse, Signer } from "ethers"
import type { Identity } from "@semaphore-protocol/identity"
import type { Group } from "@semaphore-protocol/group"
import { generateClaimProof } from "@veilaid/semaphore"

export type ClaimResult = {
  claimId: bigint
  nullifierHash: bigint
  recipient: string
  amount: bigint
  tx: ContractTransactionResponse
  /** The tx hash that carried the anonymous claim. */
  txHash: string
}

/** On-chain view of a campaign's config, mirroring `VeilAidCampaign.Config`. */
export type CampaignConfig = {
  id: bigint
  name: string
  token: string
  budget: bigint
  claimAmount: bigint
  merkleTreeDepth: bigint
  startTime: bigint
  endTime: bigint
  owner: string
}

/**
 * Typed subset of the `VeilAidCampaign` surface used by the student flow.
 * ethers v6 `Contract` only exposes methods statically for generic ABI types,
 * so the dynamic calls are narrowed to exactly what this flow needs.
 */
type CampaignContract = {
  connect(runner: ContractRunner | Signer): CampaignContract
  claim(
    nullifierHash: string,
    recipient: string,
    proofPoints: readonly (bigint | string)[],
    overrides?: object,
  ): Promise<ContractTransactionResponse>
  totalClaims(overrides?: object): Promise<bigint>
  config(overrides?: object): Promise<CampaignConfig>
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

  const campaignContract = campaign as unknown as CampaignContract
  const tx = await campaignContract.connect(submitter).claim(proof.nullifier, recipient, proof.points)
  await tx.wait()

  const claimId: bigint = await campaignContract.totalClaims()
  const cfg = await campaignContract.config()
  const amount: bigint = cfg.claimAmount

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
