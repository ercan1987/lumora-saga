class_name WeaponRig
extends RefCounted
## Waffe als eigener Körper in der Hand einer Figur (alle Berufe, Mitspieler und NPCs).
## Die Waffe ist ein räumlicher Richtungsvektor an einer gedämpften Feder: Die Figur gibt nur vor, wohin
## die Waffe SOLL (Haltung, Ausholen, Hieb, Stoß) – Gewicht, Trägheit, Ausschwingen und Rückprall ergeben
## sich aus der Rechnung. Für die Anzeige wird schräg von oben projiziert: Klingen verkürzen sich, wenn sie
## zur Kamera zeigen, und werden schmaler, wenn man auf die Schneide schaut.
##
## Haltungen sind [vorne, außen, oben] aus Sicht der Figur ("außen" = Seite der Waffenhand).

const SN := 0.5      # Blickwinkel, in dem die Figuren gezeichnet sind (30 Grad von oben)
const CS := 0.866
const CONTACT := 0.40   # Anteil der Angriffsdauer bis zum Aufprall
const MIN_LEN := 0.60   # stärkste Verkürzung (darunter wäre die Waffe nicht mehr lesbar)

## k = Federhärte (leicht/flink = hoch), z = Dämpfung (<1 schwingt nach), lag = Trägheit beim Anlaufen/Anhalten,
## move = Hiebart, relax/guard = Haltung in Ruhe / im Kampf, flat = kleinste Breite von der Kante gesehen
## (1 = rund), flex = Biegung durch Schwung
const STYLE := {
	"dagger": {"k": 420.0, "z": 0.90, "lag": 0.030, "move": "slash", "relax": Vector3(0.78, 0.25, -0.42), "guard": Vector3(0.75, 0.25, 0.45), "flat": 0.78, "flex": 0.0},
	"sword": {"k": 230.0, "z": 0.74, "lag": 0.042, "move": "slash", "relax": Vector3(0.70, 0.36, -0.48), "guard": Vector3(0.55, 0.40, 0.62), "flat": 0.72, "flex": 0.0},
	"mace": {"k": 190.0, "z": 0.66, "lag": 0.048, "move": "chop", "relax": Vector3(0.66, 0.36, -0.52), "guard": Vector3(0.40, 0.42, 0.75), "flat": 1.0, "flex": 0.0},
	"axe": {"k": 165.0, "z": 0.64, "lag": 0.050, "move": "chop", "relax": Vector3(0.62, 0.36, -0.42), "guard": Vector3(0.35, 0.45, 0.78), "flat": 0.62, "flex": 0.0},
	"2hsword": {"k": 125.0, "z": 0.66, "lag": 0.050, "move": "chop", "relax": Vector3(0.26, 0.38, 0.88), "guard": Vector3(0.42, 0.42, 0.72), "flat": 0.72, "flex": 0.0},
	"spear": {"k": 200.0, "z": 0.72, "lag": 0.028, "move": "thrust", "relax": Vector3(0.24, 0.18, 0.95), "guard": Vector3(0.66, 0.25, 0.52), "flat": 0.8, "flex": 0.0040},
	"rod": {"k": 220.0, "z": 0.78, "lag": 0.030, "move": "tap", "relax": Vector3(0.16, 0.22, 1.0), "guard": Vector3(0.34, 0.25, 0.92), "flat": 1.0, "flex": 0.0025},
	"bow": {"k": 300.0, "z": 0.85, "lag": 0.022, "move": "aim", "relax": Vector3(0.10, 0.34, 0.92), "guard": Vector3(0.0, 0.12, 1.0), "flat": 0.62, "flex": 0.0},
	"crossbow": {"k": 220.0, "z": 0.72, "lag": 0.030, "move": "shoot", "relax": Vector3(0.80, 0.25, -0.35), "guard": Vector3(0.95, 0.10, 0.12), "flat": 0.70, "flex": 0.0},
	"katar": {"k": 420.0, "z": 0.86, "lag": 0.030, "move": "jab", "relax": Vector3(0.62, 0.40, -0.55), "guard": Vector3(0.85, 0.25, 0.30), "flat": 0.74, "flex": 0.0},
	"knuckle": {"k": 480.0, "z": 0.90, "lag": 0.020, "move": "jab", "relax": Vector3(0.45, 0.30, -0.75), "guard": Vector3(0.88, 0.20, 0.25), "flat": 0.80, "flex": 0.0},
	"book": {"k": 260.0, "z": 0.85, "lag": 0.024, "move": "tap", "relax": Vector3(0.20, 0.20, 0.95), "guard": Vector3(0.25, 0.20, 0.95), "flat": 0.80, "flex": 0.0},
	"instrument": {"k": 240.0, "z": 0.80, "lag": 0.022, "move": "strum", "relax": Vector3(0.18, 0.42, 0.88), "guard": Vector3(0.20, 0.50, 0.85), "flat": 0.86, "flex": 0.0},
	"whip": {"k": 150.0, "z": 0.70, "lag": 0.050, "move": "lash", "relax": Vector3(0.62, 0.42, 0.30), "guard": Vector3(0.62, 0.42, 0.42), "flat": 1.0, "flex": 0.055},
}

## Hiebwege: [Anteil der Angriffsdauer, Haltung, Vorschub entlang der Waffe in Pixeln]
const PATHS := {
	"slash": [[0.0, Vector3(0.45, 0.55, 0.60), 0.0], [0.16, Vector3(-0.25, 0.70, 0.75), -1.0], [0.29, Vector3(-0.48, 0.62, 0.70), -1.0],
		[0.36, Vector3(0.45, 0.70, 0.50), 0.0], [0.41, Vector3(0.95, 0.12, 0.08), 1.0], [0.49, Vector3(0.62, -0.68, -0.28), 1.0], [0.70, Vector3(0.46, -0.72, -0.26), 0.0], [1.0, Vector3(0.62, 0.18, 0.25), 0.0]],
	"chop": [[0.0, Vector3(0.35, 0.40, 0.80), 0.0], [0.15, Vector3(-0.30, 0.30, 0.95), -1.0], [0.30, Vector3(-0.64, 0.22, 0.75), -1.0],
		[0.365, Vector3(0.30, 0.25, 0.95), 0.0], [0.415, Vector3(0.96, 0.10, 0.10), 1.0], [0.49, Vector3(0.82, -0.10, -0.50), 1.0], [0.74, Vector3(0.82, -0.08, -0.46), 1.0], [1.0, Vector3(0.62, 0.25, 0.20), 0.0]],
	"thrust": [[0.0, Vector3(0.80, 0.22, 0.35), 0.0], [0.18, Vector3(0.92, 0.18, 0.20), -7.0], [0.31, Vector3(0.95, 0.16, 0.14), -10.0],
		[0.41, Vector3(1.0, 0.04, 0.04), 11.0], [0.52, Vector3(1.0, 0.02, 0.0), 12.0], [0.78, Vector3(0.95, 0.12, 0.15), 0.0], [1.0, Vector3(0.80, 0.22, 0.35), 0.0]],
	"jab": [[0.0, Vector3(0.80, 0.30, 0.20), 0.0], [0.20, Vector3(0.62, 0.62, 0.20), -3.0], [0.31, Vector3(0.60, 0.66, 0.16), -4.0],
		[0.40, Vector3(1.0, 0.0, 0.08), 5.0], [0.50, Vector3(0.96, -0.28, 0.0), 5.0], [0.74, Vector3(0.86, -0.12, 0.10), 1.0], [1.0, Vector3(0.80, 0.25, 0.20), 0.0]],
	"tap": [[0.0, Vector3(0.25, 0.25, 0.95), 0.0], [0.18, Vector3(-0.22, 0.26, 1.0), 1.0], [0.30, Vector3(-0.32, 0.24, 0.95), 2.0],
		[0.41, Vector3(0.80, 0.12, 0.50), 2.0], [0.52, Vector3(0.88, 0.06, 0.30), 1.0], [0.78, Vector3(0.66, 0.16, 0.62), 0.0], [1.0, Vector3(0.34, 0.25, 0.92), 0.0]],
	"aim": [[0.0, Vector3(0.05, 0.15, 1.0), 0.0], [0.15, Vector3(0.0, 0.05, 1.0), 0.0], [0.39, Vector3(0.0, 0.05, 1.0), 0.0],
		[0.44, Vector3(0.18, 0.05, 0.98), 0.0], [0.60, Vector3(0.10, 0.08, 1.0), 0.0], [1.0, Vector3(0.05, 0.15, 1.0), 0.0]],
	"shoot": [[0.0, Vector3(0.95, 0.12, 0.10), 0.0], [0.20, Vector3(1.0, 0.05, 0.05), 0.0], [0.39, Vector3(1.0, 0.05, 0.05), 0.0],
		[0.44, Vector3(0.90, 0.05, 0.42), -5.0], [0.66, Vector3(0.98, 0.06, 0.15), -1.0], [1.0, Vector3(0.95, 0.10, 0.10), 0.0]],
	"strum": [[0.0, Vector3(0.20, 0.50, 0.85), 0.0], [0.22, Vector3(0.10, 0.68, 0.74), 0.0], [0.34, Vector3(0.10, 0.70, 0.72), 0.0],
		[0.42, Vector3(0.40, 0.34, 0.86), 1.0], [0.60, Vector3(0.28, 0.46, 0.86), 0.0], [1.0, Vector3(0.20, 0.50, 0.85), 0.0]],
	"lash": [[0.0, Vector3(0.45, 0.45, 0.60), 0.0], [0.16, Vector3(-0.50, 0.45, 0.80), 0.0], [0.28, Vector3(-0.75, 0.35, 0.55), 0.0],
		[0.36, Vector3(0.30, 0.30, 0.95), 0.0], [0.42, Vector3(1.0, 0.05, 0.12), 2.0], [0.56, Vector3(0.95, -0.10, -0.10), 2.0], [0.80, Vector3(0.75, 0.10, 0.10), 0.0], [1.0, Vector3(0.62, 0.40, 0.35), 0.0]],
}

var st: Dictionary = STYLE["sword"]
var size := 1.0              # Größe an dieser Figur
var reach := 40.0            # Griff bis Spitze in Bildpunkten
var d := Vector3(0, 1, 0)    # Richtung in der Welt (x, oben, z)
var v := Vector3.ZERO        # Änderung je Sekunde
var ax := 0.0                # Vorschub entlang der Waffe
var axv := 0.0
var alert := 0.0             # 1 = Kampfhaltung, sinkt nach dem letzten Hieb
var bend := 0.0
var pull := 0.0              # Bogensehne 0–1
var pullv := 0.0
var arrow := false
var lum := 1.0
var front := true
var fresh := true
var time := 0.0
var trail: Array = []        # [Alter, Spitze, Klingenmitte] in Bildpunkten ab Fußpunkt
var last_vel := Vector2.ZERO
var soft := Vector2.ZERO     # geglättete Hand, nur für den Schweif
var calm := true             # keine schnelle Drehung: Anzeige rastet in feinen Stufen ein (kein Kantenflimmern)
var shown_a := 0.0
var last_a := 0.0
var omega := 0.0
var roll := 1.0
var lean_back := 1.0         # wie weit beim Ausholen nach hinten (große Köpfe der alten Figuren verdecken sonst die Klinge)
var facing_cam := 1.0        # wie breit man die Waffe sieht (Pfeil nur zeigen, wenn er nicht auf die Kamera zeigt)


func setup(wtype: String, tip: float, scale: float) -> void:
	st = STYLE.get(wtype, STYLE["sword"])
	size = scale
	reach = tip * scale
	fresh = true
	trail.clear()


static func to_world(p: Vector3, yaw: float) -> Vector3:
	## Bildachsen (rechts, oben, zur Kamera) -> Weltachsen
	return Vector3(p.x * cos(yaw) + p.z * sin(yaw), p.y, -p.x * sin(yaw) + p.z * cos(yaw))


static func to_screen(p: Vector3, yaw: float) -> Vector3:
	return Vector3(p.x * cos(yaw) - p.z * sin(yaw), p.y, p.x * sin(yaw) + p.z * cos(yaw))


static func pose(p: Vector3, d8: int, side: float) -> Vector3:
	## Haltung [vorne, außen, oben] -> Bildachsen
	var a := d8 * PI / 4.0
	var f := Vector3(sin(a), 0, cos(a))
	var s := Vector3(-cos(a), 0, sin(a)) * side
	return (f * p.x + s * p.y + Vector3(0, p.z, 0)).normalized()


## Hiebweg je Blickrichtung lesbar halten: Von hinten gesehen verschwände die Klinge beim Durchziehen
## hinter dem Körper, und eine Waffenhand auf der Kameraseite würde auf den Betrachter zu ausholen.
static func stage(p: Vector3, d8: int, side: float) -> Vector3:
	var a := d8 * PI / 4.0
	var away := maxf(0.0, -cos(a))
	var near := maxf(0.0, sin(a) * side)
	if p.y < 0.0:
		p.y *= 1.0 - 1.15 * away
		p.z += 0.45 * away
	else:
		p.y *= 1.0 - 0.75 * near
	return p


func _path(p: float) -> Array:
	var keys: Array = PATHS[st.move]
	for i in range(1, keys.size()):
		if p <= keys[i][0]:
			var u: float = (p - keys[i - 1][0]) / (keys[i][0] - keys[i - 1][0])
			var q := u * u * (3.0 - 2.0 * u)
			var a: Vector3 = keys[i - 1][1]
			var b: Vector3 = keys[i][1]
			return [a.normalized().slerp(b.normalized(), q), lerpf(keys[i - 1][2], keys[i][2], q)]
	return [keys[-1][1], 0.0]


## Ein Zeitschritt. phase: Angriff 0–1 (sonst -1), dur: Dauer des Angriffs, vel: Laufgeschwindigkeit in der Welt
func step(delta: float, d8: int, yaw: float, side: float, kind: int, phase: float, dur: float, vel: Vector2, hand: Vector2) -> void:
	if delta <= 0.0:
		return
	time += delta
	for q in trail:
		q[0] += delta
	while not trail.is_empty() and trail[0][0] > 0.12:
		trail.pop_front()
	var attacking := phase >= 0.0 and phase < 1.0
	alert = 1.0 if attacking else maxf(0.0, alert - delta / 3.5)
	var run := clampf(vel.length() / 150.0, 0.0, 1.4)
	# Beschleunigung über ein paar Bilder verteilt, sonst ruckt die Waffe beim Losgehen
	var sv := last_vel.lerp(vel, 1.0 - exp(-delta / 0.06))
	var acc := sv - last_vel
	last_vel = sv
	v -= Vector3(acc.x, 0, acc.y) * float(st.lag) * (0.3 if attacking else 1.0)
	if soft.distance_to(hand) > 26.0:
		soft = hand
		trail.clear()
	soft = hand if soft == Vector2.ZERO or not attacking else soft.lerp(hand, 1.0 - exp(-delta / 0.03))
	var n := clampi(int(ceil(delta / 0.004)), 1, 16)
	var h := minf(delta, 0.064) / n
	for i in n:
		var want: Vector3
		var wax := 0.0
		var k: float = st.k
		var z: float = st.z
		if attacking:
			var p0 := phase - (delta / maxf(0.05, dur)) * (1.0 - float(i + 1) / n)
			var g := _path(clampf(p0, 0.0, 1.0))
			var gp: Vector3 = g[0]
			if gp.x < 0.0:
				gp.x *= lean_back
			want = pose(stage(gp, d8, side), d8, side)
			wax = g[1]
			# Der Arm führt: beim Ausholen und Zuschlagen kräftig, danach trägt das Eigengewicht den Schwung aus
			var tempo := clampf(0.34 / maxf(0.12, dur), 0.7, 2.4)
			var lead := 9.0 if p0 < 0.47 else 1.6
			k *= lead * tempo * tempo
			z = 0.85 if p0 < 0.47 else float(st.z)
		else:
			var s := smoothstep(0.0, 0.35, alert)
			var b: Vector3 = (st.relax as Vector3).lerp(st.guard, s)
			match kind:
				1:
					# Laufen: Waffe leicht zurückgenommen, wippt ruhig im Schritt mit
					var ph := time * TAU / 0.62
					b += Vector3(-0.12 * run + sin(ph) * 0.07, 0.03, 0.03 + cos(ph * 2.0) * 0.045)
					z = maxf(z, 0.95)
				4:
					if st.move in ["slash", "chop", "jab", "shoot"]:
						b = Vector3(0.55, 0.60, 0.05)
				6:
					# Im Sattel: Waffe über den Hals des Reittiers halten, sie wippt im Trab
					if st.move in ["slash", "chop", "jab", "shoot", "lash"]:
						b = Vector3(0.30, 0.42, 0.85)
					elif st.move == "thrust":
						b = Vector3(0.34, 0.22, 0.90)
					b.z += sin(time * 11.0) * 0.10 * run
					b.x += cos(time * 11.0) * 0.06 * run
				5:
					b = Vector3(0.25, 0.10, 1.0) + Vector3(sin(time * 9.0), cos(time * 7.0), 0) * 0.04
			if b.z < 0.0:
				b.z += 0.30 * maxf(0.0, cos(d8 * PI / 4.0))   # auf die Kamera zu: Spitze nicht in den Boden
			want = pose(b, d8, side)
		want = to_world(want, yaw)
		if fresh:
			d = want
			v = Vector3.ZERO
			fresh = false
			shown_a = _angle(yaw)
			last_a = shown_a
		# genau entgegengesetzt gäbe es keine Drehrichtung: über oben führen
		if d.dot(want) < -0.85:
			want = (want + Vector3(0, 0.8, 0)).normalized()
		var to := want - d * want.dot(d)
		if to.length() > 0.0001:
			to = to.normalized() * d.angle_to(want)
		v += (to * k - v * 2.0 * z * sqrt(k)) * h
		v -= d * v.dot(d)
		if v.length() > 95.0:
			v = v.normalized() * 95.0
		d = (d + v * h).normalized()
		var ka := 3600.0 if attacking else 260.0
		axv += ((wax - ax) * ka - axv * 1.7 * sqrt(ka)) * h
		ax += axv * h
		# Schweif nur während des eigentlichen Hiebs, dicht genug für eine glatte Kurve
		if attacking and phase > 0.33 and phase < 0.60 and st.move in ["slash", "chop", "thrust", "jab"] and (i % 2 == 0 or i == n - 1):
			var t := tip2(yaw)
			trail.append([(1.0 - float(i + 1) / n) * delta, soft + t[0], soft + t[1]])
	# Drehgeschwindigkeit im Bild -> Biegung von Peitsche und Schäften
	var a := _angle(yaw)
	omega = lerpf(omega, wrapf(a - last_a, -PI, PI) / delta, 1.0 - exp(-delta / 0.025))
	last_a = a
	calm = not attacking and absf(omega) < 1.2
	# Bogen: spannen, loslassen, Sehne schwingt kurz nach
	if st.move == "aim":
		if attacking and phase < CONTACT:
			pull = smoothstep(0.04, 0.32, phase)
			pullv = 0.0
			arrow = phase > 0.03
		else:
			arrow = false
			for i in n:
				pullv += (-pull * 9000.0 - pullv * 38.0) * h
				pull += pullv * h


func _angle(yaw: float) -> float:
	var p := proj(yaw)
	return p.angle() if p.length() > 0.02 else -PI / 2.0


## Aufprall: ein Teil des Schwungs prallt zurück, schwere Waffen drücken eher durch
func impact(strength: float = 1.0) -> void:
	if st.move in ["aim", "shoot", "strum"]:
		return
	var heavy := clampf((float(st.k) - 100.0) / 300.0, 0.0, 1.0)
	v *= lerpf(0.30, -0.22, heavy) * strength
	v += Vector3(0, 3.5 * strength, 0)
	if st.move == "thrust":
		axv = -abs(axv) * 0.4 - 40.0


func proj(yaw: float) -> Vector2:
	var s := to_screen(d, yaw)
	return Vector2(s.x, -s.y * CS + s.z * SN)


func tip2(yaw: float) -> Array:
	var p := proj(yaw)
	var l := maxf(p.length(), MIN_LEN)
	var u := p.normalized() if p.length() > 0.02 else Vector2.UP
	return [u * (l * reach + ax), u * (l * reach * 0.38 + ax)]


## Anzeige: Matrix Waffeneinheiten (quer, längs nach oben) -> Bildpunkte (y nach unten), Ursprung = Hand.
## Setzt auch front (vor/hinter dem Körper), bend und lum.
func matrix(d8: int, yaw: float, side: float, hand: Vector2, back: bool) -> Transform2D:
	var s := to_screen(d, yaw)
	var p := Vector2(s.x, -s.y * CS + s.z * SN)
	var l := maxf(p.length(), MIN_LEN)
	var a := p.angle() if p.length() > 0.02 else -PI / 2.0
	var off := ax
	if calm:
		# feine Raststufen: eine fast ruhige Waffe soll nicht an den Kanten flimmern
		if absf(wrapf(a - shown_a, -PI, PI)) > 0.055:
			shown_a = a
		a = shown_a
		l = maxf(MIN_LEN, roundf(l * reach) / reach)
		off = roundf(ax)
	else:
		shown_a = a
	var u := Vector2.from_angle(a)
	var depth := s.z * CS + s.y * SN
	front = not back and depth > (-0.20 if front else -0.06)
	var xax := Vector2(-u.y, u.x)
	# Schneide (im Bild links) zeigt dorthin, wohin geschlagen wird; von der Kante gesehen wird sie schmal
	var e := pose(Vector3(1.0, -0.20, -0.30), d8, side)
	e = (e - s * e.dot(s)).normalized()
	var ed := -xax.dot(Vector2(e.x, -e.y * CS + e.z * SN))
	if absf(ed) > 0.10 or roll == 0.0:
		roll = signf(ed)
	facing_cam = absf(ed)
	var wide := roll * lerpf(float(st.flat), 1.0, clampf(absf(ed), 0.0, 1.0))
	var fx: float = st.flex
	bend = clampf(-omega * fx, -1.1, 1.1) if fx > 0.0 else 0.0
	if st.move == "lash":
		bend += 0.75 * xax.y * clampf(1.0 - absf(omega) * 0.06, 0.0, 1.0)   # Schnur hängt nach unten
		bend = clampf(bend, -1.2, 1.2)
	elif fx > 0.0:
		bend = clampf(bend, -0.10, 0.10)
	bend *= roll
	lum = 0.97 + 0.09 * cos(2.0 * a + 0.9)
	return Transform2D(xax * wide * size, u * l * size, hand + u * off)
