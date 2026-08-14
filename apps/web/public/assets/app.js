const status = document.querySelector("#status")
const table = document.querySelector("#campaigns")
const tbody = document.querySelector("#campaigns tbody")
const refresh = document.querySelector("#refresh")

const fmt = (wei, unit) => {
  const n = Number(wei)
  if (Number.isNaN(n)) return wei
  return (n / unit).toLocaleString("en-US", { maximumFractionDigits: 6 })
}

async function load() {
  status.classList.remove("hidden")
  table.classList.add("hidden")
  status.textContent = "querying chain…"
  try {
    const res = await fetch("/api/explorer")
    const data = await res.json()
    if (!res.ok) {
      status.textContent = `no deployment: ${data.hint ?? data.error ?? res.status}`
      return
    }

    status.textContent = `chain ${data.chainId} · factory ${data.factory} · 💰 treasury ${data.treasury}`
    table.classList.remove("hidden")
    tbody.innerHTML = ""

    const token = data.campaigns[0]?.token
    if (data.campaigns.length === 0) {
      const row = document.createElement("tr")
      row.innerHTML = `<td colspan="9" class="empty">no campaigns yet — run <code>pnpm deploy:local</code> and the Demo script</td>`
      tbody.appendChild(row)
      return
    }

    for (const c of data.campaigns) {
      const now = Math.floor(Date.now() / 1000)
      const state = c.closed ? "closed" : now < c.startsAt ? "scheduled" : now > c.endsAt ? "ended" : "active"
      const row = document.createElement("tr")
      const start = new Date(c.startsAt * 1000).toLocaleDateString()
      const end = new Date(c.endsAt * 1000).toLocaleDateString()
      row.innerHTML = `
        <td>${c.id}</td>
        <td class="name">${c.name}</td>
        <td><span class="pill ${state}">${state}</span></td>
        <td>${fmt(c.totalFunded, 1e6)} USDC</td>
        <td>${fmt(c.totalDistributed, 1e6)} USDC</td>
        <td>${c.totalClaims}</td>
        <td>${fmt(c.totalFunded - c.totalDistributed, 1e6)} USDC</td>
        <td>${fmt(c.claimAmount, 1e6)} USDC</td>
        <td>${start} → ${end}</td>
      `
      if (token) row.title = `token ${token}`
      tbody.appendChild(row)
    }
  } catch (err) {
    status.textContent = `error: ${err.message} — is the API up (pnpm --filter @veilaid/api start)?`
  } finally {
    status.classList.remove("hidden")
  }
}

refresh.addEventListener("click", load)
load()