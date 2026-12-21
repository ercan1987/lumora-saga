extends Node
## Grafik- und Spieleinstellungen (Desktop/Steam): Vollbild, VSync, FPS-Anzeige, Bildrate.
## Gespeichert in user://graphics.cfg – getrennt vom Spielstand.

const PATH := "user://graphics.cfg"

var fullscreen := false
var vsync := true
var show_fps := false
var fps_cap := 0          # 0 = unbegrenzt
var screen_shake := true
var quality := 2         # 0 Niedrig · 1 Mittel · 2 Hoch
var auto_quality := true  # bei niedriger Bildrate automatisch eine Stufe senken
const QUALITY_NAMES := ["Niedrig", "Mittel", "Hoch"]
signal quality_changed
var fps_label: Label


var font_ui: Font
var font_title: Font


func _ready() -> void:
	# Schriften: Nunito (rund, gut lesbar) für die Oberfläche, Cinzel für Titel – beide SIL OFL
	font_ui = load("res://assets/fonts/Nunito-Bold.ttf")
	font_title = load("res://assets/fonts/Cinzel-Bold.ttf")
	ThemeDB.fallback_font = font_ui
	_load()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quality="):
			quality = clampi(int(a.substr(10)), 0, 2)
	apply()


func is_release() -> bool:
	## Steam-Build: Cheats und Testwerkzeuge ausblenden (Feature-Tag im Export-Preset)
	return OS.has_feature("steam_release")


func desktop() -> bool:
	return not OS.has_feature("web") and not OS.has_feature("mobile")


func apply() -> void:
	if desktop():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = fps_cap
	_fps_overlay()
	quality_changed.emit()


func set_value(k: String, v) -> void:
	set(k, v)
	apply()
	_save()


func toggle_fullscreen() -> void:
	set_value("fullscreen", not fullscreen)


func _unhandled_input(ev: InputEvent) -> void:
	# Alt+Enter / F11 wie in jedem PC-Spiel
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_F11 or (ev.keycode == KEY_ENTER and ev.alt_pressed):
			toggle_fullscreen()
			get_viewport().set_input_as_handled()


func _fps_overlay() -> void:
	if show_fps and fps_label == null:
		var cl := CanvasLayer.new()
		cl.layer = 100
		add_child(cl)
		fps_label = Label.new()
		fps_label.position = Vector2(6, 4)
		fps_label.add_theme_color_override("font_color", Color(0.7, 1, 0.7))
		fps_label.add_theme_color_override("font_outline_color", Color.BLACK)
		fps_label.add_theme_constant_override("outline_size", 4)
		cl.add_child(fps_label)
	if fps_label:
		fps_label.visible = show_fps


func _process(_d: float) -> void:
	if fps_label and fps_label.visible:
		fps_label.text = "%d FPS" % Engine.get_frames_per_second()


func _load() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		return
	fullscreen = c.get_value("display", "fullscreen", fullscreen)
	vsync = c.get_value("display", "vsync", vsync)
	show_fps = c.get_value("display", "show_fps", show_fps)
	fps_cap = c.get_value("display", "fps_cap", fps_cap)
	screen_shake = c.get_value("game", "screen_shake", screen_shake)
	quality = clampi(int(c.get_value("display", "quality", quality)), 0, 2)
	auto_quality = c.get_value("display", "auto_quality", auto_quality)


func _save() -> void:
	var c := ConfigFile.new()
	c.set_value("display", "fullscreen", fullscreen)
	c.set_value("display", "vsync", vsync)
	c.set_value("display", "show_fps", show_fps)
	c.set_value("display", "fps_cap", fps_cap)
	c.set_value("game", "screen_shake", screen_shake)
	c.set_value("display", "quality", quality)
	c.set_value("display", "auto_quality", auto_quality)
	c.save(PATH)
