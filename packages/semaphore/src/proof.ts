import type { Identity } from "@semaphore-protocol/identity"
import type { Group } from "@semaphore-protocol/group"
import { generateProof, verifyProof } from "@semaphore-protocol/proof"
import type { BigNumberish } from "ethers"
import { campaignScope, recipientSignal } from "./scope.js"

/**
 * Paths to the Semaphore Groth16 proving artifacts. `@zk-kit/artifacts`
 * defines the same shape (`{ wasm, zkey }`), but its published type
 * declarations do not resolve under NodeNext module resolution, so the
 * shape is declared here and is assignable to what the proof package accepts.
 */
export type SnarkArtifacts = { wasm: string; zkey: string }

export type SemaphoreProof = {
  merkleTreeDepth: number
  merkleTreeRoot: string
  nullifier: string
  message: string
  scope: string
  points: string[]
}

export type GenerateClaimProofArgs = {
  identity: Identity
  group: Group
  campaignId: BigNumberish
  recipient: string
  /** Defaults to the group's tree depth. */
  merkleTreeDepth?: number
  /** Optional pre-downloaded snark artifacts (.wasm/.zkey). */
  snarkArtifacts?: SnarkArtifacts
}

/**
 * Generates a Semaphore membership proof that the identity is in the eligible
 * group, bound to `campaignId` (scope) and `recipient` (signal).
 *
 * The proof asserts, without revealing who the claimant is:
 *   - possession of a valid membership in the eligibility group,
 *   - knowledge of the identity secret associated with that membership,
 *   - a fresh, campaign-scoped nullifier (double-claim protection),
 *   - that the claim is valid only for this campaign and this recipient.
 */
export async function generateClaimProof({
  identity,
  group,
  campaignId,
  recipient,
  merkleTreeDepth,
  snarkArtifacts,
}: GenerateClaimProofArgs): Promise<SemaphoreProof> {
  const scope = campaignScope(campaignId)
  const signal = recipientSignal(recipient)

  return generateProof(identity, group, signal, scope, merkleTreeDepth, snarkArtifacts)
}

/** Verifies a claim proof locally against the published Semaphore verification key. */
export async function verifyClaimProof(proof: SemaphoreProof, merkleTreeDepth?: number): Promise<boolean> {
  return verifyProof(proof, merkleTreeDepth)
}

/**
 * The public inputs expected by `SemaphoreVerifierAdapter`. Signal and scope
 * are hashed exactly like the on-chain adapter (`uint256(keccak256(x)) >> 8`).
 */
export function claimPublicInputs(proof: SemaphoreProof): { root: bigint; nullifier: bigint; signal: bigint; scope: bigint } {
  return {
    root: BigInt(proof.merkleTreeRoot),
    nullifier: BigInt(proof.nullifier),
    signal: BigInt(proof.message),
    scope: BigInt(proof.scope),
  }
}
