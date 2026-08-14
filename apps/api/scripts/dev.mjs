import { spawn } from "node:child_process"
import { existsSync } from "node:fs"
import { join } from "node:path"
import { fileURLToPath } from "node:url"

const __dirname = fileURLToPath(new URL(".", import.meta.url))
const DIST = join(__dirname, "../dist/index.js")

const tsc = spawn("pnpm", ["-s", "node_modules/typescript/bin/tsc", "-p", "tsconfig.json", "--watch"], {
  cwd: join(__dirname, ".."),
  stdio: "inherit",
  shell: process.platform === "win32",
})

function startServer() {
  const server = spawn("node", ["--watch", DIST], {
    cwd: join(__dirname, ".."),
    stdio: "inherit",
    shell: process.platform === "win32",
  })
  server.on("exit", (code) => {
    process.exit(code ?? 0)
  })
}

const deadline = Date.now() + 30_000
const poll = setInterval(() => {
  if (existsSync(DIST)) {
    clearInterval(poll)
    startServer()
  } else if (Date.now() > deadline) {
    clearInterval(poll)
    console.error(`veilaid-api: dist/index.js was not produced within 30s`)
    process.exit(1)
  }
}, 300)