import { Contract } from "ethers"
import type { BigNumberish, ContractRunner, ContractTransactionResponse, Signer } from "ethers"
import { ABIS } from "@veilaid/contracts"
import type { ChainId } from "@veilaid/contracts"

export type CampaignParams = {
  name: string
  token: string
  budget: bigint
  claimAmount: bigint
  merkleTreeDepth: number
  startTime: bigint
  endTime: bigint
}

/**
 * Typed subsets of the factory/campaign surfaces used by the institution flow.
 * ethers v6 `Contract` only exposes methods statically for generic ABI types,
 * so the dynamic calls are narrowed to exactly what this flow needs.
 */
type FactoryContract = {
  createCampaign(params: CampaignParams, overrides?: object): Promise<ContractTransactionResponse>
  campaignCount(overrides?: object): Promise<bigint>
}

type CampaignContract = {
  updateEligibilityRoot(root: bigint, overrides?: object): Promise<ContractTransactionResponse>
  fund(amount: bigint, overrides?: object): Promise<ContractTransactionResponse>
}

export function campaignContract(address: string, runner: ContractRunner): Contract {
  return new Contract(address, ABIS.veilaidCampaign, runner)
}

export function factoryContract(address: string, runner: ContractRunner): Contract {
  return new Contract(address, ABIS.veilaidFactory, runner)
}

/** Institution flow: deploys a new campaign on-chain. */
export async function createCampaign(
  factory: Contract,
  params: CampaignParams,
): Promise<{ campaignId: bigint; tx: ContractTransactionResponse }> {
  const factoryContractInstance = factory as unknown as FactoryContract
  const tx = await factoryContractInstance.createCampaign(params)
  await tx.wait()

  const campaignId: bigint = await factoryContractInstance.campaignCount()
  return { campaignId, tx }
}

/**
 * Institution flow: publishes the eligibility Merkle root for a campaign.
 * The root is computed off-chain from the Semaphore group of eligible students.
 */
export async function registerEligibility(
  campaign: Contract,
  eligibilityRoot: bigint,
): Promise<ContractTransactionResponse> {
  const campaignContractInstance = campaign as unknown as CampaignContract
  const tx = await campaignContractInstance.updateEligibilityRoot(eligibilityRoot)
  await tx.wait()
  return tx
}

/** Institution flow: funds a campaign up to its budget cap. */
export async function fundCampaign(campaign: Contract, amount: bigint): Promise<ContractTransactionResponse> {
  const campaignContractInstance = campaign as unknown as CampaignContract
  const tx = await campaignContractInstance.fund(amount)
  await tx.wait()
  return tx
}

export type { BigNumberish, ChainId }
