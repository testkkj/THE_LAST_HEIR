extends "res://main.gd"

# A finite campaign layer; legacy simulations remain available in their scripts.
var demo_tabs: TabContainer
var demo_info: Label
var demo_goal: Label
var demo_message: Label
var demo_robot_select: OptionButton
var demo_robot_info: Label
var demo_layout: Button
var demo_build: Button
var demo_road_info: Label
var ops: VBoxContainer
var plans: VBoxContainer
var projects: VBoxContainer
var journal: VBoxContainer
var dev_controls: Control
var milestone_label: Label
var clearance_unlocked := false
var clearance_button: Button
var power_restored := false
var power_button: Button
var transmitter_restored := false
var transmitter_button: Button
var demo_finished := false
var free_play := false
var completion_record: Dictionary = {}
var all_travel_distance := 0.0
var completion_dialog: AcceptDialog
var restart_dialog: ConfirmationDialog
const CAMPAIGN_STAGE := "060"
const PREVIOUS_DEMO_STAGE := "059"
const DEMO_SAVE := "user://last_heir_demo_v060.dat"
const DEMO_AUTO := "user://last_heir_demo_v060_auto.dat"
const DEMO_FIELDS := ["clearance_unlocked", "power_restored", "transmitter_restored", "demo_finished", "all_travel_distance", "completion_record", "story_seen", "story_log", "checkpoint_times", "used_test_speed", "road_materials", "road_budget"]
var demo_auto_timer := 0.0
var demo_import_select: OptionButton
var story_seen: Array = []
var story_log: Array = []
var story_label: Label
var humanity_demo_label: Label
var demo_progress: ProgressBar
var next_action_button: Button
var checkpoint_times: Dictionary = {}
var used_test_speed := false
var checkpoint_label: Label
var road_budget := 12
var road_materials := 12
const INITIAL_DEBRIS := [Vector2i(8, 7), Vector2i(8, 8)]

func _ready() -> void:
	super._ready()
	WAREHOUSE = Vector2(600, 280)
	WORKSHOP = Vector2(600, 450)
	debris.assign(INITIAL_DEBRIS)
	rebuild_navigation()
	invalidate_routes()
	message = "회수장과 창고 사이의 잔해를 돌아갑니다. 먼저 생산을 관찰하세요."
	say_once("start", "남자: 남은 장비부터 살려보자. / AI: 회수·운반·제작 순서로 연결하겠습니다.")
	update_ui()

func create_ui() -> void:
	super.create_ui()
	for child in get_children():
		if child is Control:
			child.hide()
	var panel := PanelContainer.new()
	panel.position = Vector2(FIELD_W, 0)
	panel.size = Vector2(SIDE_W, FIELD_H)
	panel.theme = ui_theme
	add_child(panel)
	var margin := MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 12)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)
	label(column, "THE LAST HEIR · 거점 복구", 21, COL_CYAN)
	demo_info = label(column, "", 16)
	demo_goal = label(column, "", 14, COL_GOLD)
	demo_progress = ProgressBar.new()
	demo_progress.custom_minimum_size = Vector2(0, 12)
	demo_progress.max_value = 5
	demo_progress.show_percentage = false
	column.add_child(demo_progress)
	next_action_button = action_button(column, "다음 목표 위치 보기", show_next_action)
	demo_layout = action_button(column, "배치 시작 / 완료", toggle_layout)
	action_button(column, "정지 / 재개 (P)", toggle_manual_pause)
	demo_tabs = TabContainer.new()
	demo_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(demo_tabs)
	ops = demo_column("로봇")
	demo_robot_select = OptionButton.new()
	demo_robot_select.item_selected.connect(select_demo_robot)
	ops.add_child(demo_robot_select)
	demo_robot_info = label(ops, "", 14)
	var roles := HBoxContainer.new()
	ops.add_child(roles)
	for role in range(3):
		action_button(roles, ["회수", "운반", "제작"][role], change_role.bind(role))
	demo_build = action_button(ops, "추가 로봇", build_robot)
	plans = demo_column("배치")
	action_button(plans, "창고 이동 → 지도 클릭", choose_building.bind(1))
	action_button(plans, "작업장 이동 → 지도 클릭", choose_building.bind(2))
	action_button(plans, "도로 포장 / 정비 자재 1 → 드래그", choose_road.bind(5))
	action_button(plans, "도로 철거 / 정비 자재 환불 → 드래그", choose_road.bind(6))
	action_button(plans, "동선 표시 켜기 / 끄기", toggle_routes)
	demo_road_info = label(plans, "", 13, COL_CYAN)
	projects = demo_column("복구")
	label(projects, "거점의 설비를 차례로 복구합니다.", 15)
	milestone_label = label(projects, "", 15, COL_GOLD)
	clearance_button = action_button(projects, "철거 기술 확보 / 부품 4", unlock_clearance)
	action_button(projects, "초기 잔해 철거 → 지도 클릭 / 부품 2", choose_debris.bind(4))
	power_button = action_button(projects, "독립 전력 복구 / 부품 8", restore_power)
	transmitter_button = action_button(projects, "통신기 복구·첫 신호 송신 / 부품 12", restore_transmitter)
	label(projects, "선택 활동 · 남겨진 흔적의 첫걸음", 16, COL_CYAN)
	humanity_demo_label = label(projects, "", 13)
	action_button(projects, "첫 로봇에게 이름 붙이기", give_name)
	action_button(projects, "작은 화단 돌보기", care_flower)
	journal = demo_column("기록")
	action_button(journal, "진행 저장", save_campaign)
	action_button(journal, "진행 불러오기", load_campaign)
	action_button(journal, "자동 저장 복구", recover_demo_auto)
	demo_import_select = OptionButton.new()
	for version in range(int(CAMPAIGN_STAGE) - 1, 52, -1):
		demo_import_select.add_item("v0.%d 진행 저장" % version, version)
	journal.add_child(demo_import_select)
	action_button(journal, "선택한 이전 진행 저장 가져오기", import_selected_demo)
	label(journal, "새 진행 구조는 v0.53부터 저장합니다.\nv0.40 이전 본편 저장은 원본 프로젝트에서 보존됩니다.", 12, COL_DIM)
	action_button(journal, "새 게임 시작 / 현재 진행 초기화", request_demo_restart)
	demo_message = label(journal, "", 14)
	story_label = label(journal, "", 13, COL_CYAN)
	checkpoint_label = label(journal, "", 13, COL_GOLD)
	label(journal, "일반 진행은 1배속입니다. 도로 편집 중에는 생산이 멈춥니다.\nEsc: 배치 도구 취소 / P: 수동 정지", 13, COL_DIM)
	dev_controls = HBoxContainer.new()
	journal.add_child(dev_controls)
	for rate in [1, 2, 4]:
		action_button(dev_controls, "검사용 %d배" % rate, set_play_speed.bind(rate))
	dev_controls.hide()
	completion_dialog = AcceptDialog.new()
	completion_dialog.title = "THE LAST HEIR · 데모 완료"
	completion_dialog.ok_button_text = "거점 계속 운영"
	completion_dialog.confirmed.connect(continue_demo)
	completion_dialog.canceled.connect(continue_demo)
	add_child(completion_dialog)
	restart_dialog = ConfirmationDialog.new()
	restart_dialog.title = "새 게임 시작"
	restart_dialog.dialog_text = "현재 화면의 진행과 실적을 초기화할까요? 저장 파일은 그대로 둡니다."
	restart_dialog.ok_button_text = "새로 시작"
	restart_dialog.cancel_button_text = "취소"
	restart_dialog.confirmed.connect(restart_demo)
	add_child(restart_dialog)
	refresh_demo_robots()

func demo_column(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	demo_tabs.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	scroll.add_child(col)
	return col

func refresh_demo_robots() -> void:
	if demo_robot_select == null:
		return
	demo_robot_select.clear()
	for row in robots:
		demo_robot_select.add_item("로봇 %02d" % row.id)
	demo_robot_select.select(selected_index)

func select_demo_robot(index: int) -> void:
	selected_index = index
	update_ui()

func change_role(role: int) -> void:
	if role < 0 or role > 2:
		return
	var old_role := int(robots[selected_index].role)
	var count := 0
	for row in robots:
		if int(row.role) == old_role:
			count += 1
	if role != old_role and count <= 1:
		message = "회수·운반·제작을 최소 1대씩 남겨야 합니다. 지원 로봇으로 분담을 바꾸세요."
		update_ui()
		return
	super.change_role(role)

func update_ui() -> void:
	if demo_info == null:
		return
	demo_info.text = "회수장 %d · 창고 고철 %d · 부품 %d\n경과 %02d:%02d · 생산 %d개" % [mine_stock, stored_scrap, stored_parts, int(elapsed) / 60, int(elapsed) % 60, total_parts]
	demo_goal.text = "첫 목표: 회수 → 운반 → 제작으로 부품 생산"
	demo_layout.text = "도로 편집 완료 / 생산 재개" if layout_mode else "배치 시작 / 생산 정지"
	demo_build.text = "로봇 추가 / 고철 6 + 부품 3 (%d대)" % robots.size()
	ui_set(demo_build,"disabled",robots.size() >= ROBOT_LIMIT or stored_scrap < 6 or stored_parts < 3)
	demo_build.text = "지원 로봇 / 전력 복구·생산 20개 후 (%d/4)\n고철 6 + 부품 3" % robots.size()
	ui_set(demo_build,"disabled",robots.size() >= 4 or not power_restored or total_parts < 20 or stored_scrap < 6 or stored_parts < 3)
	if demo_robot_select.item_count != robots.size():
		refresh_demo_robots()
	demo_robot_select.select(selected_index)
	var r: Dictionary = robots[selected_index]
	demo_robot_info.text = "%02d호 · %s · %s\n적재 %d · 완성 작업 %d" % [r.id, ["회수", "운반", "제작"][int(r.role)], status_name(r.state), r.carried, r.done]
	demo_road_info.text = "도로 %d칸 · 남은 정비 자재 %d/%d\n생산 고철과 별도 · 철거 시 정비 자재 환불\n운반 경로 %.0fpx · 제작 경로 %.0fpx" % [roads.size(), road_materials, road_budget, haul_distance(), craft_distance()]
	var timing := route_timing()
	demo_road_info.text += "\n\n운반 편도 예상 (레벨 1)\n직선 %.1f초 / 비포장 우회 %.1f초\n현재 포장 %.1f초\n도로는 우회 손실만 보정합니다." % [timing.direct, timing.detour, timing.current]
	demo_message.text = message
	if checkpoint_label != null:
		checkpoint_label.text = "이번 복구 기록%s" % (" · 검사용 배속 사용" if used_test_speed else " · 일반 속도")
		for key in checkpoint_times:
			checkpoint_label.text += "\n%s: %02d:%02d" % [key, int(checkpoint_times[key]) / 60, int(checkpoint_times[key]) % 60]
	if demo_progress != null:
		demo_progress.value = int(total_parts > 0) + int(clearance_unlocked) + int(remaining_initial_debris() == 0) + int(power_restored) + int(transmitter_restored)
		next_action_button.text = "다음 목표: " + ("완료 기록 보기" if demo_finished else ("복구 탭에서 진행" if total_parts >= 12 else ("배치 탭에서 우회로 개선" if total_parts > 0 else "로봇의 첫 작업 관찰")))
	if humanity_demo_label != null:
		humanity_demo_label.text = "이름 %s / 화단 %s\n선택 활동이며 생산 보상·클리어 조건은 없습니다.\n본편 남겨진 흔적 전체 진행과는 별개의 체험입니다." % ["완료" if named_robot else "미완료", "완료" if flower_saved else "미완료"]
	if story_label != null:
		story_label.text = "함께 남긴 기록\n" + "\n\n".join(story_log)
	if transmitter_button != null:
		ui_set(transmitter_button,"disabled",transmitter_restored or not power_restored or stored_parts < 12)
		transmitter_button.text = "첫 신호 송신 완료" if transmitter_restored else "통신기 복구·첫 신호 / 전력 복구 후 · 부품 12"
	if power_button != null:
		ui_set(power_button,"disabled",power_restored or remaining_initial_debris() > 0 or stored_parts < 8)
		power_button.text = "독립 전력 복구 완료" if power_restored else "독립 전력 / 직선 개통 후 · 부품 8"
	if clearance_button != null:
		ui_set(clearance_button,"disabled",clearance_unlocked or total_parts < 12 or stored_parts < 4)
		clearance_button.text = "철거 기술 확보 완료" if clearance_unlocked else "철거 기술 / 누적 12개부터 · 부품 4"
	if milestone_label != null:
		milestone_label.text = "거점 복구 순서\n%s 첫 부품 생산\n%s 누적 부품 12개 확보\n%s 초기 잔해 2칸 철거" % ["✓" if total_parts > 0 else "□", "✓" if total_parts >= 12 else "□", "✓" if remaining_initial_debris() == 0 else "□"]
		milestone_label.text += "\n%s 독립 전력 복구\n%s 첫 신호 송신" % ["✓" if power_restored else "□", "✓" if transmitter_restored else "□"]
		demo_goal.text = demo_next_goal()

func _process(delta: float) -> void:
	if not get_tree().root.has_meta("test_no_auto_save"):
		tick_campaign_auto(minf(delta, 0.1))
	if demo_finished and not free_play:
		return
	if layout_mode or manual_pause or help_dialog.visible or reset_dialog.visible or restart_dialog.visible:
		queue_redraw()
		return
	update_production_effects(delta)
	for repeat in range(play_speed):
		simulation_step(minf(delta, 0.1))
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_4:
			demo_tabs.current_tab = int(event.keycode - KEY_1)
			return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8:
		dev_controls.visible = not dev_controls.visible
		if not dev_controls.visible:
			play_speed = 1
		return
	super._unhandled_input(event)
	refresh_demo_robots()

func _draw() -> void:
	super._draw()
	draw_rect(Rect2(24, 24, 710, 99), COL_BG)
	text_at(Vector2(30, 48), "거점 001 · 첫 복구", 23, COL_CYAN)
	text_at(Vector2(30, 78), "잔해에서 부품을 만들고 거점을 다시 가동하세요.", 16)
	text_at(Vector2(30, 107), "생산 정지 · 도로 편집 완료로 재개" if layout_mode else ("일시정지 · P로 재개" if manual_pause else ("검사용 %d배속" % play_speed if play_speed > 1 else "일반 진행 1배속")), 13, COL_GOLD)
	draw_rect(Rect2(MINE + Vector2(-75, -102), Vector2(150, 40)), COL_BG)
	text_at(MINE + Vector2(-68, -82), "폐설비 회수장", 17)
	draw_circle(LAB + Vector2(50, 20), 8, COL_CYAN if power_restored else Color("4a4a4a"))
	var human := LAB + Vector2(-94, 55)
	draw_circle(human + Vector2(0, -14), 7, Color("d8b99b"))
	draw_line(human + Vector2(0, -5), human + Vector2(0, 13), Color("aaa799"), 10)
	draw_line(human + Vector2(-4, 12), human + Vector2(-7, 23), COL_DIM, 4)
	draw_line(human + Vector2(4, 12), human + Vector2(7, 23), COL_DIM, 4)
	text_at(human + Vector2(-14, 40), "남자", 12)
	var ai := LAB + Vector2(94, 55)
	draw_arc(ai, 14, 0, TAU, 24, COL_CYAN, 2)
	draw_circle(ai, 6, COL_CYAN)
	text_at(ai + Vector2(-8, 40), "AI", 12)
	draw_rect(Rect2(24, 677, 710, 60), COL_BG)
	text_at(Vector2(30, 699), "회수 → 운반 → 건설·제작 → 잔해 철거 → 독립 전력 → 첫 신호", 14, COL_CYAN)
	text_at(Vector2(30, 722), message.left(48) + ("…" if message.length() > 48 else ""), 13)

func choose_debris(tool: int) -> void:
	if tool != 4 or not clearance_unlocked:
		message = "복구 탭에서 철거 기술을 먼저 확보하세요."
		update_ui()
		return
	layout_mode = true
	moving_building = 4
	message = "잔해를 클릭하세요. 부품 2개를 쓰며, 도로 편집 완료로 생산을 재개합니다."
	update_ui()

func edit_debris(cell: Vector2i, removing: bool) -> bool:
	if not removing or not clearance_unlocked or stored_parts < 2 or not INITIAL_DEBRIS.has(cell) or not debris.has(cell):
		message = "철거 불가: 철거 기술·부품 2개·초기 잔해 칸을 확인하세요."
		return false
	if not super.edit_debris(cell, true):
		return false
	stored_parts -= 2
	if remaining_initial_debris() == 0:
		note_checkpoint("직선 개통")
	message = "잔해 철거 완료. 직선 개통까지 %d칸 남았습니다." % remaining_initial_debris()
	update_ui()
	return true

func clear_debris() -> void:
	message = "일괄 철거는 사용할 수 없습니다."

func rebuild_navigation() -> void:
	super.rebuild_navigation()
	# Roads compensate an obstruction; they never attract a longer route.
	for x in range(WALK_REGION.position.x, WALK_REGION.end.x):
		for y in range(WALK_REGION.position.y, WALK_REGION.end.y):
			navigation.set_point_weight_scale(Vector2i(x, y), 1.0)

func path_distance(points: PackedVector2Array, start: Vector2) -> float:
	var distance := 0.0
	var before := start
	for point in points:
		distance += before.distance_to(point)
		before = point
	return distance

func clear_distance(start: Vector2, target: Vector2) -> float:
	var grid := AStarGrid2D.new()
	grid.region = WALK_REGION
	grid.cell_size = Vector2(CELL, CELL)
	grid.offset = Vector2(20, 20)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.update()
	var route := grid.get_point_path(world_cell(start), world_cell(target))
	if not route.is_empty():
		route.append(target)
	return path_distance(route, start)

func approach(r: Dictionary, target: Vector2, delta: float) -> bool:
	if r.get("route_target", Vector2.INF) != target or int(r.get("route_revision", -1)) != navigation_revision:
		var direct := clear_distance(r.pos, target)
		var detour := path_distance(route_between(r.pos, target), r.pos)
		r["demo_road_factor"] = maxf(1.0, detour / maxf(1.0, direct))
	var before := travel_distance
	var arrived := super.approach(r, target, delta)
	all_travel_distance += maxf(0, travel_distance - before)
	return arrived

func road_speed_factor(r: Dictionary, _target: Vector2) -> float:
	return float(r.get("demo_road_factor", 1.0))

func route_timing() -> Dictionary:
	var start := MINE + Vector2(70, 0)
	var target: Vector2 = WAREHOUSE + Vector2(-74, 46)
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

func build_robot() -> void:
	if robots.size() >= 4 or not power_restored or total_parts < 20:
		message = "지원 로봇은 전력 복구·누적 부품 20개 이후 총 4대까지만 운용합니다."
		return
	super.build_robot()
	refresh_demo_robots()

func upgrade_selected_robot() -> void:
	message = "데모의 로봇 레벨은 1로 고정합니다. 동선과 작업 분담을 개선하세요."

func upgrade_all_robots() -> bool:
	return false

func remaining_initial_debris() -> int:
	var count := 0
	for cell in INITIAL_DEBRIS:
		if debris.has(cell):
			count += 1
	return count

func demo_next_goal() -> String:
	if transmitter_restored:
		return "거점 001 가동 완료 · 첫 신호를 보냈습니다"
	if total_parts == 0:
		return "1/4 첫 부품 생산 · 회수→운반→제작"
	if total_parts < 12:
		return "2/4 철거 준비 · 누적 부품 %d/12 · 우회로를 정비하세요" % total_parts
	if remaining_initial_debris() > 0:
		return "3/4 초기 잔해 철거 · 남은 %d칸" % remaining_initial_debris()
	return "4/4 거점 전력과 통신 복구"

func unlock_clearance() -> bool:
	if clearance_unlocked or total_parts < 12 or stored_parts < 4:
		return false
	stored_parts -= 4
	clearance_unlocked = true
	note_checkpoint("철거 기술")
	say_once("clearance", "AI: 철거 절차를 계산했습니다. / 남자: 좋아. 이제 돌아가지 않아도 되겠네.")
	message = "철거 기술을 확보했습니다. 초기 잔해를 제거할 준비가 됐습니다."
	update_ui()
	return true

func restore_power() -> bool:
	if power_restored or not clearance_unlocked or remaining_initial_debris() > 0 or stored_parts < 8:
		return false
	stored_parts -= 8
	power_restored = true
	note_checkpoint("전력 복구")
	say_once("power", "남자: 불이 들어왔네. / AI: 이 거점은 이제 외부 전력 없이 가동할 수 있습니다.")
	message = "독립 전력이 복구됐습니다. 이제 통신 설비를 연결할 수 있습니다."
	update_ui()
	return true

func restore_transmitter() -> bool:
	if transmitter_restored or not power_restored or stored_parts < 12:
		return false
	stored_parts -= 12
	transmitter_restored = true
	note_checkpoint("첫 신호")
	message = "첫 신호를 송신했습니다. 거점 001이 다시 가동됩니다."
	finish_demo()
	update_ui()
	return true

func simulation_step(delta: float) -> void:
	if demo_finished and not free_play:
		return
	super.simulation_step(delta)
	if total_parts > 0:
		note_checkpoint("첫 부품")
		say_once("first", "AI: 첫 부품을 완성했습니다. / 남자: 됐다. 일단 하나는 됐어.")

func finish_demo() -> void:
	if demo_finished:
		return
	demo_finished = true
	say_once("signal", "AI: 첫 신호를 보냈습니다. / 남자: 그래. 오늘은 여기까지 해낸 거야.")
	completion_record = {"time": elapsed, "parts": total_parts, "distance": all_travel_distance, "roads": roads.size(), "robots": robots.size()}
	completion_record["test_speed"] = used_test_speed
	completion_dialog.dialog_text = "거점 001 가동 완료 — 첫 신호 송신\n\n소요 시간 %02d:%02d\n누적 부품 %d개 · 로봇 %d대\n도로 %d칸 · 전체 이동 %.0fpx\n\n이 거점에서 인간과 AI의 재건이 시작됩니다." % [int(elapsed) / 60, int(elapsed) % 60, total_parts, robots.size(), roads.size(), all_travel_distance]
	completion_dialog.popup_centered(Vector2i(500, 280))
	if used_test_speed:
		completion_dialog.dialog_text += "\n\n검사용 배속을 사용한 기록입니다."

func continue_demo() -> void:
	free_play = true
	completion_dialog.hide()

func request_demo_restart() -> void:
	restart_dialog.popup_centered(Vector2i(460, 190))

func restart_demo() -> Node2D:
	var fresh = get_script().new()
	var tree := get_tree()
	process_mode = Node.PROCESS_MODE_DISABLED
	tree.root.add_child(fresh)
	if tree.current_scene == self:
		tree.current_scene = fresh
	queue_free()
	return fresh

func campaign_snapshot() -> Dictionary:
	var progress := {}
	for field in DEMO_FIELDS:
		progress[field] = get(field)
	return {"campaign_version": 1, "base": make_snapshot(), "campaign": progress}

func valid_campaign(state: Dictionary) -> bool:
	if state.get("campaign_version") != 1 or not state.get("base") is Dictionary or not state.get("campaign") is Dictionary:
		return false
	if not validate_snapshot(state.base):
		return false
	var data: Dictionary = state.campaign
	if not data.has_all(DEMO_FIELDS):
		return false
	if not data.road_materials is int or not data.road_budget is int or data.road_materials < 0 or data.road_budget < 9 or data.road_budget > 252 or data.road_materials + state.base.roads.size() != data.road_budget:
		return false
	if not data.used_test_speed is bool or not data.checkpoint_times is Dictionary or data.checkpoint_times.size() > 8:
		return false
	for key in data.checkpoint_times:
		if not key is String or key.length() > 40 or not SaveData.number_between(data.checkpoint_times[key], 0, state.base.world.elapsed):
			return false
	for field in ["clearance_unlocked", "power_restored", "transmitter_restored", "demo_finished"]:
		if not data[field] is bool:
			return false
	if not SaveData.number_between(data.all_travel_distance, 0, 1e12) or not data.completion_record is Dictionary:
		return false
	for field in ["story_seen", "story_log"]:
		if not data[field] is Array or data[field].size() > 32:
			return false
		for line in data[field]:
			if not line is String or line.length() > 600:
				return false
	var base: Dictionary = state.base
	if base.robots.size() > 4 or base.world.max_haul != 2 or base.world.restoration_stage != 0 or base.world.research_cargo or base.world.research_mining or base.world.research_workshop:
		return false
	for row in base.robots:
		if row.level != 1:
			return false
	for role in range(3):
		var count := 0
		for row in base.robots:
			if int(row.role) == role:
				count += 1
		if count == 0:
			return false
	for cell in base.debris:
		if not INITIAL_DEBRIS.has(cell):
			return false
	if not data.clearance_unlocked and (base.debris.size() != 2 or data.power_restored):
		return false
	if data.clearance_unlocked and base.world.total_parts < 12:
		return false
	if data.power_restored and not base.debris.is_empty() or data.transmitter_restored and not data.power_restored or data.demo_finished != data.transmitter_restored:
		return false
	if data.demo_finished:
		if not data.completion_record.has_all(["time", "parts", "distance", "roads", "robots"]):
			return false
		for key in ["time", "parts", "distance", "roads", "robots"]:
			if not SaveData.number_between(data.completion_record[key], 0, 1e12):
				return false
		if data.completion_record.time > base.world.elapsed or data.completion_record.parts > base.world.total_parts:
			return false
	return true

func save_campaign(path: String = DEMO_SAVE) -> bool:
	var state := campaign_snapshot()
	if not valid_campaign(state):
		message = "진행 저장 실패: 진행 상태를 확인할 수 없습니다."
		return false
	if FileAccess.file_exists(path) and valid_campaign(SaveData.read_file(path)):
		if DirAccess.copy_absolute(path, path + ".bak") != OK:
			return false
	var ok := SaveData.write_file(path, state) == OK
	message = "진행 저장 완료. 이전 프로젝트와 별도 슬롯입니다." if ok else "진행 저장 실패."
	update_ui()
	return ok

func load_campaign(path: String = DEMO_SAVE) -> bool:
	var state := SaveData.read_file(path)
	upgrade_campaign_state(state)
	if not valid_campaign(state):
		message = "불러오기 실패: 진행 저장이 없거나 손상됐습니다. 현재 진행은 유지합니다."
		update_ui()
		return false
	var base: Dictionary = state.base
	for field in SAVE_FIELDS:
		set(field, base.world[field])
	for field in DEMO_FIELDS:
		set(field, state.campaign[field])
	robots.assign(base.robots)
	debris.assign(base.debris)
	roads.assign(base.get("roads", []))
	part_times.assign(base.part_times)
	play_speed = 1
	manual_pause = false
	layout_mode = true
	moving_building = 0
	demo_auto_timer = 0
	free_play = demo_finished
	movement_heat.clear()
	production_effects.clear()
	completion_dialog.hide()
	rebuild_navigation()
	invalidate_routes()
	refresh_robot_list()
	refresh_demo_robots()
	message = "진행 불러오기 완료. 도로 편집 완료를 눌러 생산을 재개하세요."
	update_ui()
	return true

func recover_demo_auto(slot: String = DEMO_AUTO) -> bool:
	for path in [slot, slot + ".bak"]:
		if load_campaign(path):
			return true
	return false

func import_selected_demo() -> bool:
	return import_demo_stage(demo_import_select.get_selected_id())

func import_demo_stage(version: int, fixture: String = "") -> bool:
	if version < 53 or version >= int(CAMPAIGN_STAGE):
		return false
	var prefix := "user://last_heir_demo_v0%d" % version
	var candidates: Array = [prefix + ".dat", prefix + "_auto.dat"] if fixture.is_empty() else [fixture]
	if candidates.size() == 2 and FileAccess.get_modified_time(candidates[1]) > FileAccess.get_modified_time(candidates[0]):
		candidates.reverse()
	for path in candidates:
		if load_campaign(path):
			message = "이전 데모 가져오기 완료. 현재 버전 저장은 별도 파일입니다."
			return true
	return false

func say_once(key: String, line: String) -> void:
	if story_seen.has(key):
		return
	story_seen.append(key)
	story_log.append(line)
	message = line

func upgrade_campaign_state(state: Dictionary) -> void:
	if state.get("campaign") is Dictionary:
		if not state.campaign.has("road_budget") and state.get("base") is Dictionary and state.base.get("roads") is Array:
			state.campaign["road_budget"] = maxi(12, state.base.roads.size())
			state.campaign["road_materials"] = state.campaign.road_budget - state.base.roads.size()
		if not state.campaign.has("checkpoint_times"):
			state.campaign["checkpoint_times"] = {}
		if not state.campaign.has("used_test_speed"):
			state.campaign["used_test_speed"] = false
		for field in ["story_seen", "story_log"]:
			if not state.campaign.has(field):
				state.campaign[field] = []

func give_name() -> void:
	if named_robot:
		return
	named_robot = true
	say_once("name", "남자: 1호 말고, 두리라고 부르자. / AI: 개별 식별에 번호 외의 의미가 필요합니까?")
	update_ui()

func care_flower() -> void:
	if flower_saved:
		return
	flower_saved = true
	say_once("flower", "AI: 화단은 생산에 기여하지 않습니다. / 남자: 그래도 남겨두자. 보기 좋잖아.")
	update_ui()

func show_next_action() -> void:
	demo_tabs.current_tab = 3 if demo_finished else (2 if total_parts >= 12 else (1 if total_parts > 0 else 0))

func note_checkpoint(key: String) -> void:
	if not checkpoint_times.has(key):
		checkpoint_times[key] = elapsed

func set_play_speed(value: int) -> void:
	if value > 1:
		used_test_speed = true
	super.set_play_speed(value)

func can_build_road(cell: Vector2i) -> bool:
	return road_materials > 0 and WALK_REGION.has_point(cell) and not debris.has(cell) and not roads.has(cell)

func edit_road(cell: Vector2i, removing: bool) -> bool:
	var production_stock := stored_scrap
	stored_scrap = road_materials
	var changed := super.edit_road(cell, removing)
	road_materials = stored_scrap
	stored_scrap = production_stock
	if changed:
		message = "도로 %s · 남은 정비 자재 %d칸분" % ["철거" if removing else "포장", road_materials]
	update_ui()
	return changed

func clear_roads() -> void:
	road_materials += roads.size()
	roads.clear()
	rebuild_navigation()
	invalidate_routes()
	update_ui()

func tick_campaign_auto(delta: float, path: String = DEMO_AUTO) -> bool:
	demo_auto_timer += maxf(0, delta)
	if demo_auto_timer < 30:
		return false
	demo_auto_timer = 0
	return save_campaign(path)







