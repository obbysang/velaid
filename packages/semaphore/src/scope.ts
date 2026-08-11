import { solidityPacked } from "ethers"
import type { BigNumberish } from "ethers"

/**
 * The campaign-scoped "externalNullifier" value. It must match
 * `VeilAidCampaign.externalNullifier()` on-chain exactly:
 *
 *   uint256(keccak256(abi.encodePacked("VEILAID", config.id)))
 *
 * Because the nullifier is derived from this value, a proof minted for one
 * campaign can never be replayed against another (campaign isolation).
 */
export function campaignScope(campaignId: BigNumberish): bigint {
  return BigInt(solidityPacked(["string", "uint256"], ["VEILAID", campaignId]))
}

/**
 * The signal bound into the claim proof. VeilAid binds the recipient address so
 * a captured proof cannot be redirected to a different wallet:
 *
 *   signal = uint256(uint160(recipient))
 */
export function recipientSignal(recipient: string): bigint {
  return BigInt(recipient)
}

export type CampaignProofInput = {
  campaignId: bigint
  recipient: string
}

export { keccak256, toBeHex } from "ethers"
