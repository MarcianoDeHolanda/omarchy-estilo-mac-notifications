function readRows(raw) {
  if (typeof raw !== "string" || raw.length > 2000000) return []
  try {
    const rows = JSON.parse(raw)
    return Array.isArray(rows) ? rows.slice(0, 100) : []
  } catch (error) {
    return []
  }
}

function plainText(value, limit) {
  return typeof value === "string" ? value.slice(0, limit).trim() : ""
}

function screenshotActions(row) {
  if (row.app !== "omasnap" || typeof row.execActions !== "string" || row.execActions.length > 8192)
    return []
  const stored = readRows(row.execActions)
  const open = stored.find(action => Array.isArray(action?.argv) && action.argv.length === 2
    && action.argv[0] === "xdg-open" && typeof action.argv[1] === "string"
    && action.argv[1].length <= 1024 && /^\/[^\x00-\x1f\x7f]*\.png$/i.test(action.argv[1]))
  if (!open) return []

  const path = open.argv[1]
  const edit = stored.find(action => Array.isArray(action?.argv) && action.argv.length === 4
    && action.argv[0] === "/usr/bin/omasnap" && action.argv[1] === "--recent"
    && typeof action.argv[2] === "string" && /^[a-f0-9]{32}$/i.test(action.argv[2])
    && action.argv[3] === path)
  const actions = [{ kind: "open", path, token: "" }]
  if (edit) actions.push({ kind: "edit", path, token: edit.argv[2] })
  return actions
}

const retention = 24 * 60 * 60
const validKey = /^[A-Za-z0-9_-]{1,120}$/

function readDismissals(raw, now) {
  const empty = { clearedThrough: 0, dismissed: {} }
  if (typeof raw !== "string" || raw.length > 100000) return empty
  let data
  try { data = JSON.parse(raw) } catch (error) { return empty }
  if (Number.isFinite(data)) return { clearedThrough: data, dismissed: {} }
  if (!data || !Number.isFinite(data.clearedThrough)) return empty
  const dismissed = {}
  for (const [key, timestamp] of Object.entries(data.dismissed || {})) {
    if (validKey.test(key) && Number.isFinite(timestamp) &&
        timestamp > Math.max(data.clearedThrough, now - retention))
      dismissed[key] = timestamp
  }
  return { clearedThrough: data.clearedThrough, dismissed }
}

function recentRows(live, history, clearedThrough, now, dismissed = {}) {
  const rows = []
  const earliest = Math.max(clearedThrough, now - retention)
  for (const row of live.concat(history)) {
    if (!row || typeof row.ts !== "number" || !Number.isFinite(row.ts) || row.ts <= earliest) continue
    const key = plainText(row.key, 120)
    const app = plainText(row.app, 100)
    const summary = plainText(row.summary, 280)
    const body = plainText(row.body, 550)
    const group = plainText(row.groupKey, 256)
    if (validKey.test(key) && (summary || body)) {
      const groupId = group.startsWith("web:") ? group : app ? "app:" + app.toLowerCase() : "toast:" + key
      rows.push({ key, groupKey: groupId, app, summary, body, timestamp: row.ts, actions: screenshotActions(row), aliases: [] })
    }
  }
  rows.sort((a, b) => b.timestamp - a.timestamp)

  const keys = new Set()
  const messages = new Map()
  for (const row of rows) {
    const message = JSON.stringify([row.app, row.summary, row.body, row.timestamp])
    if (keys.has(row.key)) continue
    keys.add(row.key)
    if (!messages.has(message)) messages.set(message, row)
    messages.get(message).aliases.push(row.key)
  }
  return Array.from(messages.values()).filter(row => !row.aliases.some(key => dismissed[key] === row.timestamp))
}

function groupRows(notifications) {
  const groups = new Map()
  for (const row of notifications) {
    if (!groups.has(row.groupKey)) groups.set(row.groupKey, [])
    groups.get(row.groupKey).push(row)
  }
  return Array.from(groups, ([key, rows]) => ({ key, rows }))
}

if (typeof module !== "undefined")
  module.exports = { readRows, readDismissals, recentRows, groupRows }
