extends Node2D
## v0.60: visible 3-role production chain, per-robot assignments and levels.
## Everything is intentionally code-drawn. No external assets or plugins.

const FIELD_W = 740.0
const FIELD_H = 740.0
const SIDE_W = 410.0
const MINE = Vector2(170, 280)
var WAREHOUSE = Vector2(552, 280)
var WORKSHOP = Vector2(552, 515)
const LAB = Vector2(145, 510)
const FLOWER = Vector2(322, 590)
const MINE_LIMIT = 40
const ROBOT_LIMIT = 8
const ROLE_MINE = 0
const ROLE_HAUL = 1
const ROLE_CRAFT = 2
const ROLE_NAMES = ["채광", "운반", "제작"]
const ROBOT_COLORS = [Color("e0bd77"), Color("60d7d2"), Color("b19af7")]
const COL_BG = Color("101c29")
const COL_GRID = Color("233446")
const COL_TEXT = Color("eaf0f5")
const COL_DIM = Color("a5b5c4")
const COL_GOLD = Color("eac67e")
const COL_CYAN = Color("70ddd5")

var layout_mode := false
var moving_building := 0
var travel_distance := 0.0
var route_label: Label
var layout_button: Button
var route_visible := true
var part_times: Array[float] = []
var measurement_start := 0.0
var measured_parts := 0
var baseline_rate := -1.0
var measurement_label: Label
var snapshot_button: Button
const CELL := 40
const WALK_REGION := Rect2i(0, 3, 18, 14)
var navigation := AStarGrid2D.new()
var debris: Array[Vector2i] = []
var navigation_revision := 0
const GOAL_NAMES := ["첫 부품 생산", "네 번째 로봇 제작", "기술 연구 1개 완료", "누적 부품 30개 생산"]
var goals: Array[bool] = [false, false, false, false]
var goal_label: Label
var advice_label: Label
var goal_progress: ProgressBar
var speed_buttons: Array[Button] = []
var play_speed := 1
var goal_notice := ""
var goal_notice_timer := 0.0
var help_dialog: AcceptDialog
const SAVE_PATH := "user://last_heir_v060.dat"
const AUTO_SAVE_PATH := "user://last_heir_v060_auto.dat"
const PREVIOUS_VERSION := "059"
var auto_save_enabled := true
var auto_save_timer := 0.0
var auto_save_toggle: CheckButton
const SaveData = preload("res://save_data.gd")
const SAVE_FIELDS := ["WAREHOUSE", "WORKSHOP", "selected_index", "mine_stock", "stored_scrap", "stored_parts", "total_mined", "total_delivered", "total_parts", "elapsed", "max_haul", "research_cargo", "research_mining", "research_workshop", "named_robot", "flower_saved", "route_visible", "play_speed", "measurement_start", "measured_parts", "travel_distance", "baseline_rate", "restoration_stage", "haul_policy", "haul_trip_count", "haul_item_count"]
var save_status: Label
var reset_dialog: ConfirmationDialog
const RESTORATION_NAMES := ["전력망 복구", "운송망 복구", "조립 라인 복구"]
const RESTORATION_COSTS := [5, 10, 15]
const RESTORATION_EFFECTS := ["모든 로봇 채광 속도 +20%", "모든 로봇 이동 속도 +20%", "모든 로봇 제작 속도 +20%"]
var restoration_stage := 0
var restoration_label: Label
var restoration_button: Button
const HAUL_POLICIES := ["즉시 출발", "가득 채우기", "시간 대기"]
var haul_policy := 0
var haul_trip_count := 0
var haul_item_count := 0
var haul_policy_label: Label
var haul_policy_buttons: Array[Button] = []
var production_effects: Array[Dictionary] = []
var roads: Array[Vector2i] = []
var road_label: Label
var last_paint_cell := Vector2i(-99, -99)
var ui_tabs: TabContainer
var pause_button: Button
var manual_pause := false
var robot_performance_label: Label
var movement_heat: Dictionary = {}
var heat_visible := false
var heat_start := 0.0
var heat_label: Label
var heat_button: Button
const EFFICIENCY_NAMES := ["안정 생산: 최근 60초 부품 8개", "가득 운송: 평균 적재 4개 (5회 이상)", "가까운 창고: 운반 편도 160px 이하 (5회 이상)"]
var efficiency_badges: Array[bool] = [false, false, false]
var efficiency_label: Label
var saved_version_select: OptionButton
var robot_status_label: Label
var haul_wait_seconds := 3
var haul_wait_select: OptionButton
var bulk_upgrade_button: Button
var assignment_preview_label: Label
var baseline_assignment: Array[int] = []
var flow_label: Label
var placement_label: Label
var road_link_start := Vector2i(-99, -99)
var best_production_rate := 0.0
var saved_preview_label: Label

var font: SystemFont
var ui_theme: Theme
var robots: Array[Dictionary] = []
var selected_index := 0
var mine_stock := 0
var stored_scrap := 0
var stored_parts := 0
var total_mined := 0
var total_delivered := 0
var total_parts := 0
var elapsed := 0.0
var ui_timer := 0.0
var max_haul := 2
var research_cargo := false
var research_mining := false
var research_workshop := false
var named_robot := false
var flower_saved := false
var message := "박사: 채광 → 운반 → 제작이 이어져야 부품이 완성된단다."

var resource_label: Label
var stats_label: Label
var robot_label: Label
var selected_label: Label
var humanity_label: Label
var message_label: Label
var select_robot: OptionButton
var role_buttons: Array[Button] = []
var upgrade_button: Button
var build_button: Button
var cargo_button: Button
var mining_button: Button
var workshop_button: Button
var name_button: Button
var flower_button: Button

func _ready() -> void:
	rebuild_navigation()
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Malgun Gothic", "맑은 고딕", "Noto Sans CJK KR", "Arial"])
	ui_theme = Theme.new()
	ui_theme.default_font = font
	add_robot(ROLE_MINE)
	add_robot(ROLE_HAUL)
	add_robot(ROLE_CRAFT)
	create_ui()
	update_ui()
	queue_redraw()

func add_robot(role: int) -> void:
	var number := robots.size() + 1
	var data: Dictionary = {
		"id": number,
		"role": role,
		"level": 1,
		"pos": LAB + Vector2(-30 + number * 17, 50),
		"state": "",
		"timer": 0.0,
		"carried": 0,
		"done": 0,
		"mined_total": 0, "hauled_total": 0, "crafted_total": 0
	}
	robots.append(data)

func label(parent: Node, content: String, px: int = 15, tint: Color = COL_TEXT) -> Label:
	var node := Label.new()
	node.text = content
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.add_theme_font_size_override("font_size", px)
	node.add_theme_color_override("font_color", tint)
	parent.add_child(node)
	return node

func action_button(parent: Node, content: String, callback: Callable) -> Button:
	var node := Button.new()
	node.text = content
	node.custom_minimum_size = Vector2(0, 40)
	node.pressed.connect(callback)
	parent.add_child(node)
	return node

func spacing(parent: Node, height: float = 7.0) -> void:
	var s := Control.new()
	s.custom_minimum_size = Vector2(0, height)
	parent.add_child(s)

func create_ui() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(FIELD_W, 0)
	panel.size = Vector2(SIDE_W, FIELD_H)
	panel.theme = ui_theme
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	panel.add_child(margin)
	var root_col := VBoxContainer.new()
	root_col.add_theme_constant_override("separation", 5)
	margin.add_child(root_col)
	label(root_col, "THE LAST HEIR  /  v0.60", 22, COL_CYAN)
	action_button(root_col, "물류 실험 · 같은 로봇으로 배치 비교", open_logistics_trial)
	var files := HBoxContainer.new()
	root_col.add_child(files)
	for entry in [["저장", save_game], ["불러오기", load_game], ["새 게임", request_new_game]]:
		var button := action_button(files, str(entry[0]), entry[1])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_status = label(root_col, "수동 저장 · 이전 버전 가져오기는 기록 탭", 11, COL_DIM)
	resource_label = label(root_col, "", 17)
	goal_label = label(root_col, "", 14, COL_GOLD)
	goal_progress = ProgressBar.new()
	goal_progress.custom_minimum_size = Vector2(0, 12)
	goal_progress.show_percentage = false
	root_col.add_child(goal_progress)
	var speeds := HBoxContainer.new()
	root_col.add_child(speeds)
	for value in [1, 2, 4]:
		var button := action_button(speeds, "%d배속" % value, set_play_speed.bind(value))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		speed_buttons.append(button)
	pause_button = action_button(speeds, "일시정지", toggle_manual_pause)
	pause_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout_button = action_button(root_col, "배치 시작 / 생산 일시정지", toggle_layout)
	ui_tabs = TabContainer.new()
	ui_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_col.add_child(ui_tabs)

	var robot_col := tab_column("로봇")
	robot_label = label(robot_col, "", 13, COL_DIM)
	robot_status_label = label(robot_col, "", 12, COL_DIM)
	advice_label = label(robot_col, "", 13, COL_CYAN)
	select_robot = OptionButton.new()
	select_robot.custom_minimum_size = Vector2(0, 40)
	robot_col.add_child(select_robot)
	for robot in robots:
		select_robot.add_item("로봇 %02d" % int(robot["id"]))
	select_robot.item_selected.connect(on_selected_robot)
	selected_label = label(robot_col, "", 13)
	var actions := HBoxContainer.new()
	robot_col.add_child(actions)
	for role in range(3):
		var button := action_button(actions, ROLE_NAMES[role], change_role.bind(role))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		role_buttons.append(button)
	upgrade_button = action_button(robot_col, "", upgrade_selected_robot)
	bulk_upgrade_button = action_button(robot_col, "", upgrade_all_robots)
	label(robot_col, "빠른 작업 분담", 17, COL_CYAN)
	var presets := HBoxContainer.new()
	robot_col.add_child(presets)
	for mode in range(3):
		var button := action_button(presets, ["균형", "운반 집중", "제작 집중"][mode], apply_assignment_preset.bind(mode))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label(robot_col, "채광·운반·제작을 최소 1대씩 유지합니다.\n추가 로봇부터 집중 역할이 달라집니다.", 12, COL_DIM)
	assignment_preview_label = label(robot_col, "", 12, COL_DIM)
	build_button = action_button(robot_col, "", build_robot)
	label(robot_col, "운반 출발 정책", 17, COL_CYAN)
	var policies := HBoxContainer.new()
	robot_col.add_child(policies)
	for index in range(3):
		var button := action_button(policies, ["즉시", "가득", "3초 대기"][index], set_haul_policy.bind(index))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		haul_policy_buttons.append(button)
	haul_policy_label = label(robot_col, "", 12, COL_DIM)
	haul_wait_select = OptionButton.new()
	for seconds in [1, 3, 6]:
		haul_wait_select.add_item("시간 대기: 최대 %d초" % seconds, seconds)
	haul_wait_select.select(1)
	haul_wait_select.item_selected.connect(on_wait_selected)
	robot_col.add_child(haul_wait_select)

	var layout_col := tab_column("배치")
	label(layout_col, "시설 이동 · 도로 · 잔해", 17, COL_CYAN)
	placement_label = label(layout_col, "", 12, COL_GOLD)
	label(layout_col, "선택한 뒤 지도 클릭/드래그. 위 배치 완료로 재개.", 12, COL_DIM)
	action_button(layout_col, "창고 이동 → 지도 클릭", choose_building.bind(1))
	action_button(layout_col, "작업장 이동 → 지도 클릭", choose_building.bind(2))
	action_button(layout_col, "초기 배치로 복원", restore_layout)
	action_button(layout_col, "단축 배치 예시 적용", apply_compact_layout)
	action_button(layout_col, "도로 포장 / 고철 1 → 드래그", choose_road.bind(5))
	action_button(layout_col, "경로 한 번에 포장 → 시작/끝 클릭", choose_road.bind(7))
	action_button(layout_col, "도로 철거 / 고철 1 환불 → 드래그", choose_road.bind(6))
	action_button(layout_col, "도로 전체 철거 / 비용 환불", clear_roads)
	road_label = label(layout_col, "", 12, COL_CYAN)
	action_button(layout_col, "잔해 배치 → 지도 클릭", choose_debris.bind(3))
	action_button(layout_col, "잔해 철거 → 지도 클릭", choose_debris.bind(4))
	action_button(layout_col, "우회로 실험용 잔해 배치", apply_debris_example)
	action_button(layout_col, "모든 잔해 철거", clear_debris)
	action_button(layout_col, "동선 표시 켜기 / 끄기", toggle_routes)
	route_label = label(layout_col, "", 13, COL_GOLD)
	heat_button = action_button(layout_col, "이동량 지도 켜기", toggle_heat)
	action_button(layout_col, "이동량 표시만 초기화", clear_heat)
	heat_label = label(layout_col, "", 12, COL_DIM)
	label(layout_col, "40px 격자 · 배치 중 생산 정지 · Esc: 도구 취소", 12, COL_DIM)

	var research_col := tab_column("연구")
	label(research_col, "기술 발전", 18, COL_CYAN)
	cargo_button = action_button(research_col, "", research_cargo_module)
	mining_button = action_button(research_col, "", research_mining_module)
	workshop_button = action_button(research_col, "", research_workshop_module)
	label(research_col, "추가 목표 · 거점 복구", 18, COL_GOLD)
	restoration_label = label(research_col, "", 13, COL_DIM)
	restoration_button = action_button(research_col, "", restore_next_project)
	label(research_col, "사소한 남겨진 흔적", 18, COL_GOLD)
	humanity_label = label(research_col, "", 14)
	name_button = action_button(research_col, "로봇에게 이름 지어주기", give_name)
	flower_button = action_button(research_col, "작은 꽃 돌보기", care_flower)

	var log_col := tab_column("기록")
	label(log_col, "생산 측정", 18, COL_CYAN)
	stats_label = label(log_col, "", 13, COL_DIM)
	robot_performance_label = label(log_col, "", 12, COL_DIM)
	label(log_col, "효율 도전과제 · 60초 측정 후 판정", 15, COL_GOLD)
	efficiency_label = label(log_col, "", 12, COL_GOLD)
	measurement_label = label(log_col, "", 13)
	action_button(log_col, "측정 초기화 / 재고 유지", reset_measurement)
	snapshot_button = action_button(log_col, "현재 생산량을 비교 기준으로 기록", snapshot_rate)
	label(log_col, "저장 가져오기", 18, COL_CYAN)
	auto_save_toggle = CheckButton.new()
	auto_save_toggle.text = "30초마다 자동 저장 (별도 슬롯)"
	auto_save_toggle.button_pressed = true
	auto_save_toggle.toggled.connect(set_auto_save_enabled)
	log_col.add_child(auto_save_toggle)
	action_button(log_col, "자동 저장 복구", restore_auto_save)
	action_button(log_col, "v0.%d 저장 가져오기" % int(PREVIOUS_VERSION), import_previous_stage)
	saved_version_select = OptionButton.new()
	for number in range(int(PREVIOUS_VERSION), 9, -1):
		saved_version_select.add_item("v0.%d 저장" % number, number)
	log_col.add_child(saved_version_select)
	saved_preview_label = label(log_col, "선택한 저장의 내용을 먼저 확인할 수 있습니다.", 12, COL_DIM)
	saved_version_select.item_selected.connect(on_saved_preview_selection)
	action_button(log_col, "선택한 저장 미리보기", preview_selected_stage)
	action_button(log_col, "선택한 단계 저장 가져오기", import_selected_stage)
	action_button(log_col, "이전 저장 백업 불러오기", load_backup)
	for entry in [["v0.9 저장 가져오기", import_v09], ["v0.8 저장 가져오기", import_v08], ["v0.7 저장 가져오기", import_v07], ["v0.6 저장 가져오기", import_v06]]:
		action_button(log_col, str(entry[0]), entry[1])
	action_button(log_col, "플레이 방법 / 목표 보기", show_help)
	message_label = label(log_col, "", 13)
	label(log_col, "수동 저장 지원 · 본편 엔딩 미구현", 12, COL_DIM)

	var flow_col := tab_column("생산")
	label(flow_col, "채광 → 운반 → 제작", 19, COL_CYAN)
	flow_label = label(flow_col, "", 15)
	label(flow_col, "운반 중인 고철과 제작에 예약한 고철도 표시합니다.\n창고 수치가 줄어도 작업 투입분이 사라진 것은 아닙니다.", 12, COL_DIM)
	reset_dialog = ConfirmationDialog.new()
	reset_dialog.title = "새 게임"
	reset_dialog.dialog_text = "현재 화면의 진행을 초기화할까요?\n수동 저장은 유지됩니다. 필요하면 먼저 저장하세요.\n자동 저장은 이후 새 진행으로 갱신됩니다."
	reset_dialog.ok_button_text = "새로 시작"
	reset_dialog.cancel_button_text = "취소"
	reset_dialog.confirmed.connect(start_new_game)
	add_child(reset_dialog)
	help_dialog = AcceptDialog.new()
	help_dialog.title = "THE LAST HEIR — 플레이 방법"
	help_dialog.dialog_text = "채광 → 운반 → 제작으로 부품을 만드세요.\n\n로봇 탭: 역할·레벨·추가 제작·운반 정책\n배치 탭: 시설 이동·잔해·도로 포장과 철거\n연구 탭: 기술 연구·거점 복구·남겨진 흔적 활동\n기록 탭: 생산량 비교·이전 저장 가져오기·자동 저장\n\nP: 수동 일시정지/재개. Esc: 배치 도구 선택 취소.\n배치 완료 버튼으로 배치 모드 생산 정지를 해제합니다.\n\n목표: 첫 부품 → 로봇 4대 → 연구 1개 → 누적 부품 30개.\n이후 부품 5·10·15개로 거점을 복구할 수 있습니다.\n도로는 고철 1개/칸이며 이동 속도가 1.5배입니다.\n30초마다 별도 자동 저장. 종료 전에는 수동 저장도 해두세요."
	help_dialog.ok_button_text = "계속하기"
	help_dialog.confirmed.connect(close_help)
	help_dialog.canceled.connect(close_help)
	add_child(help_dialog)

func open_logistics_trial() -> void:
	var trial = load("res://logistics_trial.gd").new()
	trial.home = self
	process_mode = Node.PROCESS_MODE_DISABLED
	hide()
	get_tree().root.add_child(trial)

func tab_column(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ui_tabs.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	scroll.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 7)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(col)
	return col


func on_selected_robot(index: int) -> void:
	selected_index = index
	update_ui()
	queue_redraw()

func change_role(role: int) -> void:
	var robot: Dictionary = robots[selected_index]
	var old_role := int(robot["role"])
	if old_role == role:
		return
	# Switching jobs never deletes resources already being carried.
	if int(robot["carried"]) > 0:
		if old_role == ROLE_HAUL:
			mine_stock += int(robot["carried"])
		elif old_role == ROLE_CRAFT:
			stored_scrap += int(robot["carried"])
	if old_role == ROLE_CRAFT and str(robot["state"]) == "assembling":
		stored_scrap += 2
	robot["role"] = role
	robot["state"] = ""
	robot["timer"] = 0.0
	robot["carried"] = 0
	message = "로봇 %02d: %s 작업으로 변경. 생산 흐름이 달라집니다." % [int(robot["id"]), ROLE_NAMES[role]]
	update_ui()

func upgrade_cost() -> int:
	return 5 + int(robots[selected_index]["level"]) * 3

func upgrade_selected_robot() -> void:
	var cost := upgrade_cost()
	if stored_scrap < cost:
		return
	stored_scrap -= cost
	var robot: Dictionary = robots[selected_index]
	robot["level"] = int(robot["level"]) + 1
	message = "로봇 %02d Lv.%d! 이동과 해당 작업 속도가 빨라졌습니다." % [int(robot["id"]), int(robot["level"])]
	update_ui()

func build_robot() -> void:
	if robots.size() >= ROBOT_LIMIT or stored_scrap < 6 or stored_parts < 3:
		return
	stored_scrap -= 6
	stored_parts -= 3
	add_robot(ROLE_MINE)
	select_robot.add_item("로봇 %02d" % robots.size())
	selected_index = robots.size() - 1
	select_robot.select(selected_index)
	message = "새 작업 로봇이 완성됐습니다! 역할을 정해 주세요."
	update_ui()

func research_cargo_module() -> void:
	if research_cargo or stored_scrap < 6 or stored_parts < 2:
		return
	stored_scrap -= 6
	stored_parts -= 2
	research_cargo = true
	max_haul = 5
	message = "[연구] 확장 적재함: 운반 로봇 적재량 2 → 5"
	update_ui()

func research_mining_module() -> void:
	if research_mining or stored_scrap < 10 or stored_parts < 3:
		return
	stored_scrap -= 10
	stored_parts -= 3
	research_mining = true
	message = "[연구] 고속 채굴기: 모든 채광 로봇 작업 속도 1.8배"
	update_ui()

func research_workshop_module() -> void:
	if research_workshop or stored_scrap < 10 or stored_parts < 3:
		return
	stored_scrap -= 10
	stored_parts -= 3
	research_workshop = true
	message = "[연구] 정밀 조립기: 모든 제작 로봇 작업 속도 2배"
	update_ui()

func give_name() -> void:
	if named_robot:
		return
	named_robot = true
	message = "박사: 이 아이를 '새벽'이라 부르자. 번호보다 따뜻하지 않니?"
	update_ui()

func care_flower() -> void:
	if flower_saved:
		return
	flower_saved = true
	message = "박사: 예쁘잖니. 모든 일이 생산을 위한 것은 아니란다."
	update_ui()

func humanity() -> int:
	return int(named_robot) * 50 + int(flower_saved) * 50

func update_ui() -> void:
	update_goals()
	update_placement_label()
	var flow := production_flow()
	flow_label.text = "광산 대기 고철: %d\n↓\n운반 중 고철: %d\n↓\n창고 고철: %d\n↓\n제작 투입 고철: %d\n↓\n완성 부품: %d\n\n이동 %d대 · 작업 %d대 · 대기 %d대\n\n%s" % [mine_stock, flow["hauling"], stored_scrap, flow["craft_input"], stored_parts, flow["moving"], flow["working"], flow["waiting"], production_advice()]
	var assignment_lines := PackedStringArray()
	for preview_mode in range(3):
		assignment_lines.append(["균형", "운반 집중", "제작 집중"][preview_mode] + ": " + role_counts_text(assignment_roles(preview_mode)))
	assignment_preview_label.text = "\n".join(assignment_lines)
	bulk_upgrade_button.text = "전체 로봇 +1레벨 / 고철 %d" % upgrade_all_cost()
	ui_set(bulk_upgrade_button,"disabled",stored_scrap < upgrade_all_cost())
	haul_wait_select.select([1, 3, 6].find(haul_wait_seconds))
	haul_policy_buttons[2].text = "%d초 대기" % haul_wait_seconds
	var status_lines := PackedStringArray(["로봇 상태 (현재 작업)"])
	for status_row in robots:
		status_lines.append("%02d호 · %s · %s · 짐 %d" % [int(status_row["id"]), ROLE_NAMES[int(status_row["role"])], status_name(str(status_row["state"])), int(status_row["carried"])])
	robot_status_label.text = "\n".join(status_lines)
	update_efficiency_badges()
	var badge_lines := PackedStringArray()
	for badge_index in range(3):
		badge_lines.append(("완료 · " if efficiency_badges[badge_index] else "도전 · ") + EFFICIENCY_NAMES[badge_index])
	efficiency_label.text = "\n".join(badge_lines)
	var efficiency_average := float(haul_item_count) / haul_trip_count if haul_trip_count > 0 else 0.0
	efficiency_label.text += "\n\n현재: 부품 %d/8 · 평균 적재 %.1f/4\n운반 %d/5회 · 편도 %.0f/160px\n판정까지 %.0f초 · 최고 %.1f개/분" % [part_times.size(), efficiency_average, haul_trip_count, haul_distance(), maxf(0.0, 60.0 - (elapsed - measurement_start)), best_production_rate]
	heat_button.text = "이동량 지도 끄기" if heat_visible else "이동량 지도 켜기"
	heat_label.text = "이동량 표본 %.0f초 · %d칸\n주황색이 진할수록 많이 이동한 칸입니다." % [elapsed - heat_start, movement_heat.size()]
	pause_button.text = "재개 (P)" if manual_pause else "정지 (P)"
	ui_set(pause_button,"disabled",layout_mode)
	road_label.text = "도로 %d칸 · 이동 속도 1.5배 · 칸당 고철 1" % roads.size()
	var average := float(haul_item_count) / haul_trip_count if haul_trip_count > 0 else 0.0
	haul_policy_label.text = "%s · 적재 한도 %d\n이번 측정 %d회 운반 · 평균 적재 %.1f개" % [HAUL_POLICIES[haul_policy], max_haul, haul_trip_count, average]
	if haul_policy == 1:
		haul_policy_label.text += "\n광산에 %d개가 모여야 출발합니다." % max_haul
	elif haul_policy == 2:
		haul_policy_label.text += "\n가득 차거나 채굴지 대기 %d초 후 출발합니다." % haul_wait_seconds
	for index in range(3):
		ui_set(haul_policy_buttons[index],"disabled",index == haul_policy)
	if restoration_stage < 3:
		restoration_label.text = "복구 %d/3 · %s\n%s" % [restoration_stage, RESTORATION_NAMES[restoration_stage], RESTORATION_EFFECTS[restoration_stage]]
		if goal_stage() < 4:
			restoration_label.text += "\n기본 실험 목표 4개를 먼저 달성하세요."
		restoration_button.text = "%s / 부품 %d" % [RESTORATION_NAMES[restoration_stage], RESTORATION_COSTS[restoration_stage]]
		ui_set(restoration_button,"disabled",goal_stage() < 4 or stored_parts < RESTORATION_COSTS[restoration_stage])
	else:
		restoration_label.text = "거점 복구 3/3 완료!\n채광·이동·제작 속도 각각 +20%"
		restoration_button.text = "복구 완료 · 계속 생산할 수 있습니다"
		ui_set(restoration_button,"disabled",true)
	var stage := goal_stage()
	goal_label.text = "실험 목표 완료! 배치와 작업 분담을 더 바꿔보세요." if stage == 4 else "%d/4  %s\n%s" % [stage + 1, GOAL_NAMES[stage], goal_requirement(stage)]
	goal_progress.max_value = goal_maximum(stage)
	goal_progress.value = goal_value(stage)
	advice_label.text = production_advice()
	for index in range(speed_buttons.size()):
		ui_set(speed_buttons[index],"disabled",[1, 2, 4][index] == play_speed)
	var duration := elapsed - measurement_start
	var current_rate := recent_rate()
	measurement_label.text = "배치 측정 %.0f초 · 부품 %d개\n최근 60초 %.1f개/분%s" % [duration, measured_parts, current_rate, " (측정 중)" if duration < 60.0 else ""]
	if baseline_rate >= 0.0:
		measurement_label.text += "\n기록 %.1f개/분 · 현재 차이 %+.1f개/분" % [baseline_rate, current_rate - baseline_rate]
	if not baseline_assignment.is_empty():
		measurement_label.text += "\n기록 분담: " + role_counts_text(baseline_assignment)
	ui_set(snapshot_button,"disabled",duration < 60.0)
	layout_button.text = "배치 완료 / 생산 재개" if layout_mode else "배치 시작 / 생산 일시정지"
	route_label.text = "운반 편도 %.0fpx · 제작 편도 %.0fpx\n측정 이동 %.0fpx · 전체 시간 %.0f초" % [haul_distance(), craft_distance(), travel_distance, elapsed]
	resource_label.text = "광산 %d  |  창고 고철 %d  |  부품 %d" % [mine_stock, stored_scrap, stored_parts]
	var rate := 0.0
	if elapsed >= 1.0:
		rate = float(total_parts) / elapsed * 60.0
	stats_label.text = "누적 채광 %d  ·  운반 %d  ·  부품 %d (%.1f/분)" % [total_mined, total_delivered, total_parts, rate]
	var miner_count := 0
	var hauler_count := 0
	var crafter_count := 0
	for r in robots:
		match int(r["role"]):
			ROLE_MINE: miner_count += 1
			ROLE_HAUL: hauler_count += 1
			ROLE_CRAFT: crafter_count += 1
	robot_label.text = "로봇 %d기    채광 %d  /  운반 %d  /  제작 %d" % [robots.size(), miner_count, hauler_count, crafter_count]
	var chosen: Dictionary = robots[selected_index]
	selected_label.text = "선택: %02d호 · %s Lv.%d · %s" % [int(chosen["id"]), ROLE_NAMES[int(chosen["role"])], int(chosen["level"]), status_name(str(chosen["state"]))]
	selected_label.text += "\n실적: 채광 %d · 운반 %d · 부품 %d" % [int(chosen.get("mined_total", 0)), int(chosen.get("hauled_total", 0)), int(chosen.get("crafted_total", 0))]
	var performance_lines := PackedStringArray(["로봇별 실적 (역할 변경 후에도 유지)"])
	for r in robots:
		performance_lines.append("%02d호: 채광 %d · 운반 %d · 부품 %d" % [int(r["id"]), int(r.get("mined_total", 0)), int(r.get("hauled_total", 0)), int(r.get("crafted_total", 0))])
	robot_performance_label.text = "\n".join(performance_lines)
	for i in range(3):
		ui_set(role_buttons[i],"disabled",int(chosen["role"]) == i)
	upgrade_button.text = "선택 로봇 레벨업  /  고철 %d" % upgrade_cost()
	ui_set(upgrade_button,"disabled",stored_scrap < upgrade_cost())
	build_button.text = "새 로봇 제작  /  고철 6 + 부품 3 (%d/%d)" % [robots.size(), ROBOT_LIMIT]
	ui_set(build_button,"disabled",robots.size() >= ROBOT_LIMIT or stored_scrap < 6 or stored_parts < 3)
	cargo_button.text = "확장 적재함  /  고철 6 + 부품 2" if not research_cargo else "연구 완료: 적재량 5"
	ui_set(cargo_button,"disabled",research_cargo or stored_scrap < 6 or stored_parts < 2)
	mining_button.text = "고속 채굴기  /  고철 10 + 부품 3" if not research_mining else "연구 완료: 채광 속도 1.8배"
	ui_set(mining_button,"disabled",research_mining or stored_scrap < 10 or stored_parts < 3)
	workshop_button.text = "정밀 조립기  /  고철 10 + 부품 3" if not research_workshop else "연구 완료: 제작 속도 2배"
	ui_set(workshop_button,"disabled",research_workshop or stored_scrap < 10 or stored_parts < 3)
	humanity_label.text = "남겨진 흔적 %d%% (%d/2) — 생산 보상 없음" % [humanity(), int(named_robot) + int(flower_saved)]
	ui_set(name_button,"disabled",named_robot)
	ui_set(flower_button,"disabled",flower_saved)
	name_button.text = "완료: '새벽'이라는 이름" if named_robot else "로봇에게 이름 지어주기"
	flower_button.text = "완료: 작은 꽃" if flower_saved else "작은 꽃 돌보기"
	message_label.text = message

func status_name(state: String) -> String:
	match state:
		"to_mine": return "채굴지 이동"
		"mining": return "채굴 중"
		"wait_mine": return "광산 대기"
		"to_warehouse": return "창고 이동"
		"wait_scrap": return "원료 대기"
		"to_workshop": return "작업장 이동"
		"assembling": return "부품 제작 중"
	return "준비 중"

func robot_speed(r: Dictionary) -> float:
	var multiplier := 1.2 if restoration_stage >= 2 else 1.0
	return (100.0 + 22.0 * (int(r["level"]) - 1)) * multiplier

func approach(r: Dictionary, target: Vector2, delta: float) -> bool:
	if (r["pos"] as Vector2).is_equal_approx(target):
		return true
	if r.get("route_target", Vector2.INF) != target or int(r.get("route_revision", -1)) != navigation_revision:
		r["route"] = route_between(r["pos"], target)
		r["route_index"] = 0
		r["route_target"] = target
		r["route_revision"] = navigation_revision
	var path: PackedVector2Array = r["route"]
	var remaining := delta
	while int(r["route_index"]) < path.size() and remaining > 0.0:
		var before: Vector2 = r["pos"]
		var next: Vector2 = path[int(r["route_index"])]
		if before.is_equal_approx(next):
			r["route_index"] = int(r["route_index"]) + 1
			continue
		var direction := before.direction_to(next)
		var cell := world_cell(before + direction * 0.001)
		var speed := robot_speed(r) * (road_speed_factor(r, target) if roads.has(cell) else 1.0)
		var boundary_distance := distance_to_cell_exit(before, direction, cell)
		var step := minf(minf(remaining * speed, before.distance_to(next)), boundary_distance)
		r["pos"] = before.move_toward(next, step)
		travel_distance += step
		movement_heat[cell] = float(movement_heat.get(cell, 0.0)) + step
		remaining = maxf(0.0, remaining - step / speed)
		if (r["pos"] as Vector2).is_equal_approx(next):
			r["route_index"] = int(r["route_index"]) + 1
	return not path.is_empty() and int(r["route_index"]) >= path.size()

func road_speed_factor(_r: Dictionary, _target: Vector2) -> float:
	return 1.5

func process_miner(r: Dictionary, delta: float) -> void:
	var state := str(r["state"])
	if state == "":
		r["state"] = "to_mine"
		state = "to_mine"
	if state == "to_mine":
		if approach(r, miner_port(r), delta):
			r["state"] = "mining"
			r["timer"] = mining_interval(r)
	elif state == "mining" or state == "wait_mine":
		if mine_stock >= MINE_LIMIT:
			r["state"] = "wait_mine"
			return
		if state == "wait_mine":
			r["state"] = "mining"
			r["timer"] = mining_interval(r)
		r["timer"] = float(r["timer"]) - delta
		if float(r["timer"]) <= 0.0:
			mine_stock += 1
			add_production_effect(MINE + Vector2(-25, 15), "+1 고철", COL_GOLD)
			total_mined += 1
			r["mined_total"] = int(r.get("mined_total", 0)) + 1
			r["done"] = int(r["done"]) + 1
			r["timer"] = mining_interval(r)

func mining_interval(r: Dictionary) -> float:
	var multiplier := 1.8 if research_mining else 1.0
	if restoration_stage >= 1:
		multiplier *= 1.2
	return 1.9 / (multiplier * (1.0 + 0.30 * (int(r["level"]) - 1)))

func process_hauler(r: Dictionary, delta: float) -> void:
	var state := str(r["state"])
	if state == "":
		r["state"] = "to_mine"
		state = "to_mine"
	if state == "to_mine":
		if approach(r, salvage_port(), delta):
			r["state"] = "wait_mine"
			r["timer"] = 0.0
	elif state == "wait_mine":
		r["timer"] = minf(float(r["timer"]) + delta, float(haul_wait_seconds))
		var ready := haul_policy == 0 or mine_stock >= max_haul or (haul_policy == 2 and float(r["timer"]) >= float(haul_wait_seconds))
		if mine_stock > 0 and ready:
			var count := mini(max_haul, mine_stock)
			mine_stock -= count
			r["carried"] = count
			r["state"] = "to_warehouse"
			r["timer"] = 0.0
	elif state == "to_warehouse":
		if approach(r, warehouse_port(r), delta):
			haul_trip_count += 1
			haul_item_count += int(r["carried"])
			add_production_effect(WAREHOUSE + Vector2(-30, 10), "+%d 창고" % int(r["carried"]), COL_CYAN)
			stored_scrap += int(r["carried"])
			total_delivered += int(r["carried"])
			r["hauled_total"] = int(r.get("hauled_total", 0)) + int(r["carried"])
			r["done"] = int(r["done"]) + 1
			r["carried"] = 0
			r["state"] = "to_mine"

func process_crafter(r: Dictionary, delta: float) -> void:
	var state := str(r["state"])
	if state == "":
		r["state"] = "to_warehouse"
		state = "to_warehouse"
	if state == "to_warehouse":
		if approach(r, warehouse_supply_port(), delta):
			r["state"] = "wait_scrap"
	elif state == "wait_scrap":
		if stored_scrap >= 2:
			stored_scrap -= 2
			r["carried"] = 2
			r["state"] = "to_workshop"
	elif state == "to_workshop":
		if approach(r, workshop_port(r), delta):
			r["carried"] = 0
			r["state"] = "assembling"
			r["timer"] = crafting_interval(r)
	elif state == "assembling":
		r["timer"] = float(r["timer"]) - delta
		if float(r["timer"]) <= 0.0:
			stored_parts += 1
			add_production_effect(WORKSHOP + Vector2(-30, 0), "+1 부품", ROBOT_COLORS[ROLE_CRAFT])
			total_parts += 1
			r["crafted_total"] = int(r.get("crafted_total", 0)) + 1
			part_times.append(elapsed)
			measured_parts += 1
			r["done"] = int(r["done"]) + 1
			r["state"] = "to_warehouse"

func miner_port(r: Dictionary) -> Vector2:
	return MINE + Vector2(-55, 60 + (int(r.id) % 3) * 16)

func salvage_port() -> Vector2:
	return MINE + Vector2(70, 0)

func warehouse_port(r: Dictionary) -> Vector2:
	return WAREHOUSE + Vector2(-74, 16 + (int(r.id) % 3) * 15)

func warehouse_supply_port() -> Vector2:
	return WAREHOUSE + Vector2(0, 70)

func workshop_port(r: Dictionary) -> Vector2:
	return WORKSHOP + Vector2(-75, 8 + (int(r.id) % 3) * 14)

func crafting_interval(r: Dictionary) -> float:
	var multiplier := 2.0 if research_workshop else 1.0
	if restoration_stage >= 3:
		multiplier *= 1.2
	return 2.7 / (multiplier * (1.0 + 0.30 * (int(r["level"]) - 1)))

func _process(delta: float) -> void:
	if layout_mode:
		update_placement_label()
	if not get_tree().root.has_meta("test_no_auto_save"):
		tick_auto_save(delta)
	if layout_mode or manual_pause or help_dialog.visible or reset_dialog.visible:
		queue_redraw()
		return
	update_production_effects(delta)
	for repeat in range(play_speed):
		simulation_step(delta)
	queue_redraw()

func simulation_step(delta: float) -> void:
	var step := minf(delta, 0.1)
	elapsed += step
	goal_notice_timer = maxf(0.0, goal_notice_timer - step)
	while not part_times.is_empty() and part_times[0] <= elapsed - 60.0:
		part_times.pop_front()
	for r in robots:
		match int(r["role"]):
			ROLE_MINE: process_miner(r, step)
			ROLE_HAUL: process_hauler(r, step)
			ROLE_CRAFT: process_crafter(r, step)
	ui_timer += step
	if elapsed - measurement_start >= 60.0:
		best_production_rate = maxf(best_production_rate, recent_rate())
	if ui_timer >= 0.16:
		ui_timer = 0.0
		update_ui()
	queue_redraw()

func text_at(at: Vector2, value: String, px: int = 15, color: Color = COL_TEXT) -> void:
	draw_string(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

func _draw() -> void:
	draw_rect(Rect2(0, 0, FIELD_W, FIELD_H), COL_BG, true)
	for x in range(0, int(FIELD_W), 40):
		draw_line(Vector2(x, 0), Vector2(x, FIELD_H), COL_GRID, 1)
	for y in range(0, int(FIELD_H), 40):
		draw_line(Vector2(0, y), Vector2(FIELD_W, y), COL_GRID, 1)
	for cell in roads:
		var center := cell_center(cell)
		draw_rect(Rect2(center - Vector2(19, 19), Vector2(38, 38)), Color("35515b"))
		draw_rect(Rect2(center - Vector2(19, 19), Vector2(38, 38)), Color("508e93"), false, 1)
		draw_line(center - Vector2(9, 0), center + Vector2(9, 0), COL_CYAN, 3)

	if heat_visible:
		var maximum := 0.0
		for value in movement_heat.values():
			maximum = maxf(maximum, float(value))
		if maximum > 0.0:
			for cell in movement_heat:
				var intensity := sqrt(float(movement_heat[cell]) / maximum)
				draw_rect(Rect2(cell_center(cell) - Vector2(19, 19), Vector2(38, 38)), Color(1.0, 0.32, 0.08, 0.12 + 0.5 * intensity))
	text_at(Vector2(30, 45), "거점 001 / 잿더미에서", 22)
	text_at(Vector2(30, 73), "배치 모드에서 창고·작업장을 옮겨 동선을 줄여보세요", 14, COL_DIM)
	# The displayed polylines use the same grid route as the robots.
	if route_visible:
		draw_route(MINE + Vector2(70, 0), WAREHOUSE + Vector2(-74, 46), COL_GOLD)
		draw_route(WAREHOUSE + Vector2(0, 70), WORKSHOP + Vector2(-75, 8), COL_CYAN)
	for cell in debris:
		var at := cell_center(cell)
		draw_rect(Rect2(at - Vector2(19, 19), Vector2(38, 38)), Color("74535a"))
		draw_line(at - Vector2(12, 12), at + Vector2(12, 12), COL_GOLD, 2)
		draw_line(at + Vector2(-12, 12), at + Vector2(12, -12), COL_GOLD, 2)
	text_at(Vector2(290, 260), "고철 운반", 13, COL_DIM)
	text_at(Vector2(570, 408), "제작", 13, COL_DIM)

	if layout_mode and moving_building >= 3:
		var cell := world_cell(get_global_mouse_position())
		var permitted := terrain_preview_allowed(cell)
		var tint := Color(0.3, 1.0, 0.6, 0.4) if permitted else Color(1.0, 0.3, 0.3, 0.4)
		draw_rect(Rect2(cell_center(cell) - Vector2(20, 20), Vector2(40, 40)), tint)
	elif layout_mode and moving_building > 0:
		var preview := get_global_mouse_position().snapped(Vector2(40, 40))
		var tint := Color(0.3, 1.0, 0.6, 0.35) if valid_placement(moving_building, preview) else Color(1.0, 0.3, 0.3, 0.35)
		draw_rect(Rect2(preview - Vector2(70, 60), Vector2(140, 120)), tint)

	# Mine and ground cache
	draw_circle(MINE, 62, Color("3b4b59"))
	for off in [Vector2(-20, 5), Vector2(15, -16), Vector2(19, 22), Vector2(-15, -23)]:
		draw_circle(MINE + off, 14, Color("a7b4c2"))
		draw_circle(MINE + off + Vector2(-4, -4), 4.5, Color("d7e0e7"))
	text_at(MINE + Vector2(-43, -83), "고철 채굴지", 17)
	text_at(MINE + Vector2(-46, 99), "광산 재고 %d/%d" % [mine_stock, MINE_LIMIT], 14, COL_GOLD)

	# Warehouse
	draw_rect(Rect2(WAREHOUSE - Vector2(69, 53), Vector2(138, 106)), Color("304f67"), true)
	draw_rect(Rect2(WAREHOUSE - Vector2(69, 53), Vector2(138, 106)), COL_CYAN, false, 3)
	draw_rect(Rect2(WAREHOUSE - Vector2(34, 8), Vector2(68, 40)), Color("152839"), true)
	text_at(WAREHOUSE + Vector2(-42, -81), "자원 창고", 17)
	text_at(WAREHOUSE + Vector2(-48, 98), "고철 %d" % stored_scrap, 14, COL_CYAN)

	# Workshop
	draw_rect(Rect2(WORKSHOP - Vector2(70, 60), Vector2(140, 120)), Color("433e66"), true)
	draw_rect(Rect2(WORKSHOP - Vector2(70, 60), Vector2(140, 120)), ROBOT_COLORS[ROLE_CRAFT], false, 3)
	draw_rect(Rect2(WORKSHOP - Vector2(27, 26), Vector2(54, 52)), Color("1f2037"), true)
	draw_circle(WORKSHOP + Vector2(0, -8), 10, COL_GOLD)
	text_at(WORKSHOP + Vector2(-38, -84), "부품 작업장", 17)
	text_at(WORKSHOP + Vector2(-35, 90), "부품 %d" % stored_parts, 14, ROBOT_COLORS[ROLE_CRAFT])

	# Research laboratory
	var lab_color := Color("3b3c56").lerp(Color("306c68"), float(restoration_stage) / 3.0)
	draw_rect(Rect2(LAB - Vector2(62, 39), Vector2(124, 78)), lab_color, true)
	draw_rect(Rect2(LAB - Vector2(62, 39), Vector2(124, 78)), COL_GOLD, false, 2)
	draw_circle(LAB, 12, COL_GOLD)
	text_at(LAB + Vector2(-37, -58), "연구시설", 15)
	for index in range(3):
		var light := LAB + Vector2(-32 + index * 32, 25)
		draw_rect(Rect2(light - Vector2(10, 5), Vector2(20, 10)), COL_CYAN if index < restoration_stage else Color("192533"))
	text_at(LAB + Vector2(-40, 64), "거점 복구 %d/3" % restoration_stage, 13, COL_CYAN)

	# Flowerbed used by side quest
	draw_rect(Rect2(FLOWER - Vector2(47, 32), Vector2(94, 64)), Color("365349"), true)
	draw_line(FLOWER + Vector2(0, 15), FLOWER + Vector2(0, -10), Color("67ab80"), 4)
	var petal := Color("f0a7bf") if flower_saved else Color("667780")
	for off in [Vector2(0, -23), Vector2(-12, -13), Vector2(12, -13), Vector2(0, -3)]:
		draw_circle(FLOWER + off, 9, petal)
	draw_circle(FLOWER + Vector2(0, -13), 6, COL_GOLD)
	text_at(FLOWER + Vector2(-38, -57), "작은 화단", 16)

	# Robots are moving shapes; click one to select it.
	for i in range(robots.size()):
		var r: Dictionary = robots[i]
		var position: Vector2 = r["pos"]
		var role := int(r["role"])
		draw_circle(position + Vector2(2, 5), 19, Color(0.0, 0.0, 0.0, 0.34))
		if i == selected_index:
			draw_arc(position, 23, 0.0, TAU, 32, Color.WHITE, 2.5)
		draw_circle(position, 17, ROBOT_COLORS[role])
		draw_rect(Rect2(position + Vector2(-10, -8), Vector2(20, 16)), Color("23323f"), true)
		draw_circle(position + Vector2(-5, -1), 2.4, Color.WHITE)
		draw_circle(position + Vector2(5, -1), 2.4, Color.WHITE)
		if int(r["carried"]) > 0:
			draw_circle(position + Vector2(0, -24), 5.0 + minf(int(r["carried"]), 5), COL_GOLD)
			text_at(position + Vector2(14, -21), str(r["carried"]), 12, COL_GOLD)
		var progress := robot_work_progress(r)
		if progress >= 0.0:
			draw_rect(Rect2(position + Vector2(-22, 23), Vector2(44, 4)), Color("23323f"))
			draw_rect(Rect2(position + Vector2(-22, 23), Vector2(44 * progress, 4)), ROBOT_COLORS[role])
		text_at(position + Vector2(-15, 38), "%02d %s" % [int(r["id"]), ROLE_NAMES[role]], 12, COL_TEXT)
	for effect in production_effects:
		var tint: Color = effect["color"]
		tint.a = minf(1.0, float(effect["life"]) / 0.4)
		text_at(effect["pos"] + Vector2(0, -(1.4 - float(effect["life"])) * 25.0), str(effect["text"]), 16, tint)

	text_at(Vector2(28, 694), "채광 → 광산 재고 → 운반 → 창고 → 건설·제작 → 부품", 15, COL_DIM)
	text_at(Vector2(28, 716), "주황·청록 선: 격자 경로  |  배치 취소: Esc", 13, COL_GOLD)
	draw_rect(Rect2(24, 82, 440, 38), Color("203c49"))
	var stage := goal_stage()
	var caption := "다음 목표 %d/4: %s" % [mini(stage + 1, 4), GOAL_NAMES[mini(stage, 3)]]
	if stage == 4:
		caption = "추가 목표: %s · 복구 %d/3" % [RESTORATION_NAMES[restoration_stage], restoration_stage] if restoration_stage < 3 else "거점 복구 완료! 첫 로봇 생산 기지를 재건했습니다."
	text_at(Vector2(38, 98), caption, 13, COL_GOLD)
	var detail := goal_notice if goal_notice_timer > 0.0 else "현재 %d배속 · 로봇 탭에서 운반 정책을 바꿔보세요" % play_speed
	if manual_pause:
		detail = "수동 일시정지 · 위 재개 버튼 또는 P로 계속"
	if layout_mode:
		detail = "생산 정지 · 배치 완료 버튼으로 재개"
		if moving_building > 0:
			detail = "지도 클릭으로 배치/철거 · 초록: 후보 / 빨강: 불가 · Esc: 취소"
	text_at(Vector2(38, 114), detail, 11, COL_CYAN)

func _unhandled_input(event: InputEvent) -> void:
	if help_dialog.visible or reset_dialog.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_P:
		toggle_manual_pause()
		return
	if event is InputEventMouseButton and not event.pressed:
		last_paint_cell = Vector2i(-99, -99)
	if layout_mode and moving_building in [5, 6] and event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		var point := get_global_mouse_position()
		if point.x < FIELD_W and WALK_REGION.has_point(world_cell(point)):
			paint_roads_to(world_cell(point))
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		moving_building = 0
		message = "이동 선택 취소. 배치 완료 버튼으로 생산을 재개하세요."
		update_ui()
	if layout_mode and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var point := get_global_mouse_position().snapped(Vector2(40, 40))
		if get_global_mouse_position().x < FIELD_W:
			if moving_building >= 3:
				if moving_building == 7:
					click_road_link(world_cell(get_global_mouse_position()))
				elif moving_building in [5, 6]:
					paint_roads_to(world_cell(get_global_mouse_position()))
				else:
					edit_debris(world_cell(get_global_mouse_position()), moving_building == 4)
			elif moving_building > 0:
				place_building(moving_building, point)
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var click := get_global_mouse_position()
		if click.x >= FIELD_W:
			return
		var best_index := -1
		var best_dist := 26.0
		for i in range(robots.size()):
			var distance := click.distance_to(robots[i]["pos"] as Vector2)
			if distance < best_dist:
				best_dist = distance
				best_index = i
		if best_index >= 0:
			ui_tabs.current_tab = 0
			selected_index = best_index
			select_robot.select(best_index)
			update_ui()

func haul_distance() -> float:
	return route_length(MINE + Vector2(70, 0), WAREHOUSE + Vector2(-74, 46))

func craft_distance() -> float:
	return route_length(WAREHOUSE + Vector2(0, 70), WORKSHOP + Vector2(-75, 8))

func toggle_routes() -> void:
	route_visible = not route_visible
	queue_redraw()

func toggle_layout() -> void:
	layout_mode = not layout_mode
	moving_building = 0
	message = "생산 정지. 이동할 건물 버튼을 누른 뒤 지도에 놓으세요." if layout_mode else "생산 재개. 새 위치를 향해 로봇이 이동합니다."
	update_ui()

func choose_building(kind: int) -> void:
	layout_mode = true
	moving_building = kind
	message = ("창고" if kind == 1 else "작업장") + " 위치를 지도에서 클릭하세요. Esc: 선택 취소"
	update_ui()

func valid_placement(kind: int, point: Vector2) -> bool:
	if kind != 1 and kind != 2:
		return false
	if not Rect2(100, 200, 540, 360).has_point(point):
		return false
	var other: Vector2 = WORKSHOP if kind == 1 else WAREHOUSE
	# Conservative footprint including labels and interaction ports.
	for fixed in [MINE, LAB, FLOWER, other]:
		var gap: Vector2 = (point - fixed).abs()
		if gap.x < 165 and gap.y < 165:
			return false
	var warehouse: Vector2 = point if kind == 1 else WAREHOUSE
	var workshop: Vector2 = point if kind == 2 else WORKSHOP
	if debris_overlaps_facilities(warehouse, workshop):
		return false
	if not network_connected(warehouse, workshop):
		return false
	return true

func place_building(kind: int, point: Vector2) -> bool:
	if not valid_placement(kind, point):
		message = "배치 불가: 지도 밖·시설/잔해 겹침 또는 생산 경로 차단을 확인하세요."
		update_ui()
		return false
	var changed: bool = WAREHOUSE != point if kind == 1 else WORKSHOP != point
	if kind == 1:
		WAREHOUSE = point
	else:
		WORKSHOP = point
	if changed:
		retarget_workers()
		reset_measurement()
	moving_building = 0
	message = "배치 완료! 다른 건물도 옮기거나 생산을 재개하세요."
	update_ui()
	queue_redraw()
	return true

func retarget_workers() -> void:
	for r in robots:
		# Preserve cargo and in-progress ingredients; only stationary states need retargeting.
		if int(r["role"]) == ROLE_CRAFT and str(r["state"]) == "wait_scrap":
			r["state"] = "to_warehouse"
		elif int(r["role"]) == ROLE_CRAFT and str(r["state"]) == "assembling":
			stored_scrap += 2
			r["state"] = "to_warehouse"
			r["timer"] = 0.0

func restore_layout() -> void:
	if not preset_allowed(Vector2(552, 280), Vector2(552, 515)):
		return
	layout_mode = true
	moving_building = 0
	WAREHOUSE = Vector2(552, 280)
	WORKSHOP = Vector2(552, 515)
	retarget_workers()
	invalidate_routes()
	reset_measurement()
	message = "초기 배치 복원. 재고와 연구는 유지됩니다. 생산을 재개하세요."
	update_ui()
	queue_redraw()

func apply_compact_layout() -> void:
	if not preset_allowed(Vector2(360, 280), Vector2(360, 480)):
		return
	layout_mode = true
	moving_building = 0
	WAREHOUSE = Vector2(360, 280)
	WORKSHOP = Vector2(360, 480)
	retarget_workers()
	invalidate_routes()
	reset_measurement()
	message = "단축 배치 적용. 생산을 재개하고 60초 이상 측정하세요."
	update_ui()
	queue_redraw()

func reset_measurement() -> void:
	measurement_start = elapsed
	movement_heat.clear()
	heat_start = elapsed
	part_times.clear()
	measured_parts = 0
	travel_distance = 0.0
	haul_trip_count = 0
	haul_item_count = 0
	update_ui()

func recent_rate() -> float:
	var window := minf(60.0, elapsed - measurement_start)
	return float(part_times.size()) * 60.0 / window if window > 0.0 else 0.0

func snapshot_rate() -> void:
	if elapsed - measurement_start < 60.0:
		return
	baseline_rate = recent_rate()
	baseline_assignment.clear()
	for baseline_row in robots:
		baseline_assignment.append(int(baseline_row["role"]))
	message = "비교 기준을 기록했습니다. 배치를 바꿔 60초 이상 생산한 뒤 비교하세요."
	update_ui()

func world_cell(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.y / CELL))

func cell_center(cell: Vector2i) -> Vector2:
	return Vector2(cell * CELL) + Vector2(20, 20)

func rebuild_navigation() -> void:
	navigation.region = WALK_REGION
	navigation.cell_size = Vector2(CELL, CELL)
	navigation.offset = Vector2(20, 20)
	navigation.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	navigation.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	navigation.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	navigation.update()
	# update() may keep an unchanged grid, so explicitly clear every previous solid.
	for x in range(WALK_REGION.position.x, WALK_REGION.end.x):
		for y in range(WALK_REGION.position.y, WALK_REGION.end.y):
			navigation.set_point_solid(Vector2i(x, y), false)
			navigation.set_point_weight_scale(Vector2i(x, y), 1.0 if roads.has(Vector2i(x, y)) else 1.5)
	for cell in debris:
		navigation.set_point_solid(cell, true)

func invalidate_routes() -> void:
	navigation_revision += 1

func route_between(start: Vector2, finish: Vector2) -> PackedVector2Array:
	var from := world_cell(start)
	var to := world_cell(finish)
	if not WALK_REGION.has_point(from) or not WALK_REGION.has_point(to):
		return PackedVector2Array()
	if navigation.is_point_solid(from) or navigation.is_point_solid(to):
		return PackedVector2Array()
	var result := navigation.get_point_path(from, to)
	if not result.is_empty():
		result.append(finish)
	return result

func route_length(start: Vector2, finish: Vector2) -> float:
	var path := route_between(start, finish)
	var length := 0.0
	var previous := start
	for point in path:
		length += previous.distance_to(point)
		previous = point
	return length

func draw_route(start: Vector2, finish: Vector2, tint: Color) -> void:
	var previous := start
	for point in route_between(start, finish):
		draw_line(previous, point, tint.darkened(0.25), 2)
		previous = point

func work_points(warehouse: Vector2, workshop: Vector2) -> Array[Vector2]:
	var points: Array[Vector2] = [MINE + Vector2(70, 0), warehouse + Vector2(0, 70)]
	for number in range(1, ROBOT_LIMIT + 1):
		points.append(LAB + Vector2(-30 + number * 17, 50))
		points.append(MINE + Vector2(-55, 60 + (number % 3) * 16))
		points.append(warehouse + Vector2(-74, 16 + (number % 3) * 15))
		points.append(workshop + Vector2(-75, 8 + (number % 3) * 14))
	for r in robots:
		points.append(r["pos"])
	return points

func network_connected(warehouse: Vector2, workshop: Vector2) -> bool:
	var points := work_points(warehouse, workshop)
	for point in points:
		if route_between(points[0], point).is_empty():
			return false
	return true

func in_facility(point: Vector2, warehouse: Vector2, workshop: Vector2) -> bool:
	# Include the robot radius and a tile's half size, keeping debris away from shapes.
	for location in [MINE, LAB, FLOWER, warehouse, workshop]:
		if Rect2(location - Vector2(110, 100), Vector2(220, 200)).has_point(point):
			return true
	return false

func debris_overlaps_facilities(warehouse: Vector2, workshop: Vector2) -> bool:
	for cell in debris:
		if in_facility(cell_center(cell), warehouse, workshop):
			return true
	return false

func can_add_debris(cell: Vector2i) -> bool:
	if not WALK_REGION.has_point(cell) or debris.has(cell) or roads.has(cell):
		return false
	if in_facility(cell_center(cell), WAREHOUSE, WORKSHOP):
		return false
	for point in work_points(WAREHOUSE, WORKSHOP):
		if world_cell(point) == cell:
			return false
	for r in robots:
		if Rect2(cell_center(cell) - Vector2(39, 39), Vector2(78, 78)).has_point(r["pos"]):
			return false
	return true

func choose_debris(tool: int) -> void:
	layout_mode = true
	moving_building = tool
	message = "잔해를 놓거나 철거할 칸을 클릭하세요. 막힌 배치는 자동 취소됩니다."
	update_ui()

func edit_debris(cell: Vector2i, removing: bool) -> bool:
	if removing:
		if not debris.has(cell):
			return false
		debris.erase(cell)
	else:
		if not can_add_debris(cell):
			message = "잔해 배치 불가: 시설·로봇·작업 지점과 겹치거나 지도 밖입니다."
			update_ui()
			return false
		debris.append(cell)
	rebuild_navigation()
	if not network_connected(WAREHOUSE, WORKSHOP):
		debris.erase(cell)
		rebuild_navigation()
		message = "배치 취소: 생산 경로나 로봇이 완전히 갇힙니다."
		update_ui()
		return false
	layout_mode = true
	invalidate_routes()
	reset_measurement()
	message = "잔해 철거 완료. 생산을 재개하세요." if removing else "잔해 배치 완료. 더 놓거나 생산을 재개하세요."
	update_ui()
	queue_redraw()
	return true

func clear_debris() -> void:
	layout_mode = true
	moving_building = 0
	debris.clear()
	rebuild_navigation()
	invalidate_routes()
	reset_measurement()
	message = "모든 잔해를 철거했습니다. 생산을 재개하세요."
	update_ui()
	queue_redraw()

func preset_allowed(warehouse: Vector2, workshop: Vector2) -> bool:
	if debris_overlaps_facilities(warehouse, workshop) or not network_connected(warehouse, workshop):
		message = "배치 예시 적용 불가: 겹치는 잔해를 먼저 철거하세요."
		update_ui()
		return false
	return true

func apply_debris_example() -> void:
	# Atomic edit: failure leaves all existing debris and resources unchanged.
	var previous := debris.duplicate()
	debris.clear()
	for y in range(4, 15):
		var cell := Vector2i(9, y)
		if not can_add_debris(cell):
			debris.assign(previous)
			message = "실험 잔해 적용 불가: 초기 배치로 돌리거나 로봇이 지나가기를 기다려 주세요."
			update_ui()
			return
		debris.append(cell)
	rebuild_navigation()
	if not network_connected(WAREHOUSE, WORKSHOP):
		debris.assign(previous)
		rebuild_navigation()
		message = "실험 잔해 적용 불가: 경로가 막힙니다."
		update_ui()
		return
	layout_mode = true
	moving_building = 0
	invalidate_routes()
	reset_measurement()
	message = "우회로 실험 시작. 60초 측정 후 잔해를 철거해 생산량을 비교하세요."
	update_ui()
	queue_redraw()

func set_play_speed(value: int) -> void:
	if value not in [1, 2, 4]:
		return
	play_speed = value
	update_ui()

func update_goals() -> void:
	var achieved := [total_parts >= 1, robots.size() >= 4, research_cargo or research_mining or research_workshop, total_parts >= 30]
	for index in range(goals.size()):
		if achieved[index] and not goals[index]:
			goals[index] = true
			goal_notice = "달성! " + GOAL_NAMES[index]
			goal_notice_timer = 8.0

func goal_stage() -> int:
	for index in range(goals.size()):
		if not goals[index]:
			return index
	return goals.size()

func goal_requirement(stage: int) -> String:
	match stage:
		0: return "누적 부품 %d / 1개 · 생산 체인을 지켜보세요" % total_parts
		1: return "로봇 %d / 4대 · 제작 비용: 고철 6 + 부품 3" % robots.size()
		2: return "연구 0 / 1개 · 적재함 비용: 고철 6 + 부품 2"
		3: return "누적 부품 %d / 30개 · 소비한 부품도 포함" % total_parts
	return "완료"

func goal_maximum(stage: int) -> float:
	return 4.0 if stage == 1 else (30.0 if stage == 3 else 1.0)

func goal_value(stage: int) -> float:
	match stage:
		0, 3: return float(total_parts)
		1: return float(robots.size())
		4: return 1.0
	return 0.0

func production_advice() -> String:
	if layout_mode:
		return "생산 정지 중입니다. 배치 완료 버튼으로 재개하세요."
	if manual_pause:
		return "수동 일시정지 중입니다. 위 재개 버튼이나 P를 누르세요."
	var counts := [0, 0, 0]
	for r in robots:
		counts[int(r["role"])] += 1
	if counts[ROLE_MINE] == 0:
		return "채광 로봇이 없습니다. 로봇을 선택해 채광 역할을 지정하세요."
	if counts[ROLE_HAUL] == 0:
		return "운반 로봇이 없습니다. 광산 재고가 창고로 가지 못합니다."
	if counts[ROLE_CRAFT] == 0:
		return "제작 로봇이 없습니다. 고철을 모았다면 제작 역할을 복원하세요."
	if goal_stage() == 4 and restoration_stage < 3:
		return "%s: 부품 %d/%d개. 연구 탭의 거점 복구 버튼을 확인하세요." % [RESTORATION_NAMES[restoration_stage], stored_parts, RESTORATION_COSTS[restoration_stage]]
	if goal_stage() == 1 and stored_parts >= 3 and stored_scrap < 6:
		return "부품은 준비됐습니다. 고철 6개를 모아 새 로봇을 만드세요. 필요하면 제작 역할을 잠시 바꿔보세요."
	if goal_stage() == 1 and stored_parts >= 3 and stored_scrap >= 6:
		return "새 로봇 제작 가능! 로봇 탭의 새 로봇 제작 버튼을 누르세요."
	if goal_stage() == 2 and stored_parts >= 2 and stored_scrap >= 6:
		return "확장 적재함 연구 가능! 연구 탭을 확인하세요."
	if mine_stock >= 8 and stored_scrap < 4:
		return "광산 재고가 쌓이고 있습니다. 운반 로봇을 늘리거나 창고 동선을 줄여보세요."
	if stored_scrap >= 10:
		return "창고에 고철이 쌓이고 있습니다. 제작 로봇 추가나 작업장 동선 개선을 시험하세요."
	if elapsed < 25.0:
		return "로봇이 첫 작업 지점으로 이동 중입니다. 부품 숫자를 확인하거나 배속을 올려보세요."
	return "생산 중입니다. 잔해 철거·시설 이동 전후의 최근 60초 생산량을 비교해보세요."

func show_help() -> void:
	help_dialog.popup_centered(Vector2i(650, 380))

func close_help() -> void:
	help_dialog.hide()

func make_snapshot() -> Dictionary:
	var world := {}
	for field in SAVE_FIELDS:
		world[field] = get(field)
	var clean_robots: Array[Dictionary] = []
	for r in robots:
		var clean := {}
		for field in ["id", "role", "level", "pos", "state", "timer", "carried", "done", "mined_total", "hauled_total", "crafted_total"]:
			clean[field] = r[field]
		clean_robots.append(clean)
	return {"version": 1, "world": world, "robots": clean_robots, "debris": debris.duplicate(), "part_times": part_times.duplicate(), "roads": roads.duplicate(), "efficiency_badges": efficiency_badges.duplicate(), "haul_wait_seconds": haul_wait_seconds, "baseline_assignment": baseline_assignment.duplicate(), "best_production_rate": best_production_rate}

func validate_snapshot(state: Dictionary) -> bool:
	if not SaveData.valid(state):
		return false
	# Validate on an unattached simulation so a failed load never changes the game.
	var candidate = get_script().new()
	candidate.WAREHOUSE = state["world"]["WAREHOUSE"]
	candidate.WORKSHOP = state["world"]["WORKSHOP"]
	candidate.robots.assign(state["robots"])
	candidate.debris.assign(state["debris"])
	candidate.roads.assign(state.get("roads", []))
	candidate.rebuild_navigation()
	var ok: bool = candidate.valid_placement(1, candidate.WAREHOUSE) and candidate.valid_placement(2, candidate.WORKSHOP)
	if ok:
		for r in candidate.robots:
			for cell in candidate.debris:
				if Rect2(candidate.cell_center(cell) - Vector2(19, 19), Vector2(38, 38)).grow(16.9).has_point(r["pos"]):
					ok = false
	candidate.free()
	return ok

func save_game(path: String = SAVE_PATH) -> bool:
	var state := make_snapshot()
	if not validate_snapshot(state):
		save_status.text = "저장 실패: 현재 상태를 검증하지 못했습니다."
		return false
	var error: Error = SaveData.write_file(path, state)
	if error != OK:
		save_status.text = "저장 실패: 폴더 접근 권한 또는 디스크를 확인하세요. (%d)" % error
		return false
	save_status.text = "저장 완료 · 게임 시간 %.0f초 · 이전 저장은 백업 유지" % elapsed
	return true

func load_game(path: String = SAVE_PATH) -> bool:
	var state := SaveData.read_file(path)
	# v0.6 used the same data format without restoration progress.
	if state.get("world") is Dictionary and not state["world"].has("restoration_stage"):
		state["world"]["restoration_stage"] = 0
	if state.get("world") is Dictionary:
		for field in ["haul_policy", "haul_trip_count", "haul_item_count"]:
			if not state["world"].has(field):
				state["world"][field] = 0
	if state.get("robots") is Array:
		for r in state["robots"]:
			if r is Dictionary:
				for field in ["mined_total", "hauled_total", "crafted_total"]:
					if not r.has(field):
						r[field] = 0
	if state.is_empty() or not validate_snapshot(state):
		save_status.text = "불러오기 실패: 저장 없음·손상·다른 형식. 현재 진행은 유지됩니다."
		return false
	for field in SAVE_FIELDS:
		set(field, state["world"][field])
	robots.assign(state["robots"])
	manual_pause = false
	auto_save_timer = 0.0
	movement_heat.clear()
	heat_start = elapsed
	production_effects.clear()
	debris.assign(state["debris"])
	roads.assign(state.get("roads", []))
	efficiency_badges.assign(state.get("efficiency_badges", [false, false, false]))
	haul_wait_seconds = int(state.get("haul_wait_seconds", 3))
	baseline_assignment.assign(state.get("baseline_assignment", []))
	best_production_rate = float(state.get("best_production_rate", 0.0))
	part_times.assign(state["part_times"])
	goals.assign([false, false, false, false])
	layout_mode = true
	moving_building = 0
	ui_timer = 0.0
	rebuild_navigation()
	invalidate_routes()
	refresh_robot_list()
	message = "저장한 거점을 불러왔습니다. 배치 완료 버튼으로 생산을 재개하세요."
	update_ui()
	goal_notice_timer = 0.0
	save_status.text = "불러오기 완료 · 게임 시간 %.0f초 · 생산 정지 중" % elapsed
	queue_redraw()
	return true

func load_backup() -> bool:
	return load_game(SAVE_PATH + ".bak")

func refresh_robot_list() -> void:
	select_robot.clear()
	for r in robots:
		select_robot.add_item("로봇 %02d" % int(r["id"]))
	select_robot.select(selected_index)

func request_new_game() -> void:
	reset_dialog.popup_centered(Vector2i(440, 180))

func start_new_game() -> void:
	reset_dialog.hide()
	var defaults = get_script().new()
	for field in SAVE_FIELDS:
		set(field, defaults.get(field))
	defaults.free()
	robots.clear()
	manual_pause = false
	auto_save_timer = 0.0
	movement_heat.clear()
	heat_start = elapsed
	production_effects.clear()
	add_robot(ROLE_MINE)
	add_robot(ROLE_HAUL)
	add_robot(ROLE_CRAFT)
	debris.clear()
	part_times.clear()
	roads.clear()
	efficiency_badges.assign([false, false, false])
	haul_wait_seconds = 3
	baseline_assignment.clear()
	goals.assign([false, false, false, false])
	best_production_rate = 0.0
	goal_notice = ""
	goal_notice_timer = 0.0
	layout_mode = false
	moving_building = 0
	ui_timer = 0.0
	rebuild_navigation()
	invalidate_routes()
	refresh_robot_list()
	message = "새 거점을 시작합니다. 먼저 첫 부품을 생산해보세요."
	save_status.text = "새 게임 시작 · 기존 저장 파일은 유지됩니다."
	update_ui()
	queue_redraw()

func restore_next_project() -> bool:
	if goal_stage() < 4 or restoration_stage >= 3:
		return false
	var cost: int = RESTORATION_COSTS[restoration_stage]
	if stored_parts < cost:
		return false
	stored_parts -= cost
	var completed: String = RESTORATION_NAMES[restoration_stage]
	restoration_stage += 1
	reset_measurement()
	goal_notice = "복구 완료! " + completed
	goal_notice_timer = 8.0
	message = completed + " 완료. 연구시설 표시등이 켜지고 생산 능력이 향상됐습니다."
	update_ui()
	queue_redraw()
	return true

func import_v06(path: String = "user://last_heir_v06.dat") -> bool:
	if not load_game(path):
		return false
	save_status.text = "v0.6 가져오기 완료 · v0.60에서 저장하면 새 슬롯에 보관됩니다."
	return true

func import_v07(path: String = "user://last_heir_v07.dat") -> bool:
	if not load_game(path):
		return false
	save_status.text = "v0.7 가져오기 완료 · v0.60 저장은 별도 슬롯에 보관됩니다."
	return true

func set_haul_policy(value: int) -> void:
	if value not in [0, 1, 2] or value == haul_policy:
		return
	haul_policy = value
	for r in robots:
		if int(r["role"]) == ROLE_HAUL and str(r["state"]) == "wait_mine":
			r["timer"] = 0.0
	reset_measurement()
	message = "운반 정책: " + HAUL_POLICIES[haul_policy] + ". 운반 중인 짐은 유지됩니다."
	update_ui()

func add_production_effect(point: Vector2, caption: String, tint: Color) -> void:
	if production_effects.size() >= 32:
		production_effects.pop_front()
	production_effects.append({"pos": point, "text": caption, "color": tint, "life": 1.4})

func update_production_effects(delta: float) -> void:
	for index in range(production_effects.size() - 1, -1, -1):
		production_effects[index]["life"] = float(production_effects[index]["life"]) - delta
		if float(production_effects[index]["life"]) <= 0.0:
			production_effects.remove_at(index)

func robot_work_progress(r: Dictionary) -> float:
	if str(r["state"]) == "mining":
		return clampf(1.0 - float(r["timer"]) / mining_interval(r), 0.0, 1.0)
	if str(r["state"]) == "assembling":
		return clampf(1.0 - float(r["timer"]) / crafting_interval(r), 0.0, 1.0)
	if int(r["role"]) == ROLE_HAUL and str(r["state"]) == "wait_mine":
		if haul_policy == 1:
			return clampf(float(mine_stock) / max_haul, 0.0, 1.0)
		if haul_policy == 2:
			return clampf(float(r["timer"]) / haul_wait_seconds, 0.0, 1.0)
	return -1.0

func distance_to_cell_exit(point: Vector2, direction: Vector2, cell: Vector2i) -> float:
	var distance := INF
	for axis in range(2):
		if absf(direction[axis]) > 0.000001:
			var boundary := float((cell[axis] + (1 if direction[axis] > 0.0 else 0)) * CELL)
			distance = minf(distance, (boundary - point[axis]) / direction[axis])
	return maxf(0.00001, distance)

func choose_road(tool: int) -> void:
	layout_mode = true
	moving_building = tool
	last_paint_cell = Vector2i(-99, -99)
	message = "지도를 클릭하거나 드래그하세요. 포장: 고철 1 / 철거: 고철 1 환불."
	road_link_start = Vector2i(-99, -99)
	if tool == 7:
		message = "연결할 시작 칸과 끝 칸을 차례로 클릭하세요. 고철 부족 시 포장하지 않습니다."
	update_ui()

func can_build_road(cell: Vector2i) -> bool:
	return WALK_REGION.has_point(cell) and not debris.has(cell) and not roads.has(cell) and stored_scrap >= 1

func terrain_preview_allowed(cell: Vector2i) -> bool:
	match moving_building:
		7: return WALK_REGION.has_point(cell) and not debris.has(cell)
		3: return can_add_debris(cell)
		4: return debris.has(cell)
		5: return can_build_road(cell)
		6: return roads.has(cell)
	return false

func edit_road(cell: Vector2i, removing: bool) -> bool:
	if removing:
		if not roads.has(cell):
			return false
		roads.erase(cell)
		stored_scrap += 1
	else:
		if not can_build_road(cell):
			message = "포장 불가: 고철 부족·기존 도로·잔해 또는 지도 밖입니다."
			update_ui()
			return false
		roads.append(cell)
		stored_scrap -= 1
	layout_mode = true
	rebuild_navigation()
	invalidate_routes()
	reset_measurement()
	message = "도로 철거: 고철 1 환불." if removing else "도로 포장 완료. 이 칸에서 로봇 이동 속도가 1.5배입니다."
	update_ui()
	queue_redraw()
	return true

func paint_roads_to(cell: Vector2i) -> void:
	if not WALK_REGION.has_point(cell) or cell == last_paint_cell:
		return
	var from := last_paint_cell if WALK_REGION.has_point(last_paint_cell) else cell
	var cursor := from
	var steps := maxi(absi(cell.x - from.x), absi(cell.y - from.y))
	edit_road(cursor, moving_building == 6)
	for index in range(1, steps + 1):
		var desired := Vector2i(Vector2(from).lerp(Vector2(cell), float(index) / steps).round())
		if desired.x != cursor.x:
			cursor.x = desired.x
			edit_road(cursor, moving_building == 6)
		if desired.y != cursor.y:
			cursor.y = desired.y
			edit_road(cursor, moving_building == 6)
	last_paint_cell = cell

func clear_roads() -> void:
	stored_scrap += roads.size()
	roads.clear()
	layout_mode = true
	moving_building = 0
	last_paint_cell = Vector2i(-99, -99)
	rebuild_navigation()
	invalidate_routes()
	reset_measurement()
	message = "모든 도로를 철거하고 포장 비용을 환불했습니다."
	update_ui()
	queue_redraw()

func import_v08(path: String = "user://last_heir_v08.dat") -> bool:
	if not load_game(path):
		return false
	save_status.text = "v0.8 가져오기 완료 · v0.60 저장은 별도 슬롯에 보관됩니다."
	return true

func import_v09(path: String = "user://last_heir_v09.dat") -> bool:
	if not load_game(path):
		return false
	save_status.text = "v0.9 가져오기 완료 · v0.60 저장은 별도 슬롯에 보관됩니다."
	return true

func toggle_manual_pause() -> void:
	if layout_mode:
		return
	manual_pause = not manual_pause
	update_ui()
	queue_redraw()

func set_auto_save_enabled(enabled: bool) -> void:
	auto_save_enabled = enabled
	auto_save_timer = 0.0

func tick_auto_save(delta: float, path: String = AUTO_SAVE_PATH) -> bool:
	if not auto_save_enabled:
		return false
	auto_save_timer += maxf(0.0, delta)
	if auto_save_timer < 30.0:
		return false
	auto_save_timer = 0.0
	var ok := save_game(path)
	if ok:
		save_status.text = "자동 저장 완료 · %.0f초 · 기록 탭에서 복구" % elapsed
	return ok

func restore_auto_save() -> bool:
	if load_game(AUTO_SAVE_PATH):
		return true
	return load_game(AUTO_SAVE_PATH + ".bak")

func import_previous_stage(path: String = "") -> bool:
	if not path.is_empty():
		return load_game(path)
	return import_stage_version(PREVIOUS_VERSION)

func import_selected_stage() -> bool:
	return import_stage_version("0%d" % saved_version_select.get_selected_id())

func import_stage_version(version: String) -> bool:
	if not version.is_valid_int() or int(version) < 10 or int(version) > int(PREVIOUS_VERSION):
		return false
	var manual_path := "user://last_heir_v%s.dat" % version
	var auto_path := "user://last_heir_v%s_auto.dat" % version
	var ordered := [manual_path, auto_path]
	if FileAccess.get_modified_time(auto_path) > FileAccess.get_modified_time(manual_path):
		ordered.reverse()
	for candidate in ordered:
		if FileAccess.file_exists(candidate) and load_game(candidate):
			save_status.text = "이전 단계 가져오기 완료 · 현재 버전 슬롯에 따로 저장됩니다."
			return true
	save_status.text = "이전 단계 저장을 찾지 못했거나 손상됐습니다. 현재 진행은 유지됩니다."
	return false

func toggle_heat() -> void:
	heat_visible = not heat_visible
	update_ui()
	queue_redraw()

func clear_heat() -> void:
	movement_heat.clear()
	heat_start = elapsed
	update_ui()
	queue_redraw()

func update_efficiency_badges() -> void:
	if layout_mode or elapsed - measurement_start < 60.0:
		return
	var average := float(haul_item_count) / haul_trip_count if haul_trip_count > 0 else 0.0
	var achieved := [part_times.size() >= 8, haul_trip_count >= 5 and average >= 4.0, haul_trip_count >= 5 and haul_distance() <= 160.0]
	for badge_index in range(3):
		if achieved[badge_index] and not efficiency_badges[badge_index]:
			efficiency_badges[badge_index] = true
			goal_notice = "효율 달성! " + ["안정 생산", "가득 운송", "가까운 창고"][badge_index]
			goal_notice_timer = 8.0

func assignment_roles(mode: int) -> Array[int]:
	var roles: Array[int] = []
	if mode not in [0, 1, 2]:
		return roles
	for index in range(robots.size()):
		if index < 3 or mode == 0:
			roles.append(index % 3)
		else:
			roles.append(ROLE_HAUL if mode == 1 else ROLE_CRAFT)
	return roles

func apply_assignment_preset(mode: int) -> bool:
	var roles := assignment_roles(mode)
	if roles.size() != robots.size():
		return false
	var changed := false
	for index in range(robots.size()):
		if int(robots[index]["role"]) != roles[index]:
			changed = true
	if not changed:
		message = "현재 분담이 이 설정과 같습니다. 추가 로봇부터 집중 역할이 달라집니다."
		update_ui()
		return true
	var original_selection := selected_index
	for index in range(robots.size()):
		selected_index = index
		change_role(roles[index])
	selected_index = original_selection
	select_robot.select(selected_index)
	reset_measurement()
	message = "작업 분담 적용: " + ["균형", "운반 집중", "제작 집중"][mode] + ". 짐·재료·실적은 보존했습니다."
	update_ui()
	queue_redraw()
	return true

func on_wait_selected(index: int) -> void:
	set_haul_wait(haul_wait_select.get_item_id(index))

func set_haul_wait(seconds: int) -> void:
	if seconds not in [1, 3, 6] or seconds == haul_wait_seconds:
		return
	haul_wait_seconds = seconds
	for waiting_robot in robots:
		if int(waiting_robot["role"]) == ROLE_HAUL and str(waiting_robot["state"]) == "wait_mine":
			waiting_robot["timer"] = 0.0
	reset_measurement()

func upgrade_all_cost() -> int:
	var cost := 0
	for upgrade_row in robots:
		cost += 5 + int(upgrade_row["level"]) * 3
	return cost

func upgrade_all_robots() -> bool:
	var cost := upgrade_all_cost()
	if stored_scrap < cost:
		return false
	stored_scrap -= cost
	for upgrade_row in robots:
		upgrade_row["level"] = int(upgrade_row["level"]) + 1
	reset_measurement()
	message = "전체 로봇 레벨업 완료. 이동·작업 속도가 향상됐습니다."
	update_ui()
	return true

func role_counts_text(roles: Array[int]) -> String:
	var counts := [0, 0, 0]
	for role in roles:
		counts[role] += 1
	return "채광 %d / 운반 %d / 제작 %d" % counts

func inspect_save_file(path: String) -> Dictionary:
	var state := SaveData.read_file(path)
	if state.is_empty() or not validate_snapshot(state):
		return {"valid": false}
	return {"valid": true, "time": state["world"]["elapsed"], "robots": state["robots"].size(), "scrap": state["world"]["stored_scrap"], "parts": state["world"]["stored_parts"], "roads": state.get("roads", []).size()}

func on_saved_preview_selection(_index: int) -> void:
	saved_preview_label.text = "선택한 저장 미리보기를 눌러 내용을 확인하세요."

func preview_selected_stage() -> bool:
	var version := "0%d" % saved_version_select.get_selected_id()
	var manual_path := "user://last_heir_v%s.dat" % version
	var auto_path := "user://last_heir_v%s_auto.dat" % version
	var paths := [manual_path, auto_path]
	if FileAccess.get_modified_time(auto_path) > FileAccess.get_modified_time(manual_path):
		paths.reverse()
	for path in paths:
		var info := inspect_save_file(path)
		if info["valid"]:
			saved_preview_label.text = "v0.%d %s 저장 · 게임 %.0f초\n로봇 %d대 · 고철 %d · 부품 %d · 도로 %d칸" % [int(version), "자동" if path == auto_path else "수동", info["time"], info["robots"], info["scrap"], info["parts"], info["roads"]]
			return true
	saved_preview_label.text = "읽을 수 있는 저장이 없습니다. 현재 진행은 유지됩니다."
	return false

func production_flow() -> Dictionary:
	var flow := {"hauling": 0, "craft_input": 0, "moving": 0, "working": 0, "waiting": 0}
	for flow_row in robots:
		var state := str(flow_row["state"])
		if int(flow_row["role"]) == ROLE_HAUL:
			flow["hauling"] += int(flow_row["carried"])
		if int(flow_row["role"]) == ROLE_CRAFT:
			flow["craft_input"] += int(flow_row["carried"]) + (2 if state == "assembling" else 0)
		if state.begins_with("to_"):
			flow["moving"] += 1
		elif state in ["mining", "assembling"]:
			flow["working"] += 1
		else:
			flow["waiting"] += 1
	return flow

func placement_feedback(kind: int, point: Vector2) -> Dictionary:
	var info := {"valid": false, "reason": "배치할 시설을 선택하세요.", "haul": 0.0, "craft": 0.0}
	if kind not in [1, 2]:
		return info
	if not Rect2(100, 200, 540, 360).has_point(point):
		info["reason"] = "지도 배치 범위 밖입니다."
		return info
	var other: Vector2 = WORKSHOP if kind == 1 else WAREHOUSE
	for fixed in [MINE, LAB, FLOWER, other]:
		var gap: Vector2 = (point - fixed).abs()
		if gap.x < 165 and gap.y < 165:
			info["reason"] = "다른 시설과 너무 가깝습니다."
			return info
	var warehouse: Vector2 = point if kind == 1 else WAREHOUSE
	var workshop: Vector2 = point if kind == 2 else WORKSHOP
	if debris_overlaps_facilities(warehouse, workshop):
		info["reason"] = "잔해와 겹칩니다."
		return info
	if not network_connected(warehouse, workshop):
		info["reason"] = "필수 작업 경로가 막힙니다."
		return info
	info["valid"] = true
	info["reason"] = "배치 가능 · 클릭으로 확정"
	info["haul"] = route_length(MINE + Vector2(70, 0), warehouse + Vector2(-74, 46))
	info["craft"] = route_length(warehouse + Vector2(0, 70), workshop + Vector2(-75, 8))
	return info

func update_placement_label() -> void:
	if layout_mode and moving_building == 7:
		if WALK_REGION.has_point(road_link_start):
			var quote := road_link_quote(road_link_start, world_cell(get_global_mouse_position()))
			placement_label.text = "경로 포장: 고철 %d 필요 · %s" % [quote["cost"], quote["reason"]]
		else:
			placement_label.text = "첫 클릭: 시작 칸 · 두 번째 클릭: 끝 칸"
	elif layout_mode and moving_building in [1, 2]:
		var info := placement_feedback(moving_building, get_global_mouse_position().snapped(Vector2(40, 40)))
		placement_label.text = str(info["reason"])
		if info["valid"]:
			placement_label.text += "\n예상 편도: 운반 %.0fpx · 제작 %.0fpx" % [info["haul"], info["craft"]]
	else:
		placement_label.text = "시설 이동 선택 후 지도 위에서 예상 거리를 확인하세요."

func road_link_quote(start: Vector2i, finish: Vector2i) -> Dictionary:
	var cells: Array[Vector2i] = []
	var path := route_between(cell_center(start), cell_center(finish))
	if path.is_empty():
		return {"valid": false, "cost": 0, "cells": cells, "reason": "연결할 수 없는 칸"}
	for point in path:
		var cell := world_cell(point)
		if not roads.has(cell) and not cells.has(cell):
			cells.append(cell)
	return {"valid": stored_scrap >= cells.size(), "cost": cells.size(), "cells": cells, "reason": "클릭으로 포장" if stored_scrap >= cells.size() else "고철 부족"}

func build_road_link(start: Vector2i, finish: Vector2i) -> bool:
	var quote := road_link_quote(start, finish)
	if not quote["valid"]:
		message = "경로 포장 실패: " + str(quote["reason"])
		update_ui()
		return false
	stored_scrap -= int(quote["cost"])
	roads.append_array(quote["cells"])
	layout_mode = true
	moving_building = 0
	road_link_start = Vector2i(-99, -99)
	rebuild_navigation()
	invalidate_routes()
	reset_measurement()
	message = "경로 포장 완료. 고철 %d개를 사용했습니다." % int(quote["cost"])
	return true

func click_road_link(cell: Vector2i) -> void:
	if not WALK_REGION.has_point(cell) or debris.has(cell):
		return
	if not WALK_REGION.has_point(road_link_start):
		road_link_start = cell
		update_ui()
	else:
		build_road_link(road_link_start, cell)






























































# Ancestor UI layers may temporarily hide/disable a control before the active
# layer restores it. Publish only final states so a held mouse press survives.
var ui_batch_active:=false
var ui_pending:Dictionary={}
func ui_set(control:Control,property:String,value:Variant) -> void:
	if ui_batch_active:
		if not ui_pending.has(control):ui_pending[control]={}
		ui_pending[control][property]=value
	elif control.get(property)!=value:control.set(property,value)
func ui_get(control:Control,property:String) -> Variant:
	if ui_batch_active and ui_pending.has(control) and ui_pending[control].has(property):return ui_pending[control][property]
	return control.get(property)
func ui_publish() -> void:
	ui_batch_active=false
	for control in ui_pending:
		if not is_instance_valid(control):continue
		for property in ui_pending[control]:
			if control.get(property)!=ui_pending[control][property]:
				control.set(property,ui_pending[control][property])
	ui_pending.clear()
