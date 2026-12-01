extends Control

const UI := preload("res://scripts/stage_ui.gd")
const TABLE_ART := preload("res://assets/carnival_table.png")
const GAME_SCENE := "res://main.tscn"
const DUEL_ONLY_SCENE := "res://duel_only.tscn"
const RULES := """Share a keyboard and swap roles each round. Play three rounds.

SHUFFLE  ·  Left Shift or A: left pair. Right Shift or L: right pair.
Space: outer cups. You have 10 seconds from your first swap.

FIND  ·  Click a cup within 5 seconds. Only one holds a live round.

DUEL  ·  Your live rounds go into six chambers. Duds fill the rest.
Press Space on your turn. Live rounds fire 80% of the time; duds 20%.
First shot wins. If all rounds misfire, it's a draw."""

var start_button: Button
var duel_only_button: Button
var back_button: Button
var menu_group: Control
var detail_group: Control
var detail_title: Label
var rules_body: Label
var fullscreen_button: Button
var sound_button: Button
var starting := false

func _ready() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = UI.BACK
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UI.glow(self, Rect2(0, 120, 1120, 590), 0)
	var table := TextureRect.new()
	table.texture = TABLE_ART
	table.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	table.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	table.position = Vector2(88, 505)
	table.size = Vector2(944, 364)
	table.modulate = Color("a56b55")
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(table)

	menu_group = Control.new()
	add_child(menu_group)
	var title := make_label(menu_group, "DEADSHIFT", Rect2(100, 96, 920, 130), 102, UI.IVORY)
	UI.sign(title, 5)
	UI.rule(menu_group, Vector2(446, 248), 102, UI.GOLD)
	UI.rule(menu_group, Vector2(572, 248), 102, UI.GOLD)
	make_label(menu_group, "◆", Rect2(548, 236, 24, 24), 15, UI.GOLD)

	start_button = make_button(menu_group, "PLAY", Rect2(298, 292, 253, 60), start_game, true)
	duel_only_button = make_button(menu_group, "DUEL ONLY", Rect2(569, 292, 253, 60), start_game.bind(DUEL_ONLY_SCENE))
	make_button(menu_group, "HOW TO PLAY", Rect2(401, 365, 318, 54), show_rules)
	make_button(menu_group, "SETTINGS", Rect2(401, 432, 318, 54), show_settings)
	make_label(menu_group, "2 PLAYERS  ·  SHARED KEYBOARD", Rect2(350, 496, 420, 32), 17, UI.MUTED)

	detail_group = Control.new()
	add_child(detail_group)
	var panel := Panel.new()
	panel.position = Vector2(218, 82)
	panel.size = Vector2(684, 480)
	panel.add_theme_stylebox_override("panel", UI.plate(UI.INK, UI.RULE))
	detail_group.add_child(panel)
	detail_title = make_label(panel, "", Rect2(42, 28, 600, 52), 36, UI.GOLD)
	UI.sign(detail_title)
	rules_body = make_label(panel, RULES, Rect2(48, 102, 588, 274), 21, UI.IVORY)
	rules_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	rules_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	rules_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fullscreen_button = make_button(panel, "", Rect2(182, 145, 320, 60), toggle_fullscreen)
	sound_button = make_button(panel, "", Rect2(182, 220, 320, 60), toggle_sound)
	back_button = make_button(panel, "BACK", Rect2(221, 393, 242, 52), show_menu)
	detail_group.hide()
	start_button.grab_focus()

func make_label(parent: Control, caption: String, rect: Rect2, font_size: int, color: Color) -> Label:
	var label := UI.label(parent, caption, rect, font_size, Color.WHITE,
		HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER)
	label.add_theme_color_override("font_color", color)
	return label

func make_button(parent: Control, caption: String, rect: Rect2, action: Callable, primary := false) -> Button:
	return UI.button(parent, caption, rect, func():
		GameAudio.play("tap")
		action.call(), primary, true, 24)

func start_game(scene_path: String = GAME_SCENE) -> void:
	if starting:
		return
	starting = true
	var result := get_tree().change_scene_to_file(scene_path)
	if result != OK:
		starting = false
		push_error("Could not open the game scene (error %d)." % result)

func show_menu() -> void:
	detail_group.hide()
	menu_group.show()
	start_button.grab_focus()

func show_rules() -> void:
	detail_title.text = "HOW TO PLAY"
	rules_body.show()
	fullscreen_button.hide()
	sound_button.hide()
	menu_group.hide()
	detail_group.show()
	back_button.grab_focus()

func show_settings() -> void:
	detail_title.text = "SETTINGS"
	rules_body.hide()
	fullscreen_button.show()
	sound_button.show()
	update_sound_button()
	fullscreen_button.text = "FULLSCREEN  /  ON" if get_window().mode == Window.MODE_FULLSCREEN else "FULLSCREEN  /  OFF"
	menu_group.hide()
	detail_group.show()
	fullscreen_button.grab_focus()

func toggle_fullscreen() -> void:
	var window := get_window()
	window.mode = Window.MODE_WINDOWED if window.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
	show_settings()

func toggle_sound() -> void:
	GameAudio.toggle_mute()
	update_sound_button()
	if not GameAudio.muted:
		GameAudio.play("tap")

func update_sound_button() -> void:
	sound_button.text = "SOUND  /  OFF" if GameAudio.muted else "SOUND  /  ON"
