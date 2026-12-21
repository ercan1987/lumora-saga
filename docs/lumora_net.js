// Lumora Saga – Netzwerkbrücke zwischen Godot (WebAssembly) und Supabase Realtime.
// Godot ruft diese Funktionen über JavaScriptBridge auf und holt eingehende Ereignisse per drain() ab.
(function () {
  const SUPA_URL = "https://grloxlkdvvpqnyuwbrwp.supabase.co";
  const SUPA_KEY = "sb_publishable_moQJ0oxnzETXytKA-U4bag_YhyQHWgf";
  let client = null;
  const channels = {};
  const inbox = [];
  const emit = (o) => { inbox.push(o); if (inbox.length > 2000) inbox.splice(0, inbox.length - 2000); };

  window.LumoraNet = {
    available() { return !!(window.supabase && window.supabase.createClient); },
    init() {
      if (client) return true;
      if (!this.available()) return false;
      try {
        client = window.supabase.createClient(SUPA_URL, SUPA_KEY, {
          auth: { persistSession: false, autoRefreshToken: false },
          realtime: { params: { eventsPerSecond: 25 } },
        });
        return true;
      } catch (e) { emit({ t: "error", msg: String(e) }); return false; }
    },
    drain() {
      if (!inbox.length) return "";
      const out = JSON.stringify(inbox);
      inbox.length = 0;
      return out;
    },
    rpc(reqId, fn, argsJson) {
      if (!client) { emit({ t: "rpc", id: reqId, data: null, error: "offline" }); return; }
      client.rpc(fn, JSON.parse(argsJson || "{}")).then(
        ({ data, error }) => emit({ t: "rpc", id: reqId, data: data === undefined ? null : data, error: error ? (error.message || String(error)) : null }),
        (e) => emit({ t: "rpc", id: reqId, data: null, error: String(e) })
      );
    },
    join(name, key, presenceJson) {
      if (!client) return;
      if (channels[name]) this.leave(name);
      const presence = presenceJson ? JSON.parse(presenceJson) : null;
      const ch = client.channel(name, { config: { broadcast: { self: false, ack: false }, presence: { key: key || "" } } });
      ch.on("broadcast", { event: "m" }, ({ payload }) => emit({ t: "b", ch: name, p: payload }));
      ch.on("presence", { event: "sync" }, () => emit({ t: "presence", ch: name, state: ch.presenceState() }));
      ch.subscribe(async (status) => {
        emit({ t: "status", ch: name, s: status });
        if (status === "SUBSCRIBED" && presence) { try { await ch.track(presence); } catch (e) { } }
      });
      channels[name] = ch;
    },
    track(name, presenceJson) {
      const ch = channels[name];
      if (ch) ch.track(JSON.parse(presenceJson)).catch(() => { });
    },
    leave(name) {
      const ch = channels[name];
      if (ch) { try { client.removeChannel(ch); } catch (e) { } delete channels[name]; }
    },
    send(name, payloadJson) {
      const ch = channels[name];
      if (ch) ch.send({ type: "broadcast", event: "m", payload: JSON.parse(payloadJson) }).catch(() => { });
    },
    copy(text) {
      try { navigator.clipboard.writeText(text); return true; } catch (e) { return false; }
    },
    param(k) {
      try { return new URLSearchParams(location.search).get(k) || ""; } catch (e) { return ""; }
    },
  };
})();

// Grafik-Absturz abfangen: Verliert der Browser den WebGL-Kontext (Speicherdruck, Grafiktreiber,
// lange im Hintergrund), speichert das Spiel sofort und lädt die Seite neu – statt schwarzem Bild.
(function () {
  let saveCb = null;
  let lost = false;
  window.LumoraGuard = {
    setSave(cb) { saveCb = cb; },
    isLost() { return lost; },
  };
  function overlay(text) {
    const d = document.createElement("div");
    d.style.cssText = "position:fixed;inset:0;display:flex;align-items:center;justify-content:center;" +
      "background:rgba(12,14,30,0.92);color:#f3dfa6;font:600 20px sans-serif;z-index:9999;text-align:center;padding:24px";
    d.textContent = text;
    document.body.appendChild(d);
  }
  function hook() {
    const c = document.getElementById("canvas");
    if (!c) { setTimeout(hook, 250); return; }
    c.addEventListener("webglcontextlost", function (e) {
      e.preventDefault();
      if (lost) return;
      lost = true;
      try { if (saveCb) saveCb(); } catch (_) {}
      overlay("Die Grafik wurde vom Browser zurückgesetzt.\nDein Spiel ist gespeichert – Lumora startet neu …");
      // Godot schreibt den Spielstand im nächsten Durchlauf in den Browser-Speicher, danach neu laden
      setTimeout(function () { location.reload(); }, 2500);
    }, false);
  }
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", hook); else hook();
})();
