// Lokaler Test-Relay: ahmt Supabase-Realtime-Kanäle (Presence + Broadcast) nach, RPCs werden simuliert.
// Start: node tools/relay.js 8790
const { WebSocketServer } = require(process.env.WS_PATH || "ws");
const crypto = require("crypto");
const port = +(process.argv[2] || 8790);
const wss = new WebSocketServer({ port });
const chans = {}; // ch -> Map(ws -> {key, pres})
const chars = {};
function pstate(ch) {
  const st = {};
  for (const [, m] of chans[ch] || []) if (m.pres) st[m.key] = [m.pres];
  return st;
}
function syncPresence(ch) {
  for (const [ws] of chans[ch] || []) ws.send(JSON.stringify({ t: "presence", ch, state: pstate(ch) }));
}
wss.on("connection", (ws) => {
  ws.on("message", (raw) => {
    let o; try { o = JSON.parse(raw); } catch { return; }
    if (o.op === "join") {
      (chans[o.ch] ||= new Map()).set(ws, { key: o.key, pres: o.pres });
      ws.send(JSON.stringify({ t: "status", ch: o.ch, s: "SUBSCRIBED" }));
      syncPresence(o.ch);
    } else if (o.op === "track") {
      const m = chans[o.ch] && chans[o.ch].get(ws); if (m) { m.pres = o.pres; syncPresence(o.ch); }
    } else if (o.op === "leave") {
      if (chans[o.ch]) { chans[o.ch].delete(ws); syncPresence(o.ch); }
    } else if (o.op === "send") {
      for (const [peer] of chans[o.ch] || []) if (peer !== ws) peer.send(JSON.stringify({ t: "b", ch: o.ch, p: o.p }));
    } else if (o.op === "rpc") {
      let data = null, error = null;
      if (o.fn === "lumora_register") { const id = crypto.randomUUID(); chars[id] = o.args; data = id; }
      else if (o.fn === "lumora_group_info") data = { guild: null, guild_members: [], party: null, party_members: [], invites: [] };
      else if (o.fn === "lumora_save") data = new Date().toISOString();
      else if (o.fn === "lumora_ranking") data = [];
      ws.send(JSON.stringify({ t: "rpc", id: o.id, data, error }));
    }
  });
  ws.on("close", () => { for (const ch in chans) if (chans[ch].delete(ws)) syncPresence(ch); });
});
console.log("relay on", port);
