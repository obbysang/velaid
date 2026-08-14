# VeilAid

Private, verifiable financial aid. Institutions fund campaigns; verified recipients claim
anonymously via Semaphore zero-knowledge proofs; every recipient is a fresh, unlinkable wallet.

## Architecture

```
apps/api       Read-only explorer API + static web server (node:http, ethers v6)
apps/web       Explorer UI (plain HTML/JS/CSS, served by the API)
packages/contracts   ABI/address registry for the Solidity contracts
packages/credentials Kohaku-style identity credentials (chain-scoped EIP-712)
packages/privacy     Fresh-wallet derivation (unlinkable recipient addresses)
packages/sdk         Campaign creation, claiming, institution flows
packages/semaphore   Group management + zero-knowledge proof helpers
contracts/           Solidity contracts + forge tests + deploy/demo scripts
```

## Prerequisites

- [Foundry](https://book.getfoundry.sh/getting-started/installation) (`forge`, `cast`, `anvil`)
  — on Windows, extract the binary release and add `~\.foundry\bin` to `PATH`
- Node.js 20+, pnpm 9+

## Bootstrap

```bash
pnpm install        # also runs: git submodule update --init --recursive
pnpm -r build       # typecheck + compile every package and app
pnpm test           # forge test --root contracts  (24 tests)
```

## Local end-to-end demo

```bash
anvil                 # local chain on 127.0.0.1:8545, opens 10 funded accounts
pnpm deploy:local     # forge script Deploy.s.sol — prints all addresses
# copy the printed addresses into .env (see .env.example), then:
pnpm demo             # forge script Demo.s.sol — runs a full campaign lifecycle
pnpm dev              # apps/api on :4174, apps/web on :5173 (manual proxy):
#   http://localhost:5173            UI
#   http://localhost:4174/api/explorer   machine-readable explorer
```

`pnpm dev` runs every workspace `dev` script; the API serves both the explorer JSON and
the web UI on :4174.

## Production path

`Deploy.s.sol` and `Demo.s.sol` use `MockSemaphoreVerifier` for local testing. The real
Groth16 `SemaphoreVerifier` is wrapped by `SemaphoreVerifierAdapter` in
`contracts/src/verifiers/`; deploy it with the Semaphore circuits
(`packages/semaphore/src/artifacts/` expects `semaphore.wasm` / `semaphore.zkey`) and point
the factory at it on Sepolia.

## Notes

- Recipient addresses are derived per-claim (`packages/privacy`), so no on-chain address
  is ever reused — observer linkage is impossible.
- Campaign state is public (budget, funded, distributed), but **who** received is not
  revealed anywhere; `EligibilityRegistry` only stores proof-of-eligibility, and
  `NullifierRegistry` prevents double-claiming without linking identity.
- `packages/credentials` hardcodes `chainId: 1` in its EIP-712 domain; adapt per chain.

## Layout of the Solidity side

- `contracts/src/treasury/CampaignTreasury.sol` — escrow + release bookkeeping
- `contracts/src/factory/VeilAidFactory.sol` — campaign lifecycle
- `contracts/src/campaign/VeilAidCampaign.sol` — claims, budgets, windows
- `contracts/src/registries/` — eligibility + nullifier registries
- `contracts/src/mocks/` — MockUSDC, MockSemaphoreVerifier (tests/demo only)
- `contracts/test/` — 24 tests across 3 suites (PrivacyProperties, Permissions, CampaignLifecycle)