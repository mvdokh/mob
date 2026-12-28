class_name Icons
## Small drawn symbols, so the screen needs fewer words. Each is centered on `at` and
## about 16 pixels tall.


static func person(on: CanvasItem, at: Vector2, color: Color) -> void:
	on.draw_circle(at + Vector2(0, -5), 3.5, color, true, -1, true)
	on.draw_colored_polygon(PackedVector2Array([at + Vector2(-3, 0), at + Vector2(3, 0), at + Vector2(5.5, 8), at + Vector2(-5.5, 8)]), color)


static func sack(on: CanvasItem, at: Vector2, color: Color) -> void:
	on.draw_circle(at + Vector2(0, 2.5), 6.0, color, true, -1, true)
	on.draw_colored_polygon(PackedVector2Array([at + Vector2(-4, -8), at + Vector2(4, -8), at + Vector2(1.5, -2), at + Vector2(-1.5, -2)]), color)


static func clock(on: CanvasItem, at: Vector2, color: Color) -> void:
	on.draw_arc(at, 7.0, 0, TAU, 24, color, 2.0, true)
	on.draw_polyline(PackedVector2Array([at + Vector2(0, -4), at, at + Vector2(3, 1.5)]), color, 2.0, true)


static func hammer(on: CanvasItem, at: Vector2, color: Color) -> void:
	on.draw_line(at + Vector2(-5, 7), at + Vector2(2, -2), color, 2.5, true)
	on.draw_line(at + Vector2(-2, -6), at + Vector2(6, 1), color, 5.0, true)


static func chevrons(on: CanvasItem, at: Vector2, color: Color) -> void:
	for x: float in [-5.0, 1.0]:
		on.draw_polyline(PackedVector2Array([at + Vector2(x, -5), at + Vector2(x + 4, 0), at + Vector2(x, 5)]), color, 2.0, true)


static func dots(on: CanvasItem, at: Vector2, color: Color) -> void:
	for x: float in [-6.0, 0.0, 6.0]:
		on.draw_circle(at + Vector2(x, 0), 2.0, color, true, -1, true)


static func cross(on: CanvasItem, at: Vector2, color: Color) -> void:
	on.draw_line(at + Vector2(-6, -6), at + Vector2(6, 6), color, 3.0, true)
	on.draw_line(at + Vector2(6, -6), at + Vector2(-6, 6), color, 3.0, true)


## White text with a dark edge, readable over anything. `at` is the left end of the baseline.
static func number(on: Control, at: Vector2, text: String, color := Color.WHITE, font_size := 20) -> void:
	var font := on.get_theme_default_font()
	on.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(0, 0, 0, 0.65))
	on.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


static func plus(on: CanvasItem, at: Vector2, color: Color) -> void:
	on.draw_line(at + Vector2(-4, 0), at + Vector2(4, 0), color, 2.5, true)
	on.draw_line(at + Vector2(0, -4), at + Vector2(0, 4), color, 2.5, true)


static func spear(on: CanvasItem, at: Vector2, color: Color) -> void:
	on.draw_line(at + Vector2(0, 10), at + Vector2(0, -4), color, 2.0, true)
	on.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -12), at + Vector2(4, -3), at + Vector2(-4, -3)]), color)


static func wheat(on: CanvasItem, at: Vector2, color: Color) -> void:
	on.draw_line(at + Vector2(0, 9), at + Vector2(0, -8), color, 2.0, true)
	for y: float in [-6.0, -1.0, 4.0]:
		on.draw_line(at + Vector2(0, y + 3), at + Vector2(-5, y - 2), color, 2.5, true)
		on.draw_line(at + Vector2(0, y + 3), at + Vector2(5, y - 2), color, 2.5, true)


static func axe(on: CanvasItem, at: Vector2, color: Color) -> void:
	on.draw_line(at + Vector2(-5, 8), at + Vector2(4, -7), color, 2.5, true)
	on.draw_colored_polygon(PackedVector2Array([at + Vector2(1, -8), at + Vector2(9, -3), at + Vector2(6, 3), at + Vector2(0, -2)]), color)


static func flag(on: CanvasItem, at: Vector2, color: Color) -> void:
	on.draw_line(at + Vector2(-5, 9), at + Vector2(-5, -9), color, 2.0, true)
	on.draw_colored_polygon(PackedVector2Array([at + Vector2(-5, -9), at + Vector2(7, -5), at + Vector2(-5, 0)]), color)


static func flame(on: CanvasItem, at: Vector2, color: Color) -> void:
	on.draw_colored_polygon(PackedVector2Array([
		at + Vector2(0, -11), at + Vector2(5, -3), at + Vector2(7, 3), at + Vector2(4, 9),
		at + Vector2(-4, 9), at + Vector2(-7, 3), at + Vector2(-4, -2), at + Vector2(-2, -4),
	]), color)


static func house(on: CanvasItem, at: Vector2, color: Color) -> void:
	on.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -9), at + Vector2(9, 0), at + Vector2(6, 0), at + Vector2(6, 8),
		at + Vector2(-6, 8), at + Vector2(-6, 0), at + Vector2(-9, 0)]), color)


static func bullet(on: CanvasItem, at: Vector2, color: Color) -> void:
	on.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -8), at + Vector2(3, -3), at + Vector2(3, 7), at + Vector2(-3, 7), at + Vector2(-3, -3)]), color)


static func bomb(on: CanvasItem, at: Vector2, color: Color) -> void:
	on.draw_circle(at + Vector2(-1, 2), 7.0, color, true, -1.0, true)
	on.draw_line(at + Vector2(3, -3), at + Vector2(6, -7), color, 2.5, true)
	on.draw_circle(at + Vector2(7, -8), 1.8, Color(Worker.ACCENT, color.a), true, -1.0, true)


## Anything you can hold or wear.
static func item(on: CanvasItem, kind: int, at: Vector2, color: Color) -> void:
	match kind:
		Items.Kind.SPEAR:
			spear(on, at + Vector2(0, 1), color)
		Items.Kind.AXE:
			axe(on, at, color)
		Items.Kind.PICKAXE:
			on.draw_line(at + Vector2(-6, 9), at + Vector2(3, -4), color, 2.5, true)
			on.draw_arc(at + Vector2(-3, 5), 13.0, -PI * 0.52, -PI * 0.08, 12, color, 3.0, true)
		Items.Kind.HAMMER:
			hammer(on, at, color)
		Items.Kind.BOW:
			on.draw_arc(at + Vector2(-5, 0), 10.0, -PI * 0.42, PI * 0.42, 14, color, 2.5, true)
			on.draw_line(at + Vector2(-2.5, -9.5), at + Vector2(-2.5, 9.5), color, 1.2, true)
			on.draw_line(at + Vector2(-8, 0), at + Vector2(9, 0), color, 1.8, true)
		Items.Kind.PISTOL:
			on.draw_rect(Rect2(at + Vector2(-8, -5), Vector2(17, 5)), color)
			on.draw_colored_polygon(PackedVector2Array([at + Vector2(-8, -1), at + Vector2(-2, -1), at + Vector2(-4, 9), at + Vector2(-10, 9)]), color)
		Items.Kind.RIFLE:
			on.draw_line(at + Vector2(-2, -1), at + Vector2(13, -5), color, 2.2, true)
			on.draw_colored_polygon(PackedVector2Array([at + Vector2(-13, 2), at + Vector2(0, -3), at + Vector2(1, 1), at + Vector2(-12, 8)]), color)
		Items.Kind.SHOTGUN:
			on.draw_line(at + Vector2(-2, -1), at + Vector2(11, -5), color, 5.0, true)
			on.draw_colored_polygon(PackedVector2Array([at + Vector2(-12, 2), at + Vector2(0, -4), at + Vector2(1, 2), at + Vector2(-11, 9)]), color)
		Items.Kind.BOOTS:
			on.draw_colored_polygon(PackedVector2Array([at + Vector2(-5, -8), at + Vector2(1, -8), at + Vector2(1, 1), at + Vector2(8, 4), at + Vector2(8, 8), at + Vector2(-5, 8)]), color)
		Items.Kind.SPYGLASS:
			on.draw_line(at + Vector2(-8, 6), at + Vector2(0, 0), color, 4.0, true)
			on.draw_line(at + Vector2(0, 0), at + Vector2(8, -6), color, 7.0, true)
		Items.Kind.SWORD:
			on.draw_line(at + Vector2(-5, 5), at + Vector2(9, -9), color, 3.0, true)
			on.draw_line(at + Vector2(-7, 1), at + Vector2(-1, 7), color, 2.5, true)
			on.draw_line(at + Vector2(-9, 9), at + Vector2(-5, 5), color, 2.0, true)
		Items.Kind.BOMBS:
			bomb(on, at, color)
		Items.Kind.LAUNCHER:
			on.draw_line(at + Vector2(-10, 4), at + Vector2(8, -5), color, 6.0, true)
			on.draw_line(at + Vector2(-2, 1), at + Vector2(0, 8), color, 2.5, true)
			on.draw_circle(at + Vector2(9, -5.5), 3.6, Color(Worker.ACCENT, color.a), true, -1.0, true)
		Items.Kind.JETPACK:
			for side: float in [-1.0, 1.0]:
				on.draw_line(at + Vector2(side * 4, -6), at + Vector2(side * 4, 4), color, 6.0, true)
				on.draw_line(at + Vector2(side * 4, 6), at + Vector2(side * 4, 10), Color(Worker.ACCENT, color.a), 2.5, true)
		Items.Kind.ARMOR:
			on.draw_colored_polygon(PackedVector2Array([at + Vector2(-8, -8), at + Vector2(-3, -5), at + Vector2(3, -5), at + Vector2(8, -8), at + Vector2(7, 1), at + Vector2(5, 9), at + Vector2(-5, 9), at + Vector2(-7, 1)]), color)
