class_name Actor
extends Node2D
## Gemeinsame Basis für alles, was sich über das Kachelraster bewegt.

const T := 32
var world  # world.gd
var path: Array[Vector2] = []
var speed = 150.0
var facing = 0  # 0 runter, 1 links, 2 hoch, 3 rechts
var heading := Vector2(0, 1)  # genaue Blickrichtung in der Welt (für Figuren mit 8 Richtungen)
var moving = false
var anim_t = 0.0


func tile() -> Vector2i:
	return Vector2i(int(position.x / T), int(position.y / T))


static func tile_center(t: Vector2i) -> Vector2:
	return Vector2(t.x * T + T / 2.0, t.y * T + T / 2.0)


func go_to(target: Vector2) -> bool:
	var p: Array[Vector2] = world.find_path(position, target)
	if p.is_empty():
		path.clear()
		return false
	path = world.smooth_path(position, p)
	return true


func stop() -> void:
	path.clear()
	moving = false


func face_towards(p: Vector2) -> void:
	var d = p - position
	if d.length() < 0.5:
		return
	heading = d.normalized()
	var h: int = 3 if d.x > 0 else 1
	var v: int = 0 if d.y > 0 else 2
	# Auf schrägen Wegen nicht zwischen Seiten- und Rückenansicht flackern:
	# erst wechseln, wenn die andere Achse deutlich überwiegt
	if abs(d.x) > abs(d.y) * 1.3:
		facing = h
	elif abs(d.y) > abs(d.x) * 1.3:
		facing = v
	elif facing != h and facing != v:
		facing = h if abs(d.x) >= abs(d.y) else v


func step_path(delta: float, spd: float) -> void:
	moving = false
	if path.is_empty():
		return
	var tgt: Vector2 = path[0]
	var d = tgt - position
	var dist = d.length()
	var mv = spd * delta
	face_towards(tgt)
	if dist <= mv:
		position = tgt
		path.remove_at(0)
	else:
		position += d / dist * mv
	moving = true


func dist_tiles(other: Node2D) -> float:
	var a = tile()
	var b = Vector2i(int(other.position.x / T), int(other.position.y / T))
	return max(abs(a.x - b.x), abs(a.y - b.y))
