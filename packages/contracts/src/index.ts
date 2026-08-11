export { deployments, getDeployment } from "./deployments.js"
export type { ChainId } from "./deployments.js"

import veilaidFactory from "../abis/VeilAidFactory.json" with { type: "json" }
import veilaidCampaign from "../abis/VeilAidCampaign.json" with { type: "json" }
import eligibilityRegistry from "../abis/EligibilityRegistry.json" with { type: "json" }
import nullifierRegistry from "../abis/NullifierRegistry.json" with { type: "json" }
import campaignTreasury from "../abis/CampaignTreasury.json" with { type: "json" }
import mockSemaphoreVerifier from "../abis/MockSemaphoreVerifier.json" with { type: "json" }
import mockUSDC from "../abis/MockUSDC.json" with { type: "json" }

export const ABIS = {
  veilaidFactory,
  veilaidCampaign,
  eligibilityRegistry,
  nullifierRegistry,
  campaignTreasury,
  mockSemaphoreVerifier,
  mockUSDC,
} as const

export type ContractName = keyof typeof ABIS
