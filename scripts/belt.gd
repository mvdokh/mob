class_name Belt
extends Control
## Bottom right: what you own and the key for each. The one in your hands is lit up, with
## your bullets next to it if it's a gun.

const BOX := 42.0
const GAP := 6.0
const DIM := Color(1, 1, 1, 0.55)

var player: Player


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	var held := player.owned.filter(Items.is_held)
	var x := size.x
	var y := size.y - BOX
	for i in range(held.size() - 1, -1, -1):
		var item: int = held[i]
		x -= BOX
		var is_out := item == player.tool
		draw_rect(Rect2(x, y, BOX, BOX), Color(0.08, 0.08, 0.09, 0.6))
		if is_out:
			draw_rect(Rect2(x + 1, y + 1, BOX - 2, BOX - 2), Worker.ACCENT, false, 2.0)
		Icons.item(self, item, Vector2(x + BOX / 2.0, y + 24), Color.WHITE if is_out else DIM)
		draw_string(font, Vector2(x + 4, y + 13), OS.get_keycode_string(Items.KEYS[Items.HANDS.find(item)]).replace("Minus", "-"), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Worker.ACCENT if is_out else DIM)
		x -= GAP
	if player.has_gun():
		var count := str(player.bullets)
		var width := font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var color := Color.WHITE if player.bullets > 0 else Guide.HOT
		x -= width + 4.0
		Icons.number(self, Vector2(x, y + 29), count, color, 22)
		Icons.bullet(self, Vector2(x - 11, y + 21), color)
		x -= 28.0
	if player.owned.any(Items.uses_bombs):
		var count := str(player.bombs)
		var width := font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var color := Color.WHITE if player.bombs > 0 else Guide.HOT
		x -= width + 4.0
		Icons.number(self, Vector2(x, y + 29), count, color, 22)
		Icons.bomb(self, Vector2(x - 12, y + 21), color)
		x -= 32.0
	for item: int in [Items.Kind.SPYGLASS, Items.Kind.BOOTS, Items.Kind.ARMOR, Items.Kind.JETPACK]:
		if item in player.owned:
			Icons.item(self, item, Vector2(x - 14, y + 22), Color.WHITE if item == Items.Kind.JETPACK and player.flying else DIM)
			x -= 34.0
