extends "res://presentation.gd"

const ROAD_HALF_WIDTH := 13.0
var selected_route_seconds := 0.0
var lab_info_seconds := 0.0

func _ready() -> void:
	super._ready()
	living_texture = ImageTexture.create_from_image(Image.load_from_file("res://assets/living_ground.png"))
	selected_route_seconds = 0
	message = "평소에는 경로를 숨깁니다. 시설 편집 중 전체 경로, 로봇 선택 시 해당 경로를 잠시 보여줍니다."
	for child in plans.get_children():
		if child is Button and child.text.contains("경로 표시"):
			child.text = "편집 중 경로 표시 / 숨기기"
	route_hint.text = "건물은 옮길 수 없습니다.\n시설 편집 중 금색은 고철 운반, 청록색은 제작 왕복 경로입니다.\n작업 재개 후에는 안내선을 숨깁니다."
	update_ui()

func _process(delta: float) -> void:
	if event_key.is_empty() and not storage_layer.visible:
		selected_route_seconds = maxf(0, selected_route_seconds - delta)
		lab_info_seconds = maxf(0, lab_info_seconds - delta)
	super._process(delta)

func select_demo_robot(index: int) -> void:
	super.select_demo_robot(index)
	selected_route_seconds = 5.0
	queue_redraw()

func should_draw_routes() -> bool:
	return (layout_mode and route_visible) or selected_route_seconds > 0

func path_visible_for(start: Vector2) -> bool:
	if layout_mode:
		return route_visible
	if selected_route_seconds <= 0:
		return false
	var role := int(robots[selected_index].role)
	return role == ROLE_HAUL and start.is_equal_approx(salvage_port()) or role == ROLE_CRAFT and start.is_equal_approx(warehouse_supply_port())

func paint_path(start: Vector2, target: Vector2, color: Color) -> void:
	if path_visible_for(start):
		super.paint_path(start, target, color)

func paint_living_ground() -> void:
	if living_texture != null:
		draw_texture_rect(living_texture, LIVING_AREA.grow(10), false)

func paint_lab() -> void:
	paint_piece(3, LAB + Vector2(0, 64), Vector2(153, 124), Color.WHITE if power_restored else Color("b9b7a8"))
	draw_style_box(styled(Color(0.03, 0.07, 0.09, 0.8), Color("657f80"), 3), Rect2(LAB + Vector2(-33, -65), Vector2(66, 23)))
	text_at(LAB + Vector2(-24, -49), "연구실", 12, Color("dfded0"))
	if power_restored:
		draw_circle(LAB + Vector2(13, 24), 13, Color(0.2, 0.85, 1, 0.16))
	if lab_emits_signal():
		for i in range(3):
			var phase := fmod(render_clock * 0.4 + i / 3.0, 1.0)
			draw_arc(LAB + Vector2(30, -14), 8 + phase * 24, -PI * 0.92, -PI * 0.08, 24, Color(0.4, 0.92, 1, 0.9 * (1 - phase)), 2, true)
	if lab_info_seconds > 0:
		paint_tag("연구실 · 전력 상태", "전력 연결됨" if power_restored else "예비 전력으로 가동 중", Vector2(244, 475), Color("8dd9dd"))

func lab_emits_signal() -> bool:
	return transmitter_restored

func _unhandled_input(event: InputEvent) -> void:
	if event_key.is_empty() and not storage_layer.visible and not layout_mode and not completion_dialog.visible and not restart_dialog.visible and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var point := get_global_mouse_position()
		if Rect2(LAB + Vector2(-76, -56), Vector2(152, 120)).has_point(point):
			lab_info_seconds = 6.0
			get_viewport().set_input_as_handled()
			queue_redraw()
			return
		lab_info_seconds = 0
		for index in range(robots.size()):
			if point.distance_to(robots[index].pos) < 26:
				select_demo_robot(index)
				demo_tabs.current_tab = 0
				get_viewport().set_input_as_handled()
				return
	super._unhandled_input(event)

func road_mask(cell: Vector2i) -> int:
	var mask := 0
	var neighbours := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
	for index in range(4):
		if roads.has(cell + neighbours[index]):
			mask |= 1 << index
	return mask

func road_patches(mask: int) -> Array[Rect2]:
	var edges := [-20.0, -ROAD_HALF_WIDTH, ROAD_HALF_WIDTH, 20.0]
	var cells: Array[Vector2i] = [Vector2i(1, 1)]
	for index in range(4):
		if mask & (1 << index):
			cells.append([Vector2i(1, 0), Vector2i(2, 1), Vector2i(1, 2), Vector2i(0, 1)][index])
	var patches: Array[Rect2] = []
	for cell in cells:
		patches.append(Rect2(edges[cell.x], edges[cell.y], edges[cell.x + 1] - edges[cell.x], edges[cell.y + 1] - edges[cell.y]))
	return patches

func paint_road(cell: Vector2i) -> void:
	if road_tiles.is_empty():
		return
	var texture := road_tiles[0].atlas
	# Sample one common opaque pavement region, never resize independent junction art.
	var source := Rect2(texture.get_size() * Vector2(0.21, 0.04), texture.get_size() * Vector2(0.08, 0.40))
	var patches := road_patches(road_mask(cell))
	var center := cell_center(cell)
	for patch in patches:
		var uv := Rect2(source.position + (patch.position + Vector2(20, 20)) / 40 * source.size, patch.size / 40 * source.size)
		draw_texture_rect_region(texture, Rect2(center + patch.position, patch.size), uv)
	# Outline only exposed edges; adjoining patches and neighbouring tiles share exact seams.
	for patch in patches:
		var corners := [patch.position, Vector2(patch.end.x, patch.position.y), patch.end, Vector2(patch.position.x, patch.end.y)]
		for index in range(4):
			var a: Vector2 = corners[index]
			var b: Vector2 = corners[(index + 1) % 4]
			var midpoint := (a + b) / 2
			if absf(midpoint.x) >= 19.99 or absf(midpoint.y) >= 19.99:
				continue
			var outward: Vector2 = [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT][index]
			var exposed := true
			for other in patches:
				if other.has_point(midpoint + outward * 0.1):
					exposed = false
					break
			if exposed:
				draw_line(center + a, center + b, Color("3f4038"), 2, true)
				draw_line(center + a, center + b, Color("9f9477"), 0.7, true)
