extends "res://visual_game.gd"

var route_cache: Dictionary = {}
var route_hint: Label
var facility_locked := true

func _ready() -> void:
	super._ready()
	WORKSHOP = Vector2(600, 540)
	for robot in robots:
		robot.pos = miner_port(robot) if robot.role == ROLE_MINE else (salvage_port() if robot.role == ROLE_HAUL else workshop_port(robot))
		robot.state = ""
		rebot_route(robot)
	rebuild_navigation()
	invalidate_routes()
	message = "시설은 남아 있던 위치에 고정됩니다. 밝은 화살표 길을 따라 도로를 놓아 우회를 줄여보세요."
	update_ui()

func rebot_route(robot: Dictionary) -> void:
	robot.erase("route")
	robot.erase("route_target")
	robot.erase("route_revision")

func add_robot(role: int) -> void:
	super.add_robot(role)
	var robot: Dictionary = robots.back()
	robot.pos = miner_port(robot) if role == ROLE_MINE else (salvage_port() if role == ROLE_HAUL else workshop_port(robot))

func miner_port(_robot: Dictionary) -> Vector2:
	return Vector2(100, 340)

func salvage_port() -> Vector2:
	return Vector2(220, 340)

func warehouse_port(_robot: Dictionary) -> Vector2:
	return warehouse_supply_port()

func warehouse_supply_port() -> Vector2:
	return WAREHOUSE + Vector2(-60, 60)

func workshop_port(_robot: Dictionary) -> Vector2:
	return WORKSHOP + Vector2(-60, 80)

func solid_footprints(warehouse: Vector2, workshop: Vector2) -> Array[Rect2]:
	return [Rect2(MINE + Vector2(-80, -80), Vector2(160, 114)), Rect2(warehouse + Vector2(-72, -98), Vector2(144, 132)), Rect2(workshop + Vector2(-72, -94), Vector2(144, 132)), Rect2(LAB + Vector2(-68, -55), Vector2(136, 112))]

func stamp_buildings(grid: AStarGrid2D, warehouse: Vector2, workshop: Vector2) -> void:
	for x in range(WALK_REGION.position.x, WALK_REGION.end.x):
		for y in range(WALK_REGION.position.y, WALK_REGION.end.y):
			var cell := Vector2i(x, y)
			for footprint in solid_footprints(warehouse, workshop):
				if footprint.grow(14).has_point(cell_center(cell)):
					grid.set_point_solid(cell, true)

func rebuild_navigation() -> void:
	super.rebuild_navigation()
	stamp_buildings(navigation, WAREHOUSE, WORKSHOP)
	route_cache.clear()

func empty_terrain_grid() -> AStarGrid2D:
	var grid := AStarGrid2D.new()
	grid.region = WALK_REGION
	grid.cell_size = Vector2(CELL, CELL)
	grid.offset = Vector2(20, 20)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.update()
	stamp_buildings(grid, WAREHOUSE, WORKSHOP)
	return grid

func append_axis(cells: Array[Vector2i], target: Vector2i) -> void:
	var current: Vector2i = cells.back()
	while current != target:
		if current.x != target.x:
			current.x += signi(target.x - current.x)
		else:
			current.y += signi(target.y - current.y)
		cells.append(current)

func simple_grid_path(grid: AStarGrid2D, from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var best: Array[Vector2i] = []
	var best_score := INF
	for axis in range(2):
		var low := WALK_REGION.position.y if axis == 0 else WALK_REGION.position.x
		var high := WALK_REGION.end.y if axis == 0 else WALK_REGION.end.x
		for lane in range(low, high):
			var cells: Array[Vector2i] = [from]
			if axis == 0:
				append_axis(cells, Vector2i(from.x, lane))
				append_axis(cells, Vector2i(to.x, lane))
			else:
				append_axis(cells, Vector2i(lane, from.y))
				append_axis(cells, Vector2i(lane, to.y))
			append_axis(cells, to)
			var valid := true
			var bends := 0
			for i in range(cells.size()):
				if not WALK_REGION.has_point(cells[i]) or grid.is_point_solid(cells[i]):
					valid = false
					break
				if i > 1 and cells[i] - cells[i - 1] != cells[i - 1] - cells[i - 2]:
					bends += 1
			var score := cells.size() + bends * 0.05
			if valid and score < best_score:
				best = cells
				best_score = score
	if best.is_empty():
		best.assign(grid.get_id_path(from, to))
	return best

func world_path(grid: AStarGrid2D, start: Vector2, finish: Vector2) -> PackedVector2Array:
	var from := world_cell(start)
	var to := world_cell(finish)
	if not WALK_REGION.has_point(from) or not WALK_REGION.has_point(to) or grid.is_point_solid(from) or grid.is_point_solid(to):
		return PackedVector2Array()
	var reverse := from.x > to.x or from.x == to.x and from.y > to.y
	var a := to if reverse else from
	var b := from if reverse else to
	var key := "%s:%s" % [a, b]
	var cells: Array[Vector2i]
	if grid == navigation and route_cache.has(key):
		cells.assign(route_cache[key])
	else:
		cells = simple_grid_path(grid, a, b)
		if grid == navigation:
			route_cache[key] = cells.duplicate()
	if reverse:
		cells.reverse()
	var result := PackedVector2Array()
	for cell in cells:
		result.append(cell_center(cell))
	if result.size() > 1:
		var ahead := result[1] - result[0]
		if absf((start - result[0]).cross(ahead)) < 0.01 and (start - result[0]).dot(ahead) >= 0:
			result.remove_at(0)
	if not result.is_empty() and not result[result.size() - 1].is_equal_approx(finish):
		result.append(finish)
	return result

func route_between(start: Vector2, finish: Vector2) -> PackedVector2Array:
	return world_path(navigation, start, finish)

func clear_distance(start: Vector2, target: Vector2) -> float:
	return path_distance(world_path(empty_terrain_grid(), start, target), start)

func work_points(warehouse: Vector2, workshop: Vector2) -> Array[Vector2]:
	var points: Array[Vector2] = [miner_port({}), salvage_port(), warehouse + Vector2(-60, 60), workshop + Vector2(-60, 80)]
	for robot in robots:
		points.append(robot.pos)
	return points

func create_ui() -> void:
	super.create_ui()
	demo_tabs.set_tab_title(1, "도로")
	demo_tabs.set_tab_title(2, "시설 복구")
	demo_tabs.set_tab_title(3, "저장·기록")
	for child in plans.get_children():
		if child is Button and (child.text.contains("창고 이동") or child.text.contains("작업장 이동")):
			child.hide()
		elif child is Button:
			child.text = child.text.replace("도로 포장 / 정비 자재 1 → 드래그", "도로 깔기 → 화살표 길에 드래그").replace("도로 철거 / 정비 자재 환불 → 드래그", "도로 지우기 → 자재 돌려받기").replace("동선 표시 켜기 / 끄기", "왕복 이동 경로 표시 / 숨기기")
	for child in projects.get_children():
		if child is Button:
			child.text = child.text.replace("초기 잔해 철거 → 지도 클릭 / 부품 2", "막힌 길 치우기 → 잔해 클릭 · 부품 2")
	route_hint = label(plans, "건물은 옮길 수 없습니다. 남아 있는 시설 사이의 길을 고치세요.\n금색: 고철 왕복 / 청록: 제작 왕복\n표시된 바닥 지점이 실제 작업 위치입니다.", 13, Color("a8d9df"))

func update_ui() -> void:
	super.update_ui()
	if demo_layout != null:
		demo_layout.text = "도로 편집 완료 / 작업 재개" if layout_mode else "도로 편집 / 작업 일시정지"
		next_action_button.text = "다음 할 일: " + ("완료 기록 보기" if demo_finished else ("시설 복구 탭 확인" if total_parts >= 12 else ("도로 탭에서 우회로 포장" if total_parts > 0 else "첫 고철과 부품 생산 관찰")))
		demo_goal.text = demo_goal.text.replace("도로와 창고 위치로 우회를 줄이세요.", "도로 탭에서 화살표 길을 포장하세요.")

func choose_building(_kind: int) -> void:
	message = "현재 인력과 자원으로 시설을 옮길 수 없습니다. 도로를 정비하세요."
	update_ui()

func place_building(_kind: int, _point: Vector2) -> bool:
	return false

func restore_layout() -> void:
	choose_building(0)

func apply_compact_layout() -> void:
	choose_building(0)

func haul_distance() -> float:
	return path_distance(route_between(salvage_port(), warehouse_supply_port()), salvage_port())

func craft_distance() -> float:
	return path_distance(route_between(warehouse_supply_port(), workshop_port({})), warehouse_supply_port())

func toggle_layout() -> void:
	layout_mode = not layout_mode
	moving_building = 0
	message = "도로 깔기를 누른 뒤 화살표 길에 드래그하세요." if layout_mode else "작업 재개. 같은 왕복 경로를 따라 운반합니다."
	update_ui()

func can_build_road(cell: Vector2i) -> bool:
	return super.can_build_road(cell) and not navigation.is_point_solid(cell)

func route_timing() -> Dictionary:
	var start := salvage_port()
	var target := warehouse_supply_port()
	var direct := clear_distance(start, target)
	var route := route_between(start, target)
	var detour := path_distance(route, start)
	var factor := maxf(1, detour / maxf(1, direct))
	var seconds := 0.0
	var previous := start
	for point in route:
		var length := previous.distance_to(point)
		var count := maxi(1, ceili(length / 4))
		for index in range(count):
			var cell := world_cell(previous.lerp(point, (index + 0.5) / count))
			seconds += length / count / (100 * (factor if roads.has(cell) else 1.0))
		previous = point
	return {"direct": direct / 100, "detour": detour / 100, "current": seconds}

func paint_path(start: Vector2, target: Vector2, color: Color) -> void:
	var path := route_between(start, target)
	var previous := start
	for point in path:
		var distance := previous.distance_to(point)
		if distance > 0.1:
			draw_line(previous, point, Color(0.02, 0.04, 0.04, 0.75), 9, true)
			draw_line(previous, point, Color(color, 0.8), 2.5, true)
			var dir := previous.direction_to(point)
			var side := Vector2(-dir.y, dir.x)
			var count := maxi(1, int(distance / 36))
			for i in range(count):
				var p := previous.lerp(point, (i + 0.5) / count)
				for sign in [-1, 1]:
					var q: Vector2 = p + side * 5 * sign
					var d: Vector2 = dir * sign
					draw_polyline(PackedVector2Array([q - d * 4 + side * 3, q, q - d * 4 - side * 3]), Color(color, 0.95 if sign == 1 else 0.5), 1.5, true)
		previous = point
	for p in [start, target]:
		draw_rect(Rect2(p - Vector2(15, 9), Vector2(30, 18)), Color(0.03, 0.12, 0.15, 0.85))
		draw_rect(Rect2(p - Vector2(15, 9), Vector2(30, 18)), color, false, 2)

func valid_campaign(state: Dictionary) -> bool:
	if not super.valid_campaign(state):
		return false
	return state.base.world.WAREHOUSE == Vector2(600, 280) and state.base.world.WORKSHOP == Vector2(600, 540)
