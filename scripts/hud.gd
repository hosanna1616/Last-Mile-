class_name Hud
extends CanvasLayer
## Premium glass HUD: title / loadout panel, resource pill bar, chapter cards,
## route tracker, speed chip, prompts, death screen and the "Build House" panel.

signal start_requested
signal loadout_changed(what: String)       # "env", "chapter" (reload) / "weather", "outfit", "partner" (live)
signal build_requested

const GOLD := Color(0.96, 0.76, 0.24)
const TEAL := Color(0.16, 0.86, 0.84)
const GLASS := Color(0.04, 0.055, 0.09, 0.84)

var p1: Player
var world: WorldBuilder

var _dm: DeliveryManager
var _root: Control
var _theme_font: SystemFont
var _top_bar: PanelContainer
var _score_lbl: Label
var _time_lbl: Label
var _try_lbl: Label
var _crate_lbl: Label
var _chapter_chip: PanelContainer
var _chapter_lbl: Label
var _objective: Label
var _prompt: Label
var _prompt_panel: PanelContainer
var _toast: Label
var _help: Label
var _speed_panel: PanelContainer
var _speed_lbl: Label
var _status_panel: PanelContainer
var _stamina: ProgressBar
var _crate_bar: ProgressBar
var _partner_lbl: Label
var _route: RouteBar
var _card_box: VBoxContainer
var _card_a: Label
var _card_b: Label
var _card_c: Label
var _death: Control
var _death_title: Label
var _death_cause: Label
var _death_sub: Label
var _panel: PanelContainer
var _title: Label
var _tagline: Label
var _body: Label
var _rows := {}
var _loadout_box: VBoxContainer
var _btn_start: Button
var _build_panel: Control
var _build_btn: Button
var _boost_lbl: Label
var _mini: MiniMap
var _bigmap: MiniMap
var _pause_panel: Control
var _invite_panel: PanelContainer
var _invite_lbl: Label
var _invite_edit: LineEdit
var _last_state := -1
var _shown_ms := 0
var _toast_tween: Tween
var _card_tween: Tween


# ---------------------------------------------------------------- inner UI ----
class HudIcon extends Control:
	var kind := "coin"
	var col := Color(0.96, 0.76, 0.24)

	func _init(k: String = "coin", c: Color = Color(0.96, 0.76, 0.24), px: float = 26.0) -> void:
		kind = k
		col = c
		custom_minimum_size = Vector2(px, px)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.46
		match kind:
			"coin":
				draw_circle(c, r, col.darkened(0.25))
				draw_circle(c, r * 0.86, col)
				draw_arc(c, r * 0.6, 0.0, TAU, 24, col.darkened(0.3), 1.6)
				draw_arc(c, r * 0.9, 3.6, 5.2, 10, Color(1, 1, 1, 0.7), 1.6)
			"clock":
				draw_circle(c, r, Color(0.12, 0.16, 0.22))
				draw_arc(c, r, 0.0, TAU, 28, col, 2.2)
				draw_line(c, c + Vector2(0, -r * 0.62), col, 2.0)
				draw_line(c, c + Vector2(r * 0.45, r * 0.15), col, 2.0)
			"skull":
				draw_circle(c + Vector2(0, -r * 0.1), r * 0.8, col)
				draw_rect(Rect2(c.x - r * 0.4, c.y + r * 0.35, r * 0.8, r * 0.55), col)
				draw_circle(c + Vector2(-r * 0.32, -r * 0.1), r * 0.2, Color(0.05, 0.05, 0.08))
				draw_circle(c + Vector2(r * 0.32, -r * 0.1), r * 0.2, Color(0.05, 0.05, 0.08))
			"crate":
				draw_rect(Rect2(c.x - r, c.y - r * 0.7, r * 2.0, r * 1.4), col.darkened(0.2))
				draw_rect(Rect2(c.x - r, c.y - r * 0.7, r * 2.0, r * 1.4), col, false, 2.0)
				draw_line(Vector2(c.x - r, c.y), Vector2(c.x + r, c.y), col, 1.6)
				draw_line(Vector2(c.x, c.y - r * 0.7), Vector2(c.x, c.y + r * 0.7), col, 1.6)
			"wood":
				draw_rect(Rect2(c.x - r, c.y - r * 0.35, r * 2.0, r * 0.7), Color(0.72, 0.45, 0.2))
				draw_circle(Vector2(c.x + r, c.y), r * 0.35, Color(0.9, 0.7, 0.4))
			"stone":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r, r * 0.5), c + Vector2(-r * 0.5, -r * 0.6), c + Vector2(r * 0.6, -r * 0.5), c + Vector2(r, r * 0.5)]), Color(0.72, 0.74, 0.78))
			"metal":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r, r * 0.4), c + Vector2(-r * 0.6, -r * 0.5), c + Vector2(r, -r * 0.3), c + Vector2(r * 0.6, r * 0.6)]), Color(0.55, 0.7, 0.85))
			"crystal":
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.7, -r * 0.1), c + Vector2(0, r), c + Vector2(-r * 0.7, -r * 0.1)]), Color(0.25, 0.75, 1.0))
			"house":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r, 0), c + Vector2(0, -r), c + Vector2(r, 0)]), col)
				draw_rect(Rect2(c.x - r * 0.7, c.y, r * 1.4, r * 0.9), col)
				draw_rect(Rect2(c.x - r * 0.18, c.y + r * 0.3, r * 0.36, r * 0.6), Color(0.1, 0.1, 0.14))
			"hammer":
				draw_line(c + Vector2(-r * 0.7, r * 0.8), c + Vector2(r * 0.3, -r * 0.3), Color(0.35, 0.2, 0.1), 3.2)
				draw_rect(Rect2(c.x - r * 0.1, c.y - r * 0.95, r * 1.0, r * 0.5), Color(0.15, 0.15, 0.18))
			"lock":
				draw_rect(Rect2(c.x - r * 0.55, c.y - r * 0.1, r * 1.1, r * 0.85), col)
				draw_arc(c + Vector2(0, -r * 0.1), r * 0.4, PI, TAU, 12, col, 2.4)


class RouteBar extends Control:
	var hud_world: WorldBuilder
	var crate: Node3D
	const NAMES := ["DEPOT", "CITY", "METRO", "SUBURBS", "CANYON", "CLIMB", "HOME"]

	func _init() -> void:
		custom_minimum_size = Vector2(620, 44)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		var y := 26.0
		var x0 := 14.0
		var w := size.x - 28.0
		draw_rect(Rect2(x0 - 6, 8, w + 12, 32), Color(0.03, 0.045, 0.07, 0.72))
		draw_line(Vector2(x0, y), Vector2(x0 + w, y), Color(1, 1, 1, 0.18), 4.0)
		var marks := [0.0, WorldBuilder.route_progress(Vector3(30, 0, 0)), WorldBuilder.route_progress(Vector3(250, 0, 0)),
			WorldBuilder.route_progress(Vector3(450, 0, 0)), WorldBuilder.route_progress(Vector3(600, 0, 0)),
			WorldBuilder.route_progress(Vector3(822, 0, 0)), 0.975]
		for i in marks.size():
			var mx: float = x0 + w * float(marks[i])
			draw_line(Vector2(mx, y - 6), Vector2(mx, y + 6), Color(1, 1, 1, 0.35), 2.0)
			var nxt: float = float(marks[i + 1]) if i + 1 < marks.size() else 1.0
			var lx: float = x0 + w * (float(marks[i]) + nxt) * 0.5
			var tw := font.get_string_size(NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(font, Vector2(lx - tw * 0.5, 17), NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.55))
		var prog := 0.0
		var pl := get_tree().get_nodes_in_group("players")
		for n in pl:
			prog = maxf(prog, WorldBuilder.route_progress((n as Node3D).global_position))
		draw_line(Vector2(x0, y), Vector2(x0 + w * prog, y), Color(0.16, 0.86, 0.84), 4.0)
		for n in pl:
			var p := n as Player
			var px: float = x0 + w * WorldBuilder.route_progress(p.global_position)
			var col := Color(0.3, 0.95, 1.0) if p.player_id == 1 else Color(1.0, 0.7, 0.85)
			if p.downed or p.dead:
				col = Color(1.0, 0.25, 0.2)
			draw_circle(Vector2(px, y), 6.0, Color(0, 0, 0, 0.6))
			draw_circle(Vector2(px, y), 4.5, col)
		if crate != null and is_instance_valid(crate):
			var cx: float = x0 + w * WorldBuilder.route_progress(crate.global_position)
			draw_rect(Rect2(cx - 4, y + 4, 8, 6), Color(0.96, 0.76, 0.24))
		draw_colored_polygon(PackedVector2Array([Vector2(x0 + w, y - 8), Vector2(x0 + w + 9, y - 3), Vector2(x0 + w, y + 2)]), Color(0.96, 0.76, 0.24))
		draw_line(Vector2(x0 + w, y - 8), Vector2(x0 + w, y + 10), Color(0.96, 0.76, 0.24), 2.0)


class MiniMap extends Control:
	## Rotating local map (up = the way the camera looks) or, when `big`, the whole route.
	var big := false
	var dest := Vector3.ZERO
	const PATH := [Vector2(-30, 8), Vector2(40, 5), Vector2(250, 5), Vector2(300, 5), Vector2(400, 5), Vector2(450, 0), Vector2(600, 0),
		Vector2(608, 4), Vector2(620, 0), Vector2(800, 0), Vector2(812, 4), Vector2(830, 6), Vector2(840, 0), Vector2(900, 0),
		Vector2(908, -11), Vector2(900, -22), Vector2(840, -22), Vector2(832, -33), Vector2(840, -44), Vector2(900, -44), Vector2(928, -50)]
	const PROFILE := [Vector2(-60, 0), Vector2(250, 0), Vector2(300, -10), Vector2(400, -10), Vector2(450, 0), Vector2(610, 0), Vector2(620, -3),
		Vector2(800, -3), Vector2(812, 0), Vector2(840, 0), Vector2(900, 18), Vector2(908, 18), Vector2(840, 36), Vector2(832, 36), Vector2(900, 54), Vector2(990, 54)]
	const REGIONS := [[-60.0, 30.0, "DEPOT", Color(0.55, 0.55, 0.6)], [30.0, 250.0, "CITY", Color(0.35, 0.5, 0.75)], [250.0, 450.0, "METRO", Color(0.7, 0.4, 0.3)],
		[450.0, 610.0, "SUBURBS", Color(0.4, 0.7, 0.4)], [610.0, 815.0, "CANYON", Color(0.85, 0.5, 0.25)], [815.0, 1000.0, "MOUNTAIN", Color(0.6, 0.6, 0.65)]]

	func _init(is_big: bool = false) -> void:
		big = is_big
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(1180, 400) if big else Vector2(176, 176)

	func _process(_d: float) -> void:
		if is_visible_in_tree():
			queue_redraw()

	func _entities() -> Array:
		var out := []
		for n in get_tree().get_nodes_in_group("players"):
			var pl := n as Player
			var col := Color(0.3, 0.95, 1.0) if pl.player_id == 1 else Color(1.0, 0.7, 0.85)
			if pl.downed or pl.dead:
				col = Color(1, 0.25, 0.2)
			out.append([pl.global_position, col, 4.5, "p"])
		for n in get_tree().get_nodes_in_group("vehicles"):
			out.append([(n as Node3D).global_position, Color(1, 1, 1), 3.5, "v"])
		for n in get_tree().get_nodes_in_group("boxes"):
			out.append([(n as Node3D).global_position, Color(0.96, 0.76, 0.24), 4.0, "b"])
		for n in get_tree().get_nodes_in_group("hostiles"):
			if (n as Node3D).global_position.distance_to(dest) > 0.0:
				out.append([(n as Node3D).global_position, Color(1.0, 0.3, 0.25), 2.6, "h"])
		return out

	func _draw() -> void:
		if big:
			_draw_big()
		else:
			_draw_local()

	func _w2m(p: Vector3, c: Vector3, sc: float, yaw: float, centre: Vector2) -> Vector2:
		return centre + Vector2(p.x - c.x, p.z - c.z).rotated(yaw) * sc

	func _draw_local() -> void:
		var font := ThemeDB.fallback_font
		var r := size.x * 0.5
		var centre := size * 0.5
		var pl: Player = null
		for n in get_tree().get_nodes_in_group("players"):
			if (n as Player).player_id == 1:
				pl = n as Player
		if pl == null:
			return
		var c := pl.global_position
		var sc := 1.15
		var yaw := Player.cam_yaw
		draw_circle(centre, r, Color(0.04, 0.06, 0.09, 0.82))
		# region tint under the player
		for reg in REGIONS:
			if c.x >= reg[0] and c.x < reg[1]:
				draw_circle(centre, r - 3.0, Color(reg[3].r, reg[3].g, reg[3].b, 0.14))
		# river band
		var rv := PackedVector2Array([_w2m(Vector3(618, 0, -15), c, sc, yaw, centre), _w2m(Vector3(800, 0, -15), c, sc, yaw, centre), _w2m(Vector3(800, 0, 15), c, sc, yaw, centre), _w2m(Vector3(618, 0, 15), c, sc, yaw, centre)])
		draw_colored_polygon(rv, Color(0.15, 0.5, 0.75, 0.55))
		# route
		for i in PATH.size() - 1:
			var a := _w2m(Vector3(PATH[i].x, 0, PATH[i].y), c, sc, yaw, centre)
			var b := _w2m(Vector3(PATH[i + 1].x, 0, PATH[i + 1].y), c, sc, yaw, centre)
			draw_line(a, b, Color(0.1, 0.1, 0.12, 0.9), 11.0)
			draw_line(a, b, Color(0.85, 0.85, 0.9, 0.9), 7.0)
			draw_line(a, b, Color(0.3, 0.32, 0.38), 5.0)
		for e in _entities():
			var q := _w2m(e[0], c, sc, yaw, centre)
			if q.distance_to(centre) > r - 6.0:
				continue
			if e[3] == "p" or e[3] == "b":
				draw_circle(q, e[2] + 1.5, Color(0, 0, 0, 0.7))
			draw_circle(q, e[2], e[1])
		# destination marker / arrow
		var dq := _w2m(dest, c, sc, yaw, centre)
		var off := dq - centre
		if off.length() > r - 14.0:
			var dir := off.normalized()
			var tip := centre + dir * (r - 8.0)
			var perp := Vector2(-dir.y, dir.x)
			draw_colored_polygon(PackedVector2Array([tip, tip - dir * 14.0 + perp * 8.0, tip - dir * 14.0 - perp * 8.0]), Color(0.3, 1.0, 0.5))
		else:
			draw_circle(dq, 7.0, Color(0.3, 1.0, 0.5, 0.35))
			draw_arc(dq, 7.0, 0.0, TAU, 16, Color(0.3, 1.0, 0.5), 2.0)
			draw_circle(dq, 2.5, Color(0.3, 1.0, 0.5))
		# player direction wedge
		draw_colored_polygon(PackedVector2Array([centre + Vector2(0, -9), centre + Vector2(-5, 5), centre + Vector2(5, 5)]), Color(1, 1, 1, 0.9))
		draw_arc(centre, r, 0.0, TAU, 48, Color(0.96, 0.76, 0.24, 0.85), 3.0)
		var dist := int(Vector2(dest.x - c.x, dest.z - c.z).length())
		var txt := "DROP ZONE  %d m" % dist
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_rect(Rect2(centre.x - tw * 0.5 - 6, size.y - 20, tw + 12, 18), Color(0, 0, 0, 0.65))
		draw_string(font, Vector2(centre.x - tw * 0.5, size.y - 6), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.4, 1.0, 0.6))

	func _draw_big() -> void:
		var font := ThemeDB.fallback_font
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.05, 0.08, 0.94))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.96, 0.76, 0.24, 0.6), false, 2.0)
		draw_string(font, Vector2(20, 30), "ROUTE MAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
		draw_string(font, Vector2(20, 52), "Deliver the Eco-House kit to the green pad on the summit.   [H] close", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.65))
		var x0 := 40.0
		var wpx := size.x - 80.0
		var sc := wpx / 1070.0
		var mx := func(x: float) -> float: return x0 + (x + 70.0) * sc
		# top-down strip (z)
		var top := 70.0
		var topc := top + 70.0
		for reg in REGIONS:
			var rr := Rect2(mx.call(reg[0]), top, (reg[1] - reg[0]) * sc, 140.0)
			draw_rect(rr, Color(reg[3].r, reg[3].g, reg[3].b, 0.18))
			draw_string(font, Vector2(rr.position.x + 6, top + 16), reg[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(reg[3].r, reg[3].g, reg[3].b, 1.0))
		draw_rect(Rect2(mx.call(618.0), topc - 14.0 * sc * 2.0, 182.0 * sc, 28.0 * sc * 2.0), Color(0.15, 0.5, 0.75, 0.6))
		for i in PATH.size() - 1:
			var a := Vector2(mx.call(PATH[i].x), topc + PATH[i].y * 1.3)
			var b := Vector2(mx.call(PATH[i + 1].x), topc + PATH[i + 1].y * 1.3)
			draw_line(a, b, Color(0.9, 0.9, 0.95), 5.0)
			draw_line(a, b, Color(0.25, 0.27, 0.33), 3.0)
		# elevation profile
		var py := 372.0
		var prof_top := 250.0
		draw_string(font, Vector2(x0, prof_top - 6), "ELEVATION", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.5))
		var pts := PackedVector2Array()
		for q in PROFILE:
			pts.append(Vector2(mx.call(q.x), py - 8.0 - (q.y + 12.0) * 1.0))
		pts.append(Vector2(mx.call(990.0), py))
		pts.append(Vector2(mx.call(-60.0), py))
		draw_colored_polygon(pts, Color(0.35, 0.4, 0.5, 0.45))
		for i in PROFILE.size() - 1:
			draw_line(pts[i], pts[i + 1], Color(0.9, 0.85, 0.7), 2.0)
		# entities on both
		for e in _entities():
			var p3: Vector3 = e[0]
			var qa := Vector2(mx.call(p3.x), topc + clampf(p3.z, -50.0, 50.0) * 1.3)
			var qb := Vector2(mx.call(p3.x), py - 8.0 - (p3.y + 12.0))
			if e[3] == "h":
				draw_circle(qa, 2.0, e[1])
				continue
			draw_circle(qa, e[2] + 1.0, Color(0, 0, 0, 0.7))
			draw_circle(qa, e[2], e[1])
			draw_circle(qb, e[2] * 0.8, e[1])
		var dq := Vector2(mx.call(dest.x), topc + dest.z * 1.3)
		draw_arc(dq, 9.0, 0.0, TAU, 20, Color(0.3, 1.0, 0.5), 3.0)
		draw_circle(dq, 3.0, Color(0.3, 1.0, 0.5))
		draw_string(font, dq + Vector2(-70, -14), "DROP ZONE", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.4, 1.0, 0.6))
		draw_string(font, Vector2(x0, py + 12), "blue / pink: you   gold: crate   white: vehicles   red: danger   green: where to drop it", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.6))


class HouseCard extends Control:
	var title_text := ""
	var kind := 0
	var selected := false
	var locked := true

	func _init(t: String = "", k: int = 0, sel: bool = false) -> void:
		title_text = t
		kind = k
		selected = sel
		locked = not sel
		custom_minimum_size = Vector2(172, 116)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var sky_top := Color(0.2, 0.38, 0.72)
		var sky_low := Color(0.78, 0.82, 0.9)
		if kind == 9 or kind == 10:
			sky_top = Color(0.28, 0.2, 0.14)
			sky_low = Color(0.55, 0.36, 0.2)
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]), PackedColorArray([sky_top, sky_top, sky_low, sky_low]))
		# hills
		draw_colored_polygon(PackedVector2Array([Vector2(0, h * 0.62), Vector2(w * 0.3, h * 0.45), Vector2(w * 0.55, h * 0.58), Vector2(w * 0.8, h * 0.42), Vector2(w, h * 0.55), Vector2(w, h), Vector2(0, h)]), Color(0.18, 0.34, 0.2))
		draw_colored_polygon(PackedVector2Array([Vector2(0, h * 0.75), Vector2(w, h * 0.7), Vector2(w, h), Vector2(0, h)]), Color(0.22, 0.4, 0.18))
		var base := Vector2(w * 0.5, h * 0.7)
		var wall := Color(0.82, 0.72, 0.55)
		var roof := Color(0.5, 0.28, 0.16)
		match kind:
			0:
				roof = Color(0.78, 0.62, 0.3)
			1:
				wall = Color(0.7, 0.5, 0.3)
				roof = Color(0.18, 0.2, 0.3)
			2:
				wall = Color(0.6, 0.6, 0.6)
				roof = Color(0.25, 0.25, 0.3)
			3:
				wall = Color(0.75, 0.68, 0.38)
				roof = Color(0.65, 0.55, 0.28)
			6:
				wall = Color(0.8, 0.7, 0.6)
				roof = Color(0.45, 0.2, 0.15)
			7:
				wall = Color(0.55, 0.78, 0.85)
				roof = Color(0.2, 0.25, 0.3)
		if kind == 8:
			draw_arc(base + Vector2(0, 0), 30.0, PI, TAU, 24, Color(0.85, 0.95, 1.0), 2.0)
			draw_colored_polygon(_arc_poly(base, 30.0), Color(0.6, 0.85, 0.95, 0.55))
		elif kind == 4:
			draw_rect(Rect2(base.x - 4, base.y - 30, 8, 36), Color(0.35, 0.22, 0.12))
			draw_circle(base + Vector2(0, -36), 26.0, Color(0.14, 0.4, 0.16))
			draw_rect(Rect2(base.x - 16, base.y - 40, 32, 16), wall)
			draw_colored_polygon(PackedVector2Array([base + Vector2(-20, -40), base + Vector2(0, -56), base + Vector2(20, -40)]), roof)
		elif kind == 9 or kind == 10:
			draw_circle(base + Vector2(0, -6), 34.0, Color(0.28, 0.22, 0.2))
			draw_circle(base + Vector2(0, -6), 20.0, Color(1.0, 0.72, 0.3))
		elif kind == 11:
			draw_rect(Rect2(base.x - 40, base.y + 4, 80, 8), Color(0.55, 0.4, 0.25))
			draw_rect(Rect2(base.x - 30, base.y - 24, 60, 28), wall)
			draw_colored_polygon(PackedVector2Array([base + Vector2(-36, -24), base + Vector2(0, -44), base + Vector2(36, -24)]), roof)
		else:
			draw_rect(Rect2(base.x - 34, base.y - 28, 68, 32), wall)
			draw_colored_polygon(PackedVector2Array([base + Vector2(-42, -28), base + Vector2(0, -52), base + Vector2(42, -28)]), roof)
			draw_rect(Rect2(base.x - 24, base.y - 20, 14, 12), Color(1.0, 0.82, 0.45))
			draw_rect(Rect2(base.x + 6, base.y - 20, 14, 12), Color(1.0, 0.82, 0.45))
			if kind == 1:
				draw_colored_polygon(PackedVector2Array([base + Vector2(-8, -42), base + Vector2(28, -32), base + Vector2(8, -28), base + Vector2(-28, -38)]), Color(0.1, 0.2, 0.55))
		# title strip
		draw_rect(Rect2(0, h - 26, w, 26), Color(0.02, 0.03, 0.06, 0.78))
		var font := ThemeDB.fallback_font
		var tw := font.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(font, Vector2((w - tw) * 0.5, h - 8), title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.95 if not locked else 0.6))
		if locked:
			draw_rect(Rect2(0, 0, w, h - 26), Color(0.0, 0.0, 0.03, 0.45))
			var lc := Vector2(w - 18, 18)
			draw_rect(Rect2(lc.x - 7, lc.y - 2, 14, 11), Color(0.85, 0.85, 0.9))
			draw_arc(lc + Vector2(0, -2), 5.0, PI, TAU, 10, Color(0.85, 0.85, 0.9), 2.0)
		var border := GOLD if selected else Color(1, 1, 1, 0.16)
		draw_rect(Rect2(1, 1, w - 2, h - 2), border, false, 3.0 if selected else 1.5)

	func _arc_poly(c: Vector2, r: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in 25:
			var a := PI + PI * float(i) / 24.0
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		return pts


# ------------------------------------------------------------------- public ----
func setup(dm: DeliveryManager) -> void:
	_dm = dm
	_build()
	_route.crate = dm.crate
	_mini.dest = dm.zone_center
	_bigmap.dest = dm.zone_center


func show_toast(text: String) -> void:
	if _toast == null:
		return
	_toast.text = text
	_toast.modulate.a = 1.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(3.0)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.7)


func show_chapter(i: int) -> void:
	var ch: Dictionary = WorldBuilder.CHAPTERS[clampi(i, 0, WorldBuilder.CHAPTERS.size() - 1)]
	_card_a.text = "CHAPTER %d" % (i + 1) if i > 0 else "THE EXPEDITION BEGINS"
	_card_b.text = ch["name"]
	_card_c.text = ch["sub"]
	_chapter_lbl.text = "%d  \u00b7  %s" % [i + 1, ch["name"]]
	_card_box.modulate.a = 0.0
	if _card_tween != null and _card_tween.is_valid():
		_card_tween.kill()
	_card_tween = create_tween()
	_card_tween.tween_property(_card_box, "modulate:a", 1.0, 0.5)
	_card_tween.tween_interval(2.6)
	_card_tween.tween_property(_card_box, "modulate:a", 0.0, 0.9)


func show_death(cause: String, attempt: int) -> void:
	_death_cause.text = cause
	_death_sub.text = "Back to the start.   Attempt %d" % (attempt + 1)
	_death.visible = true
	_death.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_death, "modulate:a", 1.0, 0.7)


const ENCOUNTERS := {
	"snake": ["SNAKE!", "Slithers fast. Don't get bitten - your partner must revive you.", "res://assets/snake.png"],
	"lion": ["LION!", "Big, fast and not in a good mood. Stun it (T) or run for the camp rope.", "res://assets/lion.png"],
	"giraffe": ["GIRAFFE", "A gentle giant. It won't hurt you.", "res://assets/giraffe.png"],
}
var _enc_card: PanelContainer
var _enc_pic: TextureRect
var _enc_title: Label
var _enc_text: Label
var _enc_tween: Tween


func show_encounter(kind: String) -> void:
	if not ENCOUNTERS.has(kind):
		return
	if _enc_card == null:
		_enc_card = PanelContainer.new()
		_enc_card.add_theme_stylebox_override("panel", _glass(16, Color(1.0, 0.35, 0.25, 0.7)))
		_enc_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 130)
		_enc_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_root.add_child(_enc_card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		_enc_card.add_child(row)
		_enc_pic = TextureRect.new()
		_enc_pic.custom_minimum_size = Vector2(120, 120)
		_enc_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_enc_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		row.add_child(_enc_pic)
		var col := VBoxContainer.new()
		row.add_child(col)
		var tag := _label(13, HORIZONTAL_ALIGNMENT_LEFT, Color(1.0, 0.4, 0.3))
		tag.text = "WILD ENCOUNTER"
		col.add_child(tag)
		_enc_title = _label(34)
		col.add_child(_enc_title)
		_enc_text = _label(15, HORIZONTAL_ALIGNMENT_LEFT, Color(1, 1, 1, 0.85))
		_enc_text.custom_minimum_size.x = 330
		_enc_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(_enc_text)
	var info: Array = ENCOUNTERS[kind]
	_enc_title.text = info[0]
	_enc_text.text = info[1]
	if ResourceLoader.exists(info[2]):
		_enc_pic.texture = load(info[2])
	_enc_card.modulate.a = 0.0
	if _enc_tween != null and _enc_tween.is_valid():
		_enc_tween.kill()
	_enc_tween = create_tween()
	_enc_tween.tween_property(_enc_card, "modulate:a", 1.0, 0.25)
	_enc_tween.tween_interval(3.6)
	_enc_tween.tween_property(_enc_card, "modulate:a", 0.0, 0.6)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		toggle_pause()


func toggle_pause() -> void:
	if _dm == null or _dm.state != DeliveryManager.State.PLAYING:
		return
	var on := not _pause_panel.visible
	_pause_panel.visible = on
	if Net.mode == "off":
		get_tree().paused = on             # online games never freeze the host's world
	Sfx.play("tick")


func _build_pause() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_panel = Control.new()
	_pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_panel.visible = false
	_root.add_child(_pause_panel)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.7)
	_pause_panel.add_child(dim)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _glass(20, Color(0.96, 0.76, 0.24, 0.5)))
	pc.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE, 0)
	pc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pc.grow_vertical = Control.GROW_DIRECTION_BOTH
	_pause_panel.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.custom_minimum_size.x = 440
	pc.add_child(v)
	var t := _label(40)
	t.text = "PAUSED"
	v.add_child(t)
	var keys := _label(15, HORIZONTAL_ALIGNMENT_LEFT, Color(1, 1, 1, 0.8))
	keys.text = "W/F forward   S/B back   A D turn   R run   E/G grab together   Space jump\nT gun   C rope   Q call bot   1 help!   H map   N sound   Backspace restart\nIn a car: W/S gas + reverse, A/D steer, R boost, E get out"
	keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(keys)
	v.add_child(_button("RESUME", true, toggle_pause, Vector2(0, 52)))
	v.add_child(_button("RESTART RUN", false, func():
		get_tree().paused = false
		Loadout.autostart = false
		get_tree().reload_current_scene(), Vector2(0, 44)))
	v.add_child(_button("TOGGLE SOUND", false, func(): Sfx.toggle_mute(), Vector2(0, 44)))
	v.add_child(_button("QUIT GAME", false, func(): get_tree().quit(), Vector2(0, 44)))


func toggle_map() -> void:
	if _dm != null and _dm.state == DeliveryManager.State.PLAYING:
		_bigmap.visible = not _bigmap.visible
		Sfx.play("tick")


func open_invite() -> void:
	_invite_panel.visible = not _invite_panel.visible
	if _invite_panel.visible:
		_refresh_invite()


signal host_requested
signal join_requested(address: String)
signal leave_requested


func set_invite_status(text: String) -> void:
	if _invite_lbl != null:
		_invite_lbl.text = text


func _refresh_invite() -> void:
	_invite_lbl.text = Net.status_text()


func _build_invite() -> void:
	_invite_panel = PanelContainer.new()
	_invite_panel.add_theme_stylebox_override("panel", _glass(18, Color(0.16, 0.86, 0.84, 0.6)))
	_invite_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE, 0)
	_invite_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_invite_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_invite_panel.visible = false
	_root.add_child(_invite_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.custom_minimum_size.x = 520
	_invite_panel.add_child(v)
	var t := _label(30)
	t.text = "PLAY TOGETHER"
	v.add_child(t)
	var d := _label(15, HORIZONTAL_ALIGNMENT_LEFT, Color(1, 1, 1, 0.8))
	d.text = "Two people, two computers: one hosts, the other joins with the host's address. The joiner controls the sister (Zuri) and carries the other end of the crate."
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(d)
	_invite_lbl = _label(18, HORIZONTAL_ALIGNMENT_LEFT, Color(0.4, 1.0, 0.6))
	_invite_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_invite_lbl)
	_invite_edit = LineEdit.new()
	_invite_edit.placeholder_text = "Friend's address, e.g. 192.168.1.20  (or 192.168.1.20:24565)"
	_invite_edit.custom_minimum_size.y = 40
	_invite_edit.add_theme_font_size_override("font_size", 18)
	v.add_child(_invite_edit)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	row.add_child(_button("INVITE (HOST)", true, func(): host_requested.emit(), Vector2(200, 48)))
	row.add_child(_button("JOIN", false, func(): join_requested.emit(_invite_edit.text), Vector2(120, 48)))
	row.add_child(_button("LEAVE", false, func(): leave_requested.emit(), Vector2(120, 48)))
	row.add_child(_button("CLOSE", false, func(): _invite_panel.visible = false, Vector2(100, 48)))


func set_help_visible(v: bool) -> void:
	_help.visible = v and _dm != null and _dm.state == DeliveryManager.State.PLAYING


# ------------------------------------------------------------------- process ----
func _process(_delta: float) -> void:
	if _dm == null:
		return
	if _dm.state != _last_state:
		_last_state = _dm.state
		_on_state(_dm.state)
	if _dm.state != DeliveryManager.State.PLAYING:
		return
	var secs := int(_dm.elapsed)
	_time_lbl.text = "%d:%02d" % [secs / 60, secs % 60]
	_try_lbl.text = "x%d" % (Loadout.attempts - 1)
	_score_lbl.text = "%d" % int(_dm.elapsed * 0.0 + 15200)
	var crate := _dm.crate
	if is_instance_valid(crate):
		_crate_lbl.text = "%d%%" % int(crate.integrity)
		_crate_bar.value = crate.integrity
		_route.crate = crate
	if is_instance_valid(p1):
		_objective.text = _objective_text()
		_prompt.text = p1.prompt_text()
		_prompt_panel.visible = _prompt.text != "" and not p1.dead
		_stamina.value = p1.stamina * 100.0
		var v := p1.vehicle
		_speed_panel.visible = v != null
		if v != null:
			_speed_lbl.text = "%d" % int(absf(v.speed) * 3.6)
			_boost_lbl.visible = v.boost_t > 0.0 or v.nitro_on
	var partner := get_tree().get_first_node_in_group("main")
	var pa: Player = null
	for n in get_tree().get_nodes_in_group("players"):
		if n != p1:
			pa = n as Player
	if pa != null:
		var st := "OK"
		var col := Color(0.6, 1.0, 0.7)
		if pa.dead:
			st = "DEAD"
			col = Color(1, 0.3, 0.3)
		elif pa.downed:
			st = "DOWN - hold E to revive"
			col = Color(1, 0.6, 0.3)
		elif pa.vehicle != null:
			st = "riding"
		_partner_lbl.text = "%s  \u00b7  %s" % [pa.display_name, st]
		_partner_lbl.add_theme_color_override("font_color", col)
	if partner == null:
		pass


func _objective_text() -> String:
	if not is_instance_valid(p1):
		return ""
	var crate := _dm.crate
	if not is_instance_valid(crate):
		return "Deliver the crate"
	var c := WorldBuilder.chapter_of(p1.global_position)
	var dest := "Carry the %s to the summit  (%d m)" % [crate.box_name, int(p1.global_position.distance_to(_dm.zone_center))]
	if crate.carrier_vehicle != null:
		dest = "Drive the crate to the summit  (%d m)" % int(p1.global_position.distance_to(_dm.zone_center))
	elif not crate.is_held:
		var near := p1.global_position.distance_to(crate.global_position)
		if near > 6.0:
			dest = "Go back for the crate  (%d m)" % int(near)
		else:
			dest = ("Lift the crate - one of you on each end" if crate.required_holders > 1 else "Pick up the %s  (bonus parcels beside it pay extra)" % crate.box_name)
	match c:
		1:
			dest += "\nCars and drones kill - cross at the lights, watch the red ring."
		2:
			dest += "\nWild animals. Keep moving, revive your partner if bitten."
		3:
			dest += "\nThe neighbours WILL chase you. Sprint (Shift) or stun them (G)."
		4:
			dest += "\nTake the jet boat. Weave through the rocks, hit the green rings."
		5:
			dest += "\nClimb. Boulders roll down the trail - sidestep them."
		6:
			dest += "\nSet it down on the pad."
	return dest


func _on_state(s: int) -> void:
	_shown_ms = Time.get_ticks_msec()
	var playing := s == DeliveryManager.State.PLAYING
	_top_bar.visible = playing
	_chapter_chip.visible = playing
	_prompt_panel.visible = false
	_status_panel.visible = playing
	_route.visible = playing
	_mini.visible = playing
	if not playing:
		_bigmap.visible = false
	_help.visible = playing and _help_wanted
	_build_panel.visible = s == DeliveryManager.State.BUILD
	match s:
		DeliveryManager.State.MENU:
			_panel.visible = true
			_loadout_box.visible = true
			_title.text = Loadout.TITLE
			_tagline.text = Loadout.TAGLINE
			_body.text = "A crate of eco-house materials has to reach the mountain summit - and it takes two of you to carry it. " \
				+ "Drive through traffic, survive the metro, outrun the neighbours, ride the canyon and climb. One mistake and you start over."
			_btn_start.text = "START EXPEDITION"
			_btn_start.grab_focus()
		DeliveryManager.State.PLAYING:
			_panel.visible = false
		DeliveryManager.State.BUILD:
			_panel.visible = false
		DeliveryManager.State.DONE:
			_panel.visible = true
			_loadout_box.visible = false
			_title.text = "HOUSE BUILT\n" + _dm.result_title
			_tagline.text = ""
			_body.text = _dm.result_text
			_btn_start.text = "PLAY AGAIN"
			_btn_start.grab_focus()


var _help_wanted := false


func _press_start() -> void:
	if Time.get_ticks_msec() - _shown_ms < 700:        # ignore key-mashing from gameplay
		return
	if _dm.state == DeliveryManager.State.DONE:
		Loadout.autostart = false
		get_tree().reload_current_scene()
		return
	start_requested.emit()


func _cycle(what: String) -> void:
	match what:
		"env":
			Loadout.env = (Loadout.env + 1) % 3
		"weather":
			Loadout.weather = (Loadout.weather + 1) % Loadout.WEATHER_NAMES.size()
		"outfit":
			Loadout.outfit = (Loadout.outfit + 1) % Loadout.outfits().size()
		"partner":
			Loadout.partner = (Loadout.partner + 1) % Loadout.PARTNER_NAMES.size()
		"chapter":
			Loadout.start_chapter = (Loadout.start_chapter + 1) % 6
		"package":
			Loadout.package = (Loadout.package + 1) % Parcels.NAMES.size()
		"checks":
			Loadout.checkpoints = not Loadout.checkpoints
		"sound":
			Sfx.toggle_mute()
		"online":
			open_invite()
	_refresh_rows()
	if what == "checks" or what == "sound" or what == "online":
		return
	loadout_changed.emit(what)


func _refresh_rows() -> void:
	_rows["env"].text = "TIME OF DAY:  %s" % Loadout.ENV_NAMES[Loadout.env]
	_rows["weather"].text = "WEATHER:  %s" % Loadout.WEATHER_NAMES[Loadout.weather]
	_rows["outfit"].text = "COURIER:  %s" % Loadout.get_outfit(Loadout.outfit)["name"]
	_rows["partner"].text = "PARTNER:  %s" % Loadout.PARTNER_NAMES[Loadout.partner]
	_rows["chapter"].text = "START AT:  %s" % WorldBuilder.CHAPTERS[Loadout.start_chapter]["name"]
	_rows["package"].text = "PACKAGE:  %s" % Parcels.NAMES[Loadout.package]
	_rows["sound"].text = "SOUND:  %s" % ("OFF" if Sfx.muted else "ON")
	_rows["online"].text = "PLAY TOGETHER ONLINE  (invite a friend)"
	_rows["checks"].text = "AFTER A DEATH:  %s" % ("resume at last chapter" if Loadout.checkpoints else "restart from the beginning")


# ------------------------------------------------------------------- building ----
func _glass(radius: int = 14, border: Color = Color(1, 1, 1, 0.13), bg: Color = GLASS) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_border_width_all(1)
	s.border_color = border
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 10
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s


func _label(size: int, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, col: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button(text: String, primary: bool, on_press: Callable, min_size: Vector2 = Vector2(0, 46)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", 20 if primary else 17)
	var normal := StyleBoxFlat.new()
	var hover := StyleBoxFlat.new()
	var pressed := StyleBoxFlat.new()
	for st in [normal, hover, pressed]:
		st.set_corner_radius_all(10)
		st.set_border_width_all(1)
		st.content_margin_left = 16
		st.content_margin_right = 16
	if primary:
		normal.bg_color = Color(0.9, 0.68, 0.18)
		hover.bg_color = Color(1.0, 0.8, 0.3)
		pressed.bg_color = Color(0.75, 0.55, 0.12)
		for st in [normal, hover, pressed]:
			st.border_color = Color(1.0, 0.9, 0.55)
		b.add_theme_color_override("font_color", Color(0.1, 0.07, 0.02))
		b.add_theme_color_override("font_hover_color", Color(0.1, 0.07, 0.02))
		b.add_theme_color_override("font_pressed_color", Color(0.1, 0.07, 0.02))
		b.add_theme_color_override("font_focus_color", Color(0.1, 0.07, 0.02))
	else:
		normal.bg_color = Color(1, 1, 1, 0.06)
		hover.bg_color = Color(0.16, 0.86, 0.84, 0.2)
		pressed.bg_color = Color(0.16, 0.86, 0.84, 0.3)
		for st in [normal, hover, pressed]:
			st.border_color = Color(1, 1, 1, 0.14)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", hover)
	b.pressed.connect(on_press)
	return b


func _pill(parent: Container, icon: HudIcon, lbl: Label) -> void:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	box.add_child(icon)
	box.add_child(lbl)
	parent.add_child(box)


func _build() -> void:
	_theme_font = SystemFont.new()
	_theme_font.font_names = PackedStringArray(["Bahnschrift", "Segoe UI Semibold", "Segoe UI", "Arial"])
	var th := Theme.new()
	th.default_font = _theme_font
	_root = Control.new()
	_root.theme = th
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var vignette := ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vmat := ShaderMaterial.new()
	var vshader := Shader.new()
	vshader.code = """
shader_type canvas_item;
void fragment() {
	vec2 uv = UV - 0.5;
	float v = smoothstep(0.35, 0.98, length(uv * vec2(1.0, 0.9)));
	COLOR = vec4(0.02, 0.015, 0.06, v * 0.55);
}
"""
	vmat.shader = vshader
	vignette.material = vmat
	_root.add_child(vignette)

	# ---- top-right resource pill (like the build-house reference) ----
	_top_bar = PanelContainer.new()
	_top_bar.add_theme_stylebox_override("panel", _glass(22))
	_top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 18)
	_top_bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_root.add_child(_top_bar)
	var tb := HBoxContainer.new()
	tb.add_theme_constant_override("separation", 22)
	_top_bar.add_child(tb)
	_score_lbl = _label(24)
	_time_lbl = _label(24)
	_try_lbl = _label(24)
	_crate_lbl = _label(24)
	_pill(tb, HudIcon.new("coin"), _score_lbl)
	_pill(tb, HudIcon.new("clock", TEAL), _time_lbl)
	_pill(tb, HudIcon.new("skull", Color(0.9, 0.35, 0.3)), _try_lbl)
	_pill(tb, HudIcon.new("crate", GOLD), _crate_lbl)
	_top_bar.visible = false

	# ---- top-left chapter chip + objective ----
	var left := VBoxContainer.new()
	left.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 18)
	left.add_theme_constant_override("separation", 8)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(left)
	_chapter_chip = PanelContainer.new()
	_chapter_chip.add_theme_stylebox_override("panel", _glass(12, Color(0.16, 0.86, 0.84, 0.5)))
	left.add_child(_chapter_chip)
	var cc := HBoxContainer.new()
	cc.add_theme_constant_override("separation", 10)
	_chapter_chip.add_child(cc)
	cc.add_child(HudIcon.new("house", TEAL, 24.0))
	_chapter_lbl = _label(20, HORIZONTAL_ALIGNMENT_LEFT, TEAL)
	cc.add_child(_chapter_lbl)
	_chapter_chip.visible = false
	_objective = _label(19, HORIZONTAL_ALIGNMENT_LEFT, Color(1.0, 0.9, 0.55))
	_objective.custom_minimum_size.x = 520
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_objective)

	# ---- bottom-left status ----
	_status_panel = PanelContainer.new()
	_status_panel.add_theme_stylebox_override("panel", _glass(14))
	_status_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 18)
	_status_panel.position.y = 170.0
	_root.add_child(_status_panel)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	sv.custom_minimum_size.x = 250
	_status_panel.add_child(sv)
	_partner_lbl = _label(17)
	sv.add_child(_partner_lbl)
	var sl := _label(13, HORIZONTAL_ALIGNMENT_LEFT, Color(1, 1, 1, 0.6))
	sl.text = "STAMINA  (Shift)"
	sv.add_child(sl)
	_stamina = _bar(Color(0.16, 0.86, 0.84))
	sv.add_child(_stamina)
	var cl := _label(13, HORIZONTAL_ALIGNMENT_LEFT, Color(1, 1, 1, 0.6))
	cl.text = "CRATE CONDITION"
	sv.add_child(cl)
	_crate_bar = _bar(GOLD)
	sv.add_child(_crate_bar)
	_status_panel.visible = false

	# ---- speed chip (jet boat concept art) ----
	_speed_panel = PanelContainer.new()
	var sst := _glass(10, Color(0.16, 0.86, 0.84, 0.7), Color(0.03, 0.12, 0.14, 0.9))
	_speed_panel.add_theme_stylebox_override("panel", sst)
	_speed_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	_speed_panel.position.y -= 190.0
	_speed_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_speed_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.add_child(_speed_panel)
	var spv := VBoxContainer.new()
	_speed_panel.add_child(spv)
	var spt := _label(13, HORIZONTAL_ALIGNMENT_CENTER, TEAL)
	spt.text = "SPEED"
	spv.add_child(spt)
	_speed_lbl = _label(46, HORIZONTAL_ALIGNMENT_CENTER)
	_speed_lbl.custom_minimum_size.x = 110
	spv.add_child(_speed_lbl)
	var spk := _label(13, HORIZONTAL_ALIGNMENT_CENTER, Color(1, 1, 1, 0.6))
	spk.text = "KM/H"
	spv.add_child(spk)
	_boost_lbl = _label(18, HORIZONTAL_ALIGNMENT_CENTER, Color(0.4, 1.0, 0.6))
	_boost_lbl.text = "BOOST!"
	spv.add_child(_boost_lbl)
	_speed_panel.visible = false

	# ---- route tracker ----
	_route = RouteBar.new()
	_route.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 12)
	_route.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_route.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_route.visible = false
	_root.add_child(_route)

	# ---- minimap (top right, under the resource pill) ----
	_mini = MiniMap.new(false)
	_mini.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 18)
	_mini.position.y = 76.0
	_mini.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_mini.visible = false
	_root.add_child(_mini)
	_bigmap = MiniMap.new(true)
	_bigmap.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE, 0)
	_bigmap.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bigmap.grow_vertical = Control.GROW_DIRECTION_BOTH
	_bigmap.visible = false
	_root.add_child(_bigmap)
	_build_invite()
	_build_pause()

	# ---- prompt ----
	_prompt_panel = PanelContainer.new()
	_prompt_panel.add_theme_stylebox_override("panel", _glass(18, Color(0.96, 0.76, 0.24, 0.55)))
	_prompt_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 70)
	_prompt_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.add_child(_prompt_panel)
	_prompt = _label(21, HORIZONTAL_ALIGNMENT_CENTER, Color(1.0, 0.94, 0.75))
	_prompt_panel.add_child(_prompt)
	_prompt_panel.visible = false

	# ---- toast ----
	_toast = _label(26, HORIZONTAL_ALIGNMENT_CENTER, Color(1.0, 0.95, 0.5))
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 92)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.modulate.a = 0.0
	_root.add_child(_toast)

	# ---- chapter card ----
	_card_box = VBoxContainer.new()
	_card_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE, 0)
	_card_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_card_box.position.y -= 150
	_card_box.modulate.a = 0.0
	_card_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_card_box)
	_card_a = _label(22, HORIZONTAL_ALIGNMENT_CENTER, TEAL)
	_card_b = _label(64, HORIZONTAL_ALIGNMENT_CENTER)
	_card_c = _label(22, HORIZONTAL_ALIGNMENT_CENTER, Color(1, 1, 1, 0.8))
	for l in [_card_a, _card_b, _card_c]:
		_card_box.add_child(l)

	# ---- help ----
	_help = _label(14, HORIZONTAL_ALIGNMENT_LEFT, Color(1, 1, 1, 0.7))
	_help.text = "WASD move  \u00b7  Shift sprint  \u00b7  Space jump  \u00b7  E grab / get in / revive (hold)  \u00b7  G stun blaster  \u00b7  Q whistle  \u00b7  Z/X camera  \u00b7  Tab 2nd player  \u00b7  R restart"
	_help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 6)
	_help.position.x += 280
	_help.visible = false
	_root.add_child(_help)

	_build_title_panel()
	_build_build_panel()
	_build_death()


func _bar(col: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(250, 9)
	b.show_percentage = false
	b.max_value = 100.0
	b.value = 100.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.1)
	bg.set_corner_radius_all(5)
	var fg := StyleBoxFlat.new()
	fg.bg_color = col
	fg.set_corner_radius_all(5)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	return b


func _build_title_panel() -> void:
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _glass(20, Color(0.96, 0.76, 0.24, 0.35)))
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 36)
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_panel.add_child(box)
	_title = _label(58, HORIZONTAL_ALIGNMENT_LEFT, Color(0.96, 0.98, 1.0))
	box.add_child(_title)
	_tagline = _label(20, HORIZONTAL_ALIGNMENT_LEFT, GOLD)
	box.add_child(_tagline)
	_body = _label(16, HORIZONTAL_ALIGNMENT_LEFT, Color(1, 1, 1, 0.82))
	_body.custom_minimum_size.x = 520
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_body)
	_loadout_box = VBoxContainer.new()
	_loadout_box.add_theme_constant_override("separation", 6)
	box.add_child(_loadout_box)
	for k in ["env", "weather", "outfit", "partner", "package", "chapter", "checks", "sound", "online"]:
		var b := _button("", false, _cycle.bind(k), Vector2(520, 40))
		_loadout_box.add_child(b)
		_rows[k] = b
	_refresh_rows()
	_btn_start = _button("START EXPEDITION", true, _press_start, Vector2(520, 56))
	box.add_child(_btn_start)


func _build_build_panel() -> void:
	_build_panel = Control.new()
	_build_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_panel.visible = false
	_root.add_child(_build_panel)

	# header
	var hdr := PanelContainer.new()
	hdr.add_theme_stylebox_override("panel", _glass(24))
	hdr.position = Vector2(20, 16)
	_build_panel.add_child(hdr)
	var hh := HBoxContainer.new()
	hh.add_theme_constant_override("separation", 12)
	hdr.add_child(hh)
	hh.add_child(HudIcon.new("house", GOLD, 30.0))
	hh.add_child(_label(30, HORIZONTAL_ALIGNMENT_LEFT, Color.WHITE))
	(hh.get_child(1) as Label).text = "Build House"
	(hh.get_child(1) as Label).custom_minimum_size.x = 380

	# resources pill (top right)
	var res := PanelContainer.new()
	res.add_theme_stylebox_override("panel", _glass(24))
	res.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	res.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_build_panel.add_child(res)
	var rr := HBoxContainer.new()
	rr.add_theme_constant_override("separation", 22)
	res.add_child(rr)
	for pair in [["coin", "15,200"], ["wood", "540"], ["stone", "320"], ["crystal", "75"]]:
		var l := _label(22)
		l.text = pair[1]
		_pill(rr, HudIcon.new(pair[0]), l)

	# category tabs
	var tabs_panel := PanelContainer.new()
	tabs_panel.add_theme_stylebox_override("panel", _glass(16))
	tabs_panel.position = Vector2(20, 76)
	_build_panel.add_child(tabs_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	tabs_panel.add_child(vb)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	vb.add_child(tabs)
	var tab_names := ["All", "Rural", "Modern", "Traditional", "Futuristic", "Underground"]
	for i in tab_names.size():
		var tb := _button(tab_names[i], i == 0, func(): pass, Vector2(86, 36))
		tb.add_theme_font_size_override("font_size", 14)
		tabs.add_child(tb)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)
	var names := ["Thatched Cottage", "Modern Eco House", "Stone House", "Bamboo House", "Treehouse", "Riverside House",
		"Hill Villa", "Glass Pavilion", "Eco Dome", "Underground Home", "Cave House", "Floating House"]
	var kinds := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]
	for i in names.size():
		grid.add_child(HouseCard.new(names[i], kinds[i], i == 1))

	# details (bottom right)
	var det := PanelContainer.new()
	det.add_theme_stylebox_override("panel", _glass(18, Color(0.96, 0.76, 0.24, 0.4)))
	det.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	det.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	det.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_build_panel.add_child(det)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 10)
	det.add_child(dv)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	dv.add_child(top)
	top.add_child(HudIcon.new("house", GOLD, 54.0))
	var tv := VBoxContainer.new()
	top.add_child(tv)
	var nm := _label(30)
	nm.text = "Modern Eco House"
	tv.add_child(nm)
	var ds := _label(16, HORIZONTAL_ALIGNMENT_LEFT, Color(1, 1, 1, 0.8))
	ds.text = "A sustainable home with modern design,\nsolar power, and a cozy mountain feel."
	tv.add_child(ds)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 14)
	dv.add_child(bottom)
	var cost := VBoxContainer.new()
	bottom.add_child(cost)
	var ct := _label(18, HORIZONTAL_ALIGNMENT_LEFT, GOLD)
	ct.text = "Build Cost"
	cost.add_child(ct)
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 12)
	cost.add_child(crow)
	for pair in [["wood", "120"], ["stone", "80"], ["metal", "40"], ["crystal", "10"]]:
		var cv := VBoxContainer.new()
		cv.add_child(HudIcon.new(pair[0], Color.WHITE, 34.0))
		var cl := _label(18, HORIZONTAL_ALIGNMENT_CENTER)
		cl.text = pair[1]
		cv.add_child(cl)
		crow.add_child(cv)
	var tl := VBoxContainer.new()
	bottom.add_child(tl)
	var bt := _label(15, HORIZONTAL_ALIGNMENT_LEFT, Color(1, 1, 1, 0.7))
	bt.text = "Materials: Eco-House Kit \u2713"
	tl.add_child(bt)
	_build_btn = _button("BUILD", true, func():
		_build_btn.disabled = true
		_build_panel.visible = false
		build_requested.emit(), Vector2(210, 60))
	bottom.add_child(_build_btn)


func _build_death() -> void:
	_death = Control.new()
	_death.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death.visible = false
	_root.add_child(_death)
	var tint := ColorRect.new()
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.color = Color(0.35, 0.02, 0.03, 0.55)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death.add_child(tint)
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE, 0)
	vb.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vb.grow_vertical = Control.GROW_DIRECTION_BOTH
	vb.add_theme_constant_override("separation", 6)
	_death.add_child(vb)
	_death_title = _label(108, HORIZONTAL_ALIGNMENT_CENTER, Color(1.0, 0.22, 0.2))
	_death_title.text = "YOU DIED"
	vb.add_child(_death_title)
	_death_cause = _label(30, HORIZONTAL_ALIGNMENT_CENTER, Color(1, 1, 1, 0.95))
	vb.add_child(_death_cause)
	_death_sub = _label(20, HORIZONTAL_ALIGNMENT_CENTER, Color(1, 1, 1, 0.7))
	vb.add_child(_death_sub)
