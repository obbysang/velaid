import http from "node:http"
import { readFile } from "node:fs/promises"
import { dirname, extname, join, normalize } from "node:path"
import { fileURLToPath } from "node:url"
import { Contract, JsonRpcProvider } from "ethers"
import { ABIS, getDeployment } from "@veilaid/contracts"
import type { ChainId } from "@veilaid/contracts"

const __dirname = dirname(fileURLToPath(import.meta.url))
const WEB_DIR = join(__dirname, "../../web/public")

const PORT = Number(process.env.PORT ?? 4174)
const RPC_URL = process.env.RPC_URL ?? "http://127.0.0.1:8545"
const CHAIN_ID: ChainId = process.env.CHAIN_ID === "11155111" ? 11155111 : 31337

const MIME: Record<string, string> = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".json": "application/json", 
  ".png": "image/png",
  ".svg": "image/svg+xml",
}

const planet = new JsonRpcProvider(RPC_URL)

/**
 * Typed subset of the VeilAidCampaign surface used by the explorer.
 * Mirrors the narrowing used in `@veilaid/sdk`.
 */
type CampaignView = {
  config(): Promise<{
    id: bigint
    name: string
    token: string
    budget: bigint
    claimAmount: bigint
    merkleTreeDepth: bigint
    startTime: bigint
    endTime: bigint
    owner: string
  }>
  closed(): Promise<boolean>
  totalFunded(): Promise<bigint>
  totalClaims(): Promise<bigint>
  totalDistributed(): Promise<bigint>
  availableBalance(): Promise<bigint>
}

type FactoryView = {
  campaignCount(): Promise<bigint>
  campaigns(id: bigint): Promise<string>
  eligibilityRegistry(): Promise<string>
  treasury(): Promise<string>
  verifier(): Promise<string>
}

function asCampaign(c: Contract): CampaignView {
  return c as unknown as CampaignView
}

function asFactory(f: Contract): FactoryView {
  return f as unknown as FactoryView
}

function deployment(name: string): string | undefined {
  return getDeployment(CHAIN_ID, name)
}

function json(res: http.ServerResponse, status: number, body: unknown): void {
  res.writeHead(status, {
    "content-type": "application/json; charset=utf-8",
    "access-control-allow-origin": "*",
    "cache-control": "no-store",
  })
  res.end(JSON.stringify(body, null, 2))
}

async function handleExplorer(res: http.ServerResponse): Promise<void> {
  const factoryAddr = deployment("factory")
  if (!factoryAddr) {
    json(res, 503, {
      error: "factory not deployed",
      hint: "set VEILAID_ANVIL_FACTORY (and friends) in .env, then run `pnpm deploy:local` against a local anvil node",
    })
    return
  }

  const factory = asFactory(new Contract(factoryAddr, ABIS.veilaidFactory, planet))
  const campaignCount = await factory.campaignCount()

  const campaigns = []
  for (let id = 1n; id <= campaignCount; id += 1n) {
    const address = await factory.campaigns(id)
    const c = asCampaign(new Contract(address, ABIS.veilaidCampaign, planet))
    const [config, closed, totalFunded, totalClaims, totalDistributed] = await Promise.all([
      c.config(),
      c.closed(),
      c.totalFunded(),
      c.totalClaims(),
      c.totalDistributed(),
    ])
    campaigns.push({
      id: config.id.toString(),
      name: config.name,
      address,
      token: config.token,
      claimAmount: config.claimAmount.toString(),
      budget: config.budget.toString(),
      closed,
      totalFunded: totalFunded.toString(),
      totalClaims: totalClaims.toString(),
      totalDistributed: totalDistributed.toString(),
      startsAt: Number(config.startTime),
      endsAt: Number(config.endTime),
    })
  }

  json(res, 200, {
    chainId: CHAIN_ID,
    rpcUrl: RPC_URL,
    factory: factoryAddr,
    eligibilityRegistry: await factory.eligibilityRegistry(),
    treasury: await factory.treasury(),
    verifier: await factory.verifier(),
    campaignCount: campaignCount.toString(),
    campaigns,
  })
}

const server = http.createServer(async (req, res) => {
  const url = new URL(req.url ?? "/", `http://${req.headers.host ?? "localhost"}`)

  if (req.method === "GET" && url.pathname === "/health") {
    json(res, 200, { ok: true, service: "veilaid-api" })
    return
  }

  if (req.method === "GET" && url.pathname === "/api/explorer") {
    try {
      await handleExplorer(res)
    } catch (err) {
      const message = err instanceof Error ? err.message : String(err)
      json(res, 500, { error: "explorer query failed", detail: message })
    }
    return
  }

  if (req.method === "GET" && url.pathname.startsWith("/assets/")) {
    const relative = url.pathname.replace(/^\/assets\//, "")
    const file = normalize(join(WEB_DIR, relative))
    if (!file.startsWith(WEB_DIR)) {
      json(res, 403, { error: "forbidden" })
      return
    }
    try {
      const body = await readFile(file)
      res.writeHead(200, { "content-type": MIME[extname(file)] ?? "application/octet-stream" })
      res.end(body)
    } catch {
      json(res, 404, { error: "not found" })
    }
    return
  }

  if (req.method === "GET" && url.pathname === "/") {
    try {
      const body = await readFile(join(WEB_DIR, "index.html"))
      res.writeHead(200, { "content-type": MIME[".html"] })
      res.end(body)
    } catch {
      json(res, 500, { error: "web assets not built" })
    }
    return
  }

  json(res, 404, { error: "not found" })
})

server.listen(PORT, () => {
  console.log(`veilaid-api listening on http://localhost:${PORT}`)
  console.log(`  explorer: http://localhost:${PORT}/api/explorer`)
  console.log(`  ui:       http://localhost:${PORT}/`)
})