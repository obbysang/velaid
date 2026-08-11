/**
 * Copies the compiled ABI JSON files from the Foundry `out/` directory into
 * `packages/contracts/abis/` so the web app, API and SDK can import them.
 *
 * Run after `forge build`:
 *   pnpm --filter @veilaid/contracts generate:abis
 */
import { cp, mkdir, readdir, rm } from "node:fs/promises"
import { dirname, join } from "node:path"
import { fileURLToPath } from "node:url"

const __dirname = dirname(fileURLToPath(import.meta.url))

const CONTRACTS_DIR = join(__dirname, "../../../contracts/out")
const ABIS_DIR = join(__dirname, "../abis")

const TARGETS = [
  "VeilAidFactory.sol",
  "VeilAidCampaign.sol",
  "EligibilityRegistry.sol",
  "NullifierRegistry.sol",
  "CampaignTreasury.sol",
  "MockSemaphoreVerifier.sol",
  "SemaphoreVerifierAdapter.sol",
  "MockUSDC.sol",
]

await rm(ABIS_DIR, { recursive: true, force: true })
await mkdir(ABIS_DIR, { recursive: true })

for (const target of TARGETS) {
  const source = join(CONTRACTS_DIR, target, `${target.replace(".sol", "")}.json`)
  const dest = join(ABIS_DIR, `${target.replace(".sol", "")}.json`)
  await cp(source, dest)
}

console.log(`Copied ${TARGETS.length} ABIs to ${ABIS_DIR}`)
