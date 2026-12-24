class_name WeaponRig
extends RefCounted
## Waffe als eigener Körper in der Hand der 8-Richtungen-Figuren.
## Die Klinge ist ein räumlicher Richtungsvektor, der an einer gedämpften Feder hängt: Die Figur gibt
## nur vor, wohin die Waffe SOLL (Haltung, Ausholen, Hieb oder Stoß) – Gewicht, Trägheit, Ausschwingen
## und Rückprall ergeben sich aus der Rechnung. Für die Anzeige wird der Vektor schräg von oben
## projiziert, dadurch verkürzt sich die Klinge, wenn sie auf die Kamera zu oder von ihr weg zeigt.
##
## Haltungen sind [vorne, außen, oben] aus Sicht der Figur ("außen" = Seite der Waffenhand).

const SN := 0.5      # Blickwinkel, in dem die Figuren gezeichnet sind (30 Grad von oben)
const CS := 0.866
const CONTACT := 0.40   # Anteil der Angriffsdauer bis zum Aufprall
const WIDTH := 0.86      # Klingen etwas schlanker: die neuen Figuren sind zierlicher als die alten
const MIN_LEN := 0.58   # stärkste Verkürzung (darunter wäre die Waffe nicht mehr lesbar)

## k = Federhärte (leicht/flink = hoch), z = Dämpfung (<1 schwingt nach), lag = Trägheit beim Laufen,
## move = Hiebart, relax/guard = Haltung in Ruhe / im Kampf, size = Größe an den neuen Figuren
const STYLE := {
	"dagger": {"k": 420.0, "z": 0.80, "lag": 0.055, "move": "slash", "relax": Vector3(0.78, 0.25, -0.42), "guard": Vector3(0.75, 0.25, 0.45), "size": 0.95},
	"sword": {"k": 240.0, "z": 0.62, "lag": 0.080, "move": "slash", "relax": Vector3(0.70, 0.36, -0.48), "guard": Vector3(0.55, 0.40, 0.62), "size": 0.90},
	"mace": {"k": 190.0, "z": 0.55, "lag": 0.085, "move": "chop", "relax": Vector3(0.66, 0.36, -0.52), "guard": Vector3(0.40, 0.42, 0.75), "size": 0.90},
	"axe": {"k": 170.0, "z": 0.52, "lag": 0.090, "move": "chop", "relax": Vector3(0.66, 0.36, -0.46), "guard": Vector3(0.35, 0.45, 0.78), "size": 0.90},
	"2hsword": {"k": 125.0, "z": 0.55, "lag": 0.090, "move": "chop", "relax": Vector3(0.26, 0.38, 0.88), "guard": Vector3(0.42, 0.42, 0.72), "size": 0.92},
	"spear": {"k": 200.0, "z": 0.60, "lag": 0.050, "move": "thrust", "relax": Vector3(0.24, 0.18, 0.95), "guard": Vector3(0.66, 0.25, 0.52), "size": 0.95},
	"rod": {"k": 230.0, "z": 0.65, "lag": 0.055, "move": "chop", "relax": Vector3(0.10, 0.20, 1.0), "guard": Vector3(0.30, 0.25, 0.95), "size": 0.92},
}
const DEFAULT := {"k": 380.0, "z": 0.85, "lag": 0.015, "move": "slash", "relax": Vector3(0.15, 0.25, 1.0), "guard": Vector3(0.2, 0.25, 1.0), "size": 0.92}

## Hiebwege: [Anteil der Angriffsdauer, Haltung, Vorschub entlang der Waffe in Pixeln]
const PATHS := {
	"slash": [[0.0, Vector3(0.45, 0.55, 0.60), 0.0], [0.16, Vector3(-0.30, 0.75, 0.70), -1.0], [0.30, Vector3(-0.50, 0.70, 0.62), -1.0],
		[0.37, Vector3(0.45, 0.75, 0.40), 1.0], [0.42, Vector3(0.95, 0.10, 0.05), 2.0], [0.50, Vector3(0.55, -0.75, -0.30), 1.0], [0.72, Vector3(0.40, -0.75, -0.25), 0.0], [1.0, Vector3(0.60, 0.20, 0.25), 0.0]],
	"chop": [[0.0, Vector3(0.35, 0.40, 0.80), 0.0], [0.15, Vector3(-0.35, 0.30, 0.95), -1.0], [0.31, Vector3(-0.68, 0.22, 0.72), -2.0],
		[0.37, Vector3(0.30, 0.25, 0.95), 0.0], [0.42, Vector3(0.96, 0.10, 0.10), 2.0], [0.49, Vector3(0.80, -0.12, -0.55), 2.0], [0.75, Vector3(0.80, -0.10, -0.50), 1.0], [1.0, Vector3(0.62, 0.25, 0.20), 0.0]],
	"thrust": [[0.0, Vector3(0.80, 0.22, 0.35), 0.0], [0.18, Vector3(0.92, 0.18, 0.22), -9.0], [0.32, Vector3(0.95, 0.16, 0.16), -12.0],
		[0.41, Vector3(1.0, 0.04, 0.04), 13.0], [0.52, Vector3(1.0, 0.02, -0.02), 14.0], [0.78, Vector3(0.95, 0.12, 0.15), -2.0], [1.0, Vector3(0.80, 0.22, 0.35), 0.0]],
}

var st: Dictionary = DEFAULT
var reach := 40.0            # Griff bis Spitze in Pixeln
var d := Vector3(0, 1, 0)    # Klingenrichtung in der Welt (x, oben, z)
var v := Vector3.ZERO        # Änderung je Sekunde
var ax := 0.0                # Vorschub entlang der Waffe
var axv := 0.0
var alert := 0.0             # 1 = Kampfhaltung, sinkt nach dem letzten Hieb
var flip := 1.0
var front := true
var fresh := true
var time := 0.0
var trail: Array = []        # [Alter, Spitze, Klingenmitte] in Bildpixeln ab Fußpunkt
var last_vel := Vector2.ZERO
var soft := Vector2.ZERO     # geglättete Hand, nur für den Schweif


func setup(wtype: String, tip: float) -> void:
	st = STYLE.get(wtype, DEFAULT)
	reach = tip * float(st.size)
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
	while not trail.is_empty() and trail[0][0] > 0.10:
		trail.pop_front()
	var attacking := phase >= 0.0 and phase < 1.0
	alert = 1.0 if attacking else maxf(0.0, alert - delta / 3.5)
	var run := clampf(vel.length() / 150.0, 0.0, 1.6)
	var acc := vel - last_vel
	last_vel = vel
	if acc.length() > 600.0:
		acc = Vector2.ZERO       # Versetzen (Portal, Teleport) ist keine Beschleunigung
	# Anlaufen: die Waffe bleibt zurück. Stehenbleiben: sie schwingt nach vorne durch.
	v -= Vector3(acc.x, 0, acc.y) * float(st.lag) * (0.35 if attacking else 1.0)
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
			want = pose(stage(g[0], d8, side), d8, side)
			wax = g[1]
			# Der Arm führt: beim Ausholen und Zuschlagen kräftig, danach trägt das Eigengewicht den Schwung aus
			var tempo := clampf(0.34 / maxf(0.12, dur), 0.7, 2.4)
			var pull := 9.0 if p0 < 0.47 else 1.6
			k *= pull * tempo * tempo
			z = 0.80 if p0 < 0.47 else float(st.z)
		else:
			var s := smoothstep(0.0, 0.35, alert)
			var b: Vector3 = (st.relax as Vector3).lerp(st.guard, s)
			match kind:
				1:
					# Laufen: Waffe zieht nach hinten und pendelt im Schritt mit
					var ph := time * TAU / 0.62
					b += Vector3(-0.18 * run + sin(ph) * 0.22, 0.04, 0.04 + cos(ph * 2.0) * 0.12)
				4:
					b = Vector3(0.55, 0.60, 0.05) if st.move != "thrust" else st.relax
				6:
					# Im Sattel: Waffe über den Hals des Reittiers halten, sie wippt im Trab
					b = Vector3(0.30, 0.42, 0.85) if st.move != "thrust" else Vector3(0.34, 0.22, 0.90)
					b.z += sin(time * 11.0) * 0.16 * run
					b.x += cos(time * 11.0) * 0.10 * run
				5:
					b = Vector3(0.25, 0.10, 1.0) + Vector3(sin(time * 23.0), cos(time * 19.0), 0) * 0.03
				_:
					b += Vector3(0.0, 0.0, sin(time * 2.6) * 0.025)
			if b.z < 0.0:
				b.z += 0.30 * maxf(0.0, cos(d8 * PI / 4.0))   # auf die Kamera zu: Spitze nicht in den Boden
			want = pose(b, d8, side)
		want = to_world(want, yaw)
		if fresh:
			d = want
			v = Vector3.ZERO
			fresh = false
		# genau entgegengesetzt gäbe es keine Drehrichtung: über oben führen
		if d.dot(want) < -0.85:
			want = (want + Vector3(0, 0.8, 0)).normalized()
		var pullv := want - d * want.dot(d)
		var ang := d.angle_to(want)
		if pullv.length() > 0.0001:
			pullv = pullv.normalized() * ang
		v += (pullv * k - v * 2.0 * z * sqrt(k)) * h
		v -= d * v.dot(d)
		if v.length() > 95.0:
			v = v.normalized() * 95.0
		d = (d + v * h).normalized()
		var ka := 900.0 if attacking else 260.0
		axv += ((wax - ax) * ka * (4.0 if attacking else 1.0) - axv * 2.0 * 0.8 * sqrt(ka * (4.0 if attacking else 1.0))) * h
		ax += axv * h
		# Schweif nur während des eigentlichen Hiebs, dicht genug für eine glatte Kurve
		if attacking and phase > 0.34 and phase < 0.62 and (i % 2 == 0 or i == n - 1):
			var t := tip2(yaw)
			trail.append([(1.0 - float(i + 1) / n) * delta, soft + t[0], soft + t[1]])


## Aufprall: ein Teil des Schwungs prallt zurück, schwere Waffen drücken eher durch
func impact(strength: float = 1.0) -> void:
	var heavy := clampf((float(st.k) - 100.0) / 300.0, 0.0, 1.0)
	v *= lerpf(0.25, -0.30, heavy) * strength
	v += Vector3(0, 5.0 * strength, 0)
	if st.move == "thrust":
		axv = -abs(axv) * 0.5 - 60.0


func proj(yaw: float) -> Vector2:
	var s := to_screen(d, yaw)
	return Vector2(s.x, -s.y * CS + s.z * SN)


func tip2(yaw: float) -> Array:
	var p := proj(yaw)
	var l := maxf(p.length(), MIN_LEN)
	var u := p.normalized() if p.length() > 0.02 else Vector2.UP
	return [u * (l * reach + ax), u * (l * reach * 0.45 + ax)]


## Anzeige: 2D-Matrix (Bildpixel, y nach unten), Ursprung = Hand; setzt auch front/flip
func matrix(d8: int, yaw: float, side: float, hand: Vector2, back: bool) -> Transform2D:
	var s := to_screen(d, yaw)
	var p := Vector2(s.x, -s.y * CS + s.z * SN)
	var l := maxf(p.length(), MIN_LEN)
	var u := p.normalized() if p.length() > 0.02 else Vector2.UP
	var depth := s.z * CS + s.y * SN
	front = not back and depth > (-0.18 if front else -0.06)
	var xax := Vector2(-u.y, u.x)
	# Schneide (im Bild links) zeigt dorthin, wohin geschlagen wird
	var e := pose(Vector3(1.0, -0.25, -0.35), d8, side)
	e -= s * e.dot(s)
	var ed := xax.dot(Vector2(e.x, -e.y * CS + e.z * SN))
	if absf(ed) > 0.16:
		flip = -1.0 if ed > 0.0 else 1.0
	var sz: float = st.size
	return Transform2D(xax * flip * sz * WIDTH, -u * l * sz, hand + u * ax)
