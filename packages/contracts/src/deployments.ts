export type ChainId = 31337 | 11155111

/**
 * Deployment addresses per chain. Populated by the deploy script
 * (`contracts/scripts/Deploy.s.sol`) or the API's deployer.
 */
export const deployments: Record<ChainId, Partial<Record<string, string>> | undefined> = {
  31337: {
    mockUSDC: process.env.VEILAID_ANVIL_USDC ?? "",
    verifier: process.env.VEILAID_ANVIL_VERIFIER ?? "",
    factory: process.env.VEILAID_ANVIL_FACTORY ?? "",
    eligibilityRegistry: process.env.VEILAID_ANVIL_ELIGIBILITY_REGISTRY ?? "",
    nullifierRegistry: process.env.VEILAID_ANVIL_NULLIFIER_REGISTRY ?? "",
    treasury: process.env.VEILAID_ANVIL_TREASURY ?? "",
  },
  11155111: {
    factory: process.env.VEILAID_SEPOLIA_FACTORY ?? "",
  },
}

export function getDeployment(chainId: ChainId, contract: string): string | undefined {
  return deployments[chainId]?.[contract] || undefined
}
