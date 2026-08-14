import { existsSync } from "node:fs"
import { join } from "node:path"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("../public", import.meta.url))

for (const asset of ["index.html", "assets/app.js", "assets/styles.css"]) {
  if (!existsSync(join(root, asset))) {
    console.error(`@veilaid/web: missing asset ${asset}`)
    process.exit(1)
  }
}

console.log("@veilaid/web: static assets OK (served by @veilaid/api)")