import { Group } from "@semaphore-protocol/group"
import { bigNumberishToBigInt } from "@zk-kit/utils"
import type { BigNumberish } from "@zk-kit/utils"

/**
 * Builds the eligible-students group from their Semaphore commitments.
 *
 * The group is a Lean Incremental Merkle Tree (Semaphore v4) with dynamic
 * depth. The Merkle root of this group is what the institution publishes
 * on-chain as the campaign's eligibility root, and `group.depth` must be the
 * `merkleTreeDepth` configured on the campaign.
 */
export function buildEligibilityGroup(members: BigNumberish[]): Group {
  return new Group(members.map((m) => bigNumberishToBigInt(m)))
}

export function groupRoot(group: Group): bigint {
  return group.root
}

export function groupDepth(group: Group): number {
  return group.depth
}

export function addMember(group: Group, commitment: BigNumberish): void {
  group.addMember(bigNumberishToBigInt(commitment))
}
