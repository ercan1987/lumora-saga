extends Node
## Netzwerk: Supabase Realtime (Web) oder lokaler Test-Relay (Desktop, --relay=ws://...).
## Kanäle mit Presence + Broadcast, gebündelte Nachrichten, RPCs mit Rückruf.

signal status_changed(online: bool)
signal channel_msg(ch: String, from_id: String, e: String, p: Dictionary)
signal presence(ch: String, members: Dictionary)

const FLUSH := 0.1
var js = null               # JavaScriptObject (Web)
var ws: WebSocketPeer = null  # Test-Relay
var relay_url := ""
var online := false
var my_id := ""
var secret := ""
var joined := {}            # ch -> true
var outbox := {}            # ch -> Array
var flush_t := 0.0
var rpc_cbs := {}
var rpc_seq := 0
var members := {}           # ch -> {id: info}
var join_time := 0
var ws_ready := false
var ws_pending: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--relay="):
			relay_url = a.substr(8)
	join_time = int(Time.get_unix_time_from_system() * 1000)


func start() -> bool:
	## Verbindung herstellen (ohne Anmeldung). true, wenn ein Transport verfügbar ist.
	if online:
		return true
	if OS.has_feature("web"):
		var avail = JavaScriptBridge.eval("typeof window.LumoraNet === 'object' && window.LumoraNet.init()", true)
		if avail:
			js = JavaScriptBridge.get_interface("LumoraNet")
			online = true
	elif relay_url != "":
		ws = WebSocketPeer.new()
		if ws.connect_to_url(relay_url) == OK:
			online = true
	status_changed.emit(online)
	return online


func url_param(k: String) -> String:
	if js:
		return str(js.param(k))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return ""


func copy_text(t: String) -> void:
	if js:
		js.copy(t)
	else:
		DisplayServer.clipboard_set(t)


# ---------------------------------------------------------------- RPC
func rpc_call(fn: String, args: Dictionary, cb: Callable = Callable()) -> void:
	rpc_seq += 1
	var id := str(rpc_seq)
	rpc_cbs[id] = cb
	if js:
		js.rpc(id, fn, JSON.stringify(args))
	elif ws:
		_ws_send({"op": "rpc", "id": id, "fn": fn, "args": args})
	else:
		_rpc_done(id, null, "offline")


func _rpc_done(id: String, data, err) -> void:
	var cb: Callable = rpc_cbs.get(id, Callable())
	rpc_cbs.erase(id)
	if cb.is_valid():
		cb.call(data, err)


# ---------------------------------------------------------------- Kanäle
func join(ch: String, pres: Dictionary) -> void:
	if not online:
		return
	joined[ch] = true
	members[ch] = {}
	if not pres.has("t"):
		pres["t"] = join_time
	if js:
		js.join(ch, my_id, JSON.stringify(pres))
	elif ws:
		_ws_send({"op": "join", "ch": ch, "key": my_id, "pres": pres})


func track(ch: String, pres: Dictionary) -> void:
	if not joined.has(ch):
		return
	if not pres.has("t"):
		pres["t"] = join_time
	if js:
		js.track(ch, JSON.stringify(pres))
	elif ws:
		_ws_send({"op": "track", "ch": ch, "pres": pres})


func leave(ch: String) -> void:
	if not joined.has(ch):
		return
	joined.erase(ch)
	members.erase(ch)
	outbox.erase(ch)
	if js:
		js.leave(ch)
	elif ws:
		_ws_send({"op": "leave", "ch": ch})


func send(ch: String, e: String, p: Dictionary = {}) -> void:
	## Wird gebündelt und alle 100 ms als eine Nachricht verschickt.
	if not joined.has(ch):
		return
	p["e"] = e
	if not outbox.has(ch):
		outbox[ch] = []
	outbox[ch].append(p)


func send_now(ch: String, e: String, p: Dictionary = {}) -> void:
	send(ch, e, p)
	_flush()


func _flush() -> void:
	for ch in outbox.keys():
		var list: Array = outbox[ch]
		if list.is_empty():
			continue
		var msg := {"f": my_id, "l": list}
		outbox[ch] = []
		if js:
			js.send(ch, JSON.stringify(msg))
		elif ws:
			_ws_send({"op": "send", "ch": ch, "p": msg})


func is_joined(ch: String) -> bool:
	return joined.has(ch)


# ---------------------------------------------------------------- Schleife
func _process(delta: float) -> void:
	if not online:
		return
	flush_t += delta
	if flush_t >= FLUSH:
		flush_t = 0.0
		_flush()
	if js:
		var raw = js.drain()
		if raw != null and str(raw) != "":
			var arr = JSON.parse_string(str(raw))
			if arr is Array:
				for ev in arr:
					_handle(ev)
	elif ws:
		ws.poll()
		var st := ws.get_ready_state()
		if st == WebSocketPeer.STATE_OPEN:
			if not ws_ready:
				ws_ready = true
				for m in ws_pending:
					ws.send_text(m)
				ws_pending.clear()
			while ws.get_available_packet_count() > 0:
				var ev = JSON.parse_string(ws.get_packet().get_string_from_utf8())
				if ev is Dictionary:
					_handle(ev)
		elif st == WebSocketPeer.STATE_CLOSED and ws_ready:
			ws_ready = false
			online = false
			status_changed.emit(false)


func _ws_send(o: Dictionary) -> void:
	var s := JSON.stringify(o)
	if ws_ready:
		ws.send_text(s)
	else:
		ws_pending.append(s)


func _handle(ev: Dictionary) -> void:
	match str(ev.get("t", "")):
		"rpc":
			_rpc_done(str(ev.id), ev.get("data"), ev.get("error"))
		"b":
			var p = ev.get("p")
			if not (p is Dictionary):
				return
			var from := str(p.get("f", ""))
			if from == my_id:
				return
			for item in p.get("l", []):
				if item is Dictionary:
					channel_msg.emit(str(ev.ch), from, str(item.get("e", "")), item)
		"presence":
			var st = ev.get("state", {})
			var out := {}
			if st is Dictionary:
				for key in st:
					var arr = st[key]
					if arr is Array and arr.size() > 0 and arr[0] is Dictionary:
						var info: Dictionary = arr[0]
						var pid := str(info.get("id", key))
						if pid != "":
							out[pid] = info
			members[str(ev.ch)] = out
			presence.emit(str(ev.ch), out)
		"status":
			if str(ev.get("s", "")) in ["CHANNEL_ERROR", "TIMED_OUT", "CLOSED"]:
				push_warning("Kanal %s: %s" % [ev.get("ch"), ev.get("s")])
		"error":
			push_warning("Netz: %s" % ev.get("msg"))


static func new_secret() -> String:
	var c := Crypto.new()
	return c.generate_random_bytes(24).hex_encode()
