import http from "node:http"
import { readFile } from "node:fs/promises"
import { extname, join, normalize } from "node:path"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("../public", import.meta.url))
const PORT = Number(process.env.WEB_PORT ?? 5173)
const API_TARGET = process.env.API_URL ?? "http://127.0.0.1:4174"

const MIME = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".png": "image/png",
  ".svg": "image/svg+xml",
}

http
  .createServer(async (req, res) => {
    if (req.method === "GET" && req.url?.startsWith("/api/")) {
      const upstream = await fetch(`${API_TARGET}${req.url}`)
      res.writeHead(upstream.status, { "content-type": "application/json" })
      res.end(await upstream.text())
      return
    }

    const url = new URL(req.url ?? "/", `http://${req.headers.host ?? "localhost"}`)
    const file = normalize(join(root, url.pathname === "/" ? "index.html" : url.pathname))
    if (!file.startsWith(root)) {
      res.writeHead(403).end()
      return
    }
    try {
      const body = await readFile(file)
      res.writeHead(200, { "content-type": MIME[extname(file)] ?? "application/octet-stream" })
      res.end(body)
    } catch {
      res.writeHead(404, { "content-type": "text/plain" }).end("not found")
    }
  })
  .listen(PORT, () => {
    console.log(`@veilaid/web on http://localhost:${PORT} (API at ${API_TARGET})`)
  })