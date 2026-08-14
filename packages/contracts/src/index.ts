export { deployments, getDeployment } from "./deployments.js"
export type { ChainId } from "./deployments.js"

import type { InterfaceAbi } from "ethers"
import veilaidFactoryRaw from "../abis/VeilAidFactory.json" with { type: "json" }
import veilaidCampaignRaw from "../abis/VeilAidCampaign.json" with { type: "json" }
import eligibilityRegistryRaw from "../abis/EligibilityRegistry.json" with { type: "json" }
import nullifierRegistryRaw from "../abis/NullifierRegistry.json" with { type: "json" }
import campaignTreasuryRaw from "../abis/CampaignTreasury.json" with { type: "json" }
import mockSemaphoreVerifierRaw from "../abis/MockSemaphoreVerifier.json" with { type: "json" }
import mockUSDCRaw from "../abis/MockUSDC.json" with { type: "json" }

/**
 * Forge artifacts are `{ abi, bytecode, ... }`; consumers only need the ABI
 * array, which is what ethers v6 expects from `new Contract(address, abi, r)`.
 */
function abiOf(raw: { abi: unknown }): InterfaceAbi {
  return raw.abi as unknown as InterfaceAbi
}

export const ABIS = {
  veilaidFactory: abiOf(veilaidFactoryRaw),
  veilaidCampaign: abiOf(veilaidCampaignRaw),
  eligibilityRegistry: abiOf(eligibilityRegistryRaw),
  nullifierRegistry: abiOf(nullifierRegistryRaw),
  campaignTreasury: abiOf(campaignTreasuryRaw),
  mockSemaphoreVerifier: abiOf(mockSemaphoreVerifierRaw),
  mockUSDC: abiOf(mockUSDCRaw),
} as const

export type ContractName = keyof typeof ABIS
