extends RefCounted

const DISPLAY_FONT := preload("res://assets/fonts/Rye-Regular.ttf")
const TEXT_FONT := preload("res://assets/fonts/BarlowCondensed-Medium.ttf")
const EMPHASIS_FONT := preload("res://assets/fonts/BarlowCondensed-SemiBold.ttf")

const BACK := Color("1b1014")
const INK := Color("24161a")
const IVORY := Color("f2e3c9")
const MUTED := Color("c3a994")
const GOLD := Color("e2b575")
const RULE := Color("705043")
const RED := Color("f18d80")

static func plate(fill: Color, border: Color, radius := 4) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 13
	box.content_margin_right = 13
	return box

static func dress_button(button: Button, primary := false) -> void:
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["font_color", "font_hover_color", "font_hover_pressed_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, INK if primary else IVORY)
	button.add_theme_color_override("font_disabled_color", Color("a58c7a"))
	button.add_theme_stylebox_override("normal", plate(GOLD if primary else Color("29191e"), RULE))
	button.add_theme_stylebox_override("hover", plate(Color("f7ce8b") if primary else Color("4c2b2e"), GOLD))
	button.add_theme_stylebox_override("pressed", plate(Color("ca9056") if primary else Color("342127"), GOLD))
	button.add_theme_stylebox_override("disabled", plate(Color("21161a"), Color("503a35")))
	button.add_theme_stylebox_override("focus", plate(Color.TRANSPARENT, IVORY))

static func label(parent: Node, caption: String, rect: Rect2, font_size: int, color: Color,
		horizontal := HORIZONTAL_ALIGNMENT_LEFT, vertical := VERTICAL_ALIGNMENT_TOP) -> Label:
	var node := Label.new()
	node.position = rect.position
	node.size = rect.size
	node.horizontal_alignment = horizontal
	node.vertical_alignment = vertical
	node.text = caption
	emphasize(node, TEXT_FONT)
	node.add_theme_font_size_override("font_size", font_size)
	node.modulate = color
	parent.add_child(node)
	return node

static func emphasize(label: Label, font: Font = EMPHASIS_FONT) -> void:
	label.add_theme_font_override("font", font)

static func sign(label: Label, depth: int = 2) -> void:
	emphasize(label, DISPLAY_FONT)
	label.add_theme_color_override("font_shadow_color", Color("7e302c"))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", depth)

static func button(parent: Node, caption: String, rect: Rect2, action: Callable,
		primary := false, keyboard_focus := false, font_size := 19) -> Button:
	var node := Button.new()
	node.text = caption
	node.position = rect.position
	node.size = rect.size
	if not keyboard_focus:
		node.focus_mode = Control.FOCUS_NONE
	dress_button(node, primary)
	node.add_theme_font_override("font", EMPHASIS_FONT)
	node.add_theme_font_size_override("font_size", font_size)
	node.pressed.connect(action)
	parent.add_child(node)
	return node

static func rule(parent: Node, at: Vector2, width: float, color := RULE) -> void:
	var line := ColorRect.new()
	line.color = color
	line.position = at
	line.size = Vector2(width, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)

static func glow(parent: Node, rect: Rect2, depth := -2) -> void:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("4c2224"), Color("1b1014")])
	var light := GradientTexture2D.new()
	light.gradient = gradient
	light.fill = GradientTexture2D.FILL_RADIAL
	light.fill_from = Vector2(0.5, 0.5)
	light.fill_to = Vector2(1, 0.5)
	light.width = 512
	light.height = 256
	var wash := TextureRect.new()
	wash.texture = light
	wash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wash.position = rect.position
	wash.size = rect.size
	wash.z_index = depth
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(wash)

static func make_round_token(parent: Node) -> Node2D:
	var token := Node2D.new()
	parent.add_child(token)
	token.hide()
	# A small brass game token, seated on the felt beneath the cup.
	for band in [
		[PackedVector2Array([Vector2(-27, -6), Vector2(-27, 6), Vector2(12, 6), Vector2(27, 0), Vector2(12, -6)]), Color("c38943")],
		[PackedVector2Array([Vector2(-27, -6), Vector2(-27, -1), Vector2(21, -1), Vector2(12, -6)]), Color("ffe2a6")],
		[PackedVector2Array([Vector2(-21, -6), Vector2(-21, 6), Vector2(-17, 6), Vector2(-17, -6)]), Color("825126")],
	]:
		var part := Polygon2D.new()
		part.polygon = band[0]
		part.color = band[1]
		token.add_child(part)
	return token

static func make_dud_token(parent: Node) -> Node2D:
	var token := Node2D.new()
	parent.add_child(token)
	token.hide()
	var shell := Polygon2D.new()
	shell.polygon = PackedVector2Array([
		Vector2(-22, -7), Vector2(16, -7), Vector2(23, -4), Vector2(23, 4),
		Vector2(16, 7), Vector2(-22, 7)
	])
	shell.color = Color("aab2b4")
	token.add_child(shell)
	var stamp := Polygon2D.new()
	stamp.polygon = PackedVector2Array([Vector2(-9, 0), Vector2(0, -8), Vector2(9, 0), Vector2(0, 8)])
	stamp.color = Color("642c34")
	token.add_child(stamp)
	for direction in [-1, 1]:
		var cross := Line2D.new()
		cross.points = PackedVector2Array([Vector2(-3.5, -3.5 * direction), Vector2(3.5, 3.5 * direction)])
		cross.width = 2.4
		cross.default_color = Color("fae4d0")
		token.add_child(cross)
	return token
