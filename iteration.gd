extends "res://automation.gd"
const DEV_STAGE := 10
var ore_saved := 0
var supply_started := false
var supply_complete := false
var supply_timer := 0.0
var supply_button: Button
var salvage_enabled := false
var salvage_timer := 0.0
var salvage_button: Button
var built_sites: Array[int] = []
var aux_building := -1
var aux_timer := 0.0
var install_buttons: Array[Button] = []
const EXPANSIONS := [[Vector2i(10, 10), Vector2i(11, 10)], [Vector2i(10, 13), Vector2i(11, 13)]]
const EXPANSION_NAMES := ["자재 폐허", "정비 폐허"]
const EXPANSION_PORTS := [Vector2(380, 380), Vector2(460, 580)]
var expansion_cells: Array[Vector2i] = [Vector2i(10, 10), Vector2i(11, 10), Vector2i(10, 13), Vector2i(11, 13)]
var expansion_job := -1
var completed_sites: Array[int] = []
var recovered_scrap := 0
var expansion_info: Label
var site_buttons: Array[Button] = []
const SCRAP_COSTS := [0, 2, 4, 6, 12, 8, 16]
var spent_scrap := 0
var workshop_scrap := 0
var pending_orders: Array[int] = []
var cancel_buttons: Array[Button] = []
var speed_info: Label
var active_cancel_button: Button

func create_ui() -> void:
	super.create_ui()
	var speed_bar := HBoxContainer.new()
	demo_tabs.get_parent().add_child(speed_bar)
	demo_tabs.get_parent().move_child(speed_bar, demo_tabs.get_index())
	for rate in [1, 2, 4, 8]:
		var button := action_button(speed_bar, "%d배" % rate, set_play_speed.bind(rate))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speed_info = label(ops, "", 13, Color("9ddbe4"))
	ops.move_child(speed_info, 0)
	active_cancel_button = action_button(plans, "진행 중 조립 취소 · 재료 반환", cancel_assembly)
	plans.move_child(active_cancel_button, queue_info.get_index() + 1)
	for index in range(3):
		var button := action_button(plans, "대기 예약 취소", cancel_pending.bind(index))
		plans.move_child(button, queue_info.get_index() + 2 + index)
		cancel_buttons.append(button)
	expansion_info = label(ops, "", 14, Color("d5cca4"))
	for index in range(2):
		var button := action_button(ops, "", assign_expansion.bind(index))
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		site_buttons.append(button)
	for index in range(2):
		var button := action_button(plans, "", install_expansion.bind(index))
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		install_buttons.append(button)
	salvage_button = action_button(ops, "외곽 잔해 회수", toggle_salvage)
	salvage_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	supply_button = action_button(projects, "추가 목표 · 다음 거점 준비품", start_supply)
	supply_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func set_play_speed(value: int) -> void:
	if value not in [1, 2, 4, 8]:
		return
	play_speed = value
	used_test_speed = used_test_speed or value > 1
	update_ui()

func update_ui() -> void:
	super.update_ui()
	if speed_info != null:
		speed_info.text = "테스트 속도 %d배 · P: 정지 / 재개" % play_speed
		for index in range(recipe_buttons.size()):
			recipe_buttons[index].text += " · 고철 %d" % SCRAP_COSTS[index]
			ui_set(recipe_buttons[index],"disabled",recipe_done(index) or has_job(index) or not can_plan(index) or pending_orders.size() >= 3)
			if has_job(index):
				recipe_buttons[index].text += "\n예약됨"
			ui_set(recipe_buttons[index],"visible",not recipe_done(index) and can_plan(index) and not has_job(index))
		demo_info.text += "\n고철 사용 %d · 창고 수요 목표 %d" % [spent_scrap, warehouse_target()]
		queue_info.text += "\n제작소 원료 %d/8 · 운반 로봇이 보충합니다." % workshop_scrap
		for index in range(cancel_buttons.size()):
			ui_set(cancel_buttons[index],"visible",index < pending_orders.size())
			if index < pending_orders.size():
				cancel_buttons[index].text = "대기 %d · %s / 취소" % [index + 1, RECIPES[pending_orders[index]]]
		if not pending_orders.is_empty():
			queue_info.text += "\n예약 %d/3 · 재료는 작업 시작 시 사용" % pending_orders.size()
			if assembly < 0 and aux_building < 0:
				var first := pending_orders[0]
				queue_info.text += "\n다음: %s\n부족한 재료: 부품 %d / 고철 %d" % [RECIPES[first], maxi(0, COSTS[first] - stored_parts), maxi(0, SCRAP_COSTS[first] - stored_scrap)]
				if not recipe_unlocked(first):
					queue_info.text += "\n선행 조건: " + recipe_requirement(first)
		if active_cancel_button != null:
			ui_set(active_cancel_button,"visible",assembly >= 0 or aux_building >= 0 or supply_started and not supply_complete)
		if expansion_info != null:
			expansion_info.text = "철거 담당: " + ("초기 발전기 부지 작업" if not site_cleared else EXPANSION_NAMES[expansion_job] + " 정리 중" if expansion_job >= 0 else "다음 폐허 지정을 기다립니다") + "\n폐허에서 회수한 고철 %d" % recovered_scrap
			for index in range(site_buttons.size()):
				site_buttons[index].text = ("✓ 확보 완료 · " if completed_sites.has(index) else "철거 지시 · ") + EXPANSION_NAMES[index]
				ui_set(site_buttons[index],"disabled",robots.size() < 4 or not site_cleared or completed_sites.has(index))
			for index in range(install_buttons.size()):
				install_buttons[index].text = ("✓ " if built_sites.has(index) else "설치 · ") + ("자재 중계소 · 운반 적재량 증가" if index == 0 else "보조 제작대 · 제작 단축 / 고철 절약") + "\n고철 8 + 부품 3 / 해당 폐허 확보 필요"
				ui_set(install_buttons[index],"disabled",built_sites.has(index) or aux_building == index or not completed_sites.has(index) or assembly >= 0 or aux_building >= 0 or stored_parts < 3 or stored_scrap < 8)
		if aux_building >= 0:
			queue_info.text = "확장 시설 조립 중 · %.1f초 남음" % aux_timer
		if salvage_button != null:
			salvage_button.text = "철거 로봇 외곽 잔해 회수 · " + ("켜짐 / 끄기" if salvage_enabled else "꺼짐 / 켜기") + "\n자재 중계소 설치 후 · 창고 수요에 맞춰 작업"
			ui_set(salvage_button,"disabled",not built_sites.has(0))
		roster_info.text = "작업 로봇이 없습니다." if robots.is_empty() else "로봇이 멈춘 이유 / 하는 일"
		for robot in robots:
			roster_info.text += "\n%s: %s" % [RECIPES[int(robot.role)], robot_reason(robot)]
		if supply_button != null:
			supply_button.text = "✓ 다음 거점 준비품 완료" if supply_complete else "준비품 조립 중 · %.1f초" % supply_timer if supply_started else "추가 목표 · 다음 거점 준비품\n첫 송신 + 확장 시설 1곳 / 고철 12 + 부품 10"
			ui_set(supply_button,"disabled",supply_started or not transmitter_restored or built_sites.is_empty() or stored_parts < 10 or stored_scrap < 12)
			quest_info.text += "\n\n확장 운영 목표\n%s 확장 시설 1곳 가동\n%s 다음 거점 준비품 조립" % ["✓" if not built_sites.is_empty() else "□", "✓" if supply_complete else "□"]
		if ore_saved > 0:
			queue_info.text += "\n보조 제작대가 절약한 고철 %d" % ore_saved
		if supply_started and not supply_complete:
			queue_info.text = "다음 거점 준비품 조립 중 · %.1f초" % supply_timer
		if expansion_info != null:
			ui_set(expansion_info,"visible",robots.size() >= 4)
			for button in site_buttons:
				ui_set(button,"visible",robots.size() >= 4)
			for button in install_buttons:
				ui_set(button,"visible",site_cleared)
			ui_set(salvage_button,"visible",built_sites.has(0))
			ui_set(supply_button,"visible",transmitter_restored)

func scrap_reserve() -> int:
	if not pending_orders.is_empty():
		return SCRAP_COSTS[pending_orders[0]]
	var next := robots.size() if robots.size() < 4 else (4 if not power_restored else 5 if not tier_two else 6)
	return 0 if transmitter_restored else SCRAP_COSTS[next]

func warehouse_target() -> int:
	return maxi(12, scrap_reserve() + 6)

func parts_target() -> int:
	if not pending_orders.is_empty():
		return maxi(6, COSTS[pending_orders[0]])
	if transmitter_restored:
		return 10
	var next := robots.size() if robots.size() < 4 else (4 if not power_restored else 5 if not tier_two else 6)
	return maxi(6, COSTS[next])

func robot_reason(robot: Dictionary) -> String:
	if robot.role == 2 and supply_started and not supply_complete:
		return "다음 거점 준비품 조립"
	match int(robot.role):
		0: return "회수장 재고 충분 · 수요 대기" if mine_stock >= 8 else "고철 회수"
		1: return "제작소 원료 공급" if robot.state in ["feed_pick", "feed_drop"] else "창고 재고 충분 · 수요 대기" if stored_scrap >= warehouse_target() and robot.carried == 0 else "회수장 → 창고 운반"
		2: return "조립 예약 처리" if assembly >= 0 or aux_building >= 0 else "부품 목표 충족 · 수요 대기" if stored_parts >= parts_target() else "제작소 원료 대기" if workshop_scrap < 2 and robot.state != "assembling" else "부품 제작"
		3: return "첫 부지 확보" if not site_cleared else EXPANSION_NAMES[expansion_job] + " 철거" if expansion_job >= 0 else "외곽 회수 · 수요에 맞춰 작업" if salvage_enabled and built_sites.has(0) else "다음 폐허 지정 대기"
	return "대기"

func toggle_salvage() -> void:
	if built_sites.has(0):
		salvage_enabled = not salvage_enabled
	update_ui()

func start_recipe(index: int) -> bool:
	if index < 0 or index >= SCRAP_COSTS.size() or stored_scrap < SCRAP_COSTS[index]:
		return false
	if not super.queue_recipe(index):
		return false
	stored_scrap -= SCRAP_COSTS[index]
	spent_scrap += SCRAP_COSTS[index]
	update_ui()
	return true

func has_job(index: int) -> bool:
	return assembly == index or pending_orders.has(index)

func can_plan(index: int) -> bool:
	if index < 0 or index >= 7:
		return false
	if index == 0:
		return true
	var previous := index - 1
	return recipe_done(previous) or has_job(previous)

func queue_recipe(index: int) -> bool:
	if not can_plan(index) or recipe_done(index) or has_job(index) or pending_orders.size() >= 3:
		return false
	pending_orders.append(index)
	update_ui()
	return true

func simulation_step(delta: float) -> void:
	if event_key.is_empty() and assembly < 0 and aux_building < 0 and not pending_orders.is_empty() and not (demo_finished and not free_play):
		var index := pending_orders[0]
		if recipe_unlocked(index) and start_recipe(index):
			pending_orders.pop_front()
	super.simulation_step(delta)

func cancel_pending(index: int) -> void:
	if index < 0 or index >= pending_orders.size():
		return
	pending_orders.resize(index)
	message = "선택한 예약과 그 이후 예약을 해제했습니다. 대기 예약은 재료를 사용하지 않습니다."
	update_ui()

func cancel_assembly() -> void:
	if aux_building >= 0:
		stored_parts += 3
		spent_parts -= 3
		stored_scrap += 8
		spent_scrap -= 8
		aux_building = -1
		aux_timer = 0
		update_ui()
		return
	if supply_started and not supply_complete:
		stored_parts += 10
		spent_parts -= 10
		stored_scrap += 12
		spent_scrap -= 12
		supply_started = false
		supply_timer = 0
		update_ui()
		return
	if assembly < 0:
		return
	stored_parts += COSTS[assembly]
	spent_parts -= COSTS[assembly]
	stored_scrap += SCRAP_COSTS[assembly]
	spent_scrap -= SCRAP_COSTS[assembly]
	assembly = -1
	assembly_timer = 0
	pending_orders.clear()
	if human_phase == "assembly":
		human_phase = "idle"
	if robots.size() >= 3 and robots[2].state != "assembling":
		robots[2].state = "wait_scrap"
	message = "진행 조립을 취소하고 재료를 돌려받았습니다. 후속 예약도 해제했습니다."
	update_ui()

func process_human(step: float) -> void:
	var active := human_active
	if human_phase == "idle" and assembly < 0 and active and robots.size() < 3 and stored_scrap < scrap_reserve() + 2:
		if robots.size() < 2 and mine_stock > 0:
			human_phase = "haul_pick"
		elif robots.is_empty():
			human_phase = "mine_walk"
		else:
			human_active = false
	super.process_human(step)
	human_active = active

func process_miner(robot: Dictionary, step: float) -> void:
	if mine_stock >= 8:
		if robot.state == "mining":
			robot.state = "wait_mine"
		return
	super.process_miner(robot, step)

func process_hauler(robot: Dictionary, step: float) -> void:
	if robots.size() >= 3:
		if robot.carried == 0 and robot.state not in ["feed_pick", "feed_drop"] and workshop_scrap <= (6 if int(get("power_mode")) == 2 else 4) and stored_scrap >= scrap_reserve() + 2 and (int(get("power_mode")) != 1 or stored_scrap >= warehouse_target() - 4 or workshop_scrap == 0):
			robot.state = "feed_pick"
		if robot.state == "feed_pick":
			if approach(robot, warehouse_supply_port(), step):
				var amount := mini(6 if built_sites.has(0) else 4, mini(8 - workshop_scrap, maxi(0, stored_scrap - scrap_reserve())))
				if amount >= 2:
					stored_scrap -= amount
					robot.carried = amount
					robot.state = "feed_drop"
				else:
					robot.state = "to_mine"
			return
		if robot.state == "feed_drop":
			if approach(robot, workshop_port({}), step):
				workshop_scrap += robot.carried
				robot.carried = 0
				robot.state = "to_mine"
			return
	if stored_scrap >= warehouse_target() and robot.carried == 0:
		return
	var old_capacity := max_haul
	max_haul = 6 if built_sites.has(0) else 4
	super.process_hauler(robot, step)
	max_haul = old_capacity

func process_crafter(robot: Dictionary, step: float) -> void:
	if supply_started and not supply_complete and process_supply(step):
		return
	if aux_building >= 0:
		aux_timer -= step
		if aux_timer <= 0:
			built_sites.append(aux_building)
			milestones["자재 중계소" if aux_building == 0 else "보조 제작대"] = elapsed
			aux_building = -1
			human_grid = null
			rebuild_navigation()
			invalidate_routes()
		return
	if stored_parts >= parts_target() and robot.state != "assembling":
		robot.state = "wait_scrap"
		return
	if robot.state == "assembling":
		super.process_crafter(robot, step)
		return
	robot.state = "wait_scrap"
	var input_cost := 1 if built_sites.has(1) else 2
	if workshop_scrap >= input_cost:
		workshop_scrap -= input_cost
		ore_saved += 2 - input_cost
		robot.state = "assembling"
		robot.timer = crafting_interval(robot)

func crafting_interval(_robot: Dictionary) -> float:
	return (1.2 if tier_two else 2.0) * (0.7 if built_sites.has(1) else 1.0)

func mine_display_limit() -> int:
	return 8

func install_expansion(index: int) -> bool:
	if index < 0 or index > 1 or not completed_sites.has(index) or built_sites.has(index) or aux_building >= 0 or assembly >= 0 or stored_parts < 3 or stored_scrap < 8:
		return false
	stored_parts -= 3
	spent_parts += 3
	stored_scrap -= 8
	spent_scrap += 8
	aux_building = index
	aux_timer = 6
	update_ui()
	return true

func demo_next_goal() -> String:
	if transmitter_restored:
		return "확장 운영 목표 완료 · 다음 거점 준비품 확보" if supply_complete else "추가 목표 · 확장 시설 가동 → 다음 거점 준비품"
	if site_cleared and completed_sites.is_empty() and expansion_job < 0:
		return "선택 확장 · 지도에서 자재 / 정비 폐허를 지정하세요"
	return super.demo_next_goal()

func _unhandled_input(event: InputEvent) -> void:
	if event_key.is_empty() and not storage_layer.visible and not completion_dialog.visible and not restart_dialog.visible and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var point := get_global_mouse_position()
		for index in range(2):
			if Rect2(392, 380 if index == 0 else 500, 100, 100).has_point(point):
				if completed_sites.has(index):
					demo_tabs.current_tab = 1
					message = "확보한 부지의 시설은 부품제작소에서 조립합니다."
					update_ui()
				else:
					assign_expansion(index)
				get_viewport().set_input_as_handled()
				return
	super._unhandled_input(event)

func start_supply() -> bool:
	if supply_started or not transmitter_restored or built_sites.is_empty() or stored_parts < 10 or stored_scrap < 12 or assembly >= 0 or aux_building >= 0:
		return false
	stored_parts -= 10
	spent_parts += 10
	stored_scrap -= 12
	spent_scrap += 12
	supply_started = true
	supply_timer = 12
	free_play = true
	update_ui()
	return true

func solid_footprints(warehouse: Vector2, workshop: Vector2) -> Array[Rect2]:
	var footprints := super.solid_footprints(warehouse, workshop)
	for index in built_sites:
		footprints.append(Rect2(Vector2(392, 396 if index == 0 else 516), Vector2(56, 44)))
	return footprints

func rebuild_navigation() -> void:
	super.rebuild_navigation()
	for cell in expansion_cells:
		navigation.set_point_solid(cell, true)

func assign_expansion(index: int) -> bool:
	if index < 0 or index > 1 or robots.size() < 4 or not site_cleared or completed_sites.has(index):
		return false
	expansion_job = index
	demolition_timer = 0
	message = EXPANSION_NAMES[index] + " 철거를 지정했습니다. 작업 장소로 이동합니다."
	update_ui()
	return true

func process_demolition(robot: Dictionary, step: float) -> void:
	if not site_cleared:
		super.process_demolition(robot, step)
		return
	if expansion_job < 0:
		robot.state = "idle"
		if salvage_enabled and built_sites.has(0) and stored_scrap < warehouse_target():
			if approach(robot, EXPANSION_PORTS[0], step):
				robot.state = "demolishing"
				salvage_timer += step
				if salvage_timer >= 6:
					salvage_timer = 0
					var recovered := mini(4, warehouse_target() - stored_scrap)
					stored_scrap += recovered
					total_mined += recovered
					recovered_scrap += recovered
		return
	robot.state = "to_site"
	if not approach(robot, EXPANSION_PORTS[expansion_job], step):
		return
	robot.state = "demolishing"
	demolition_timer += step
	if demolition_timer < 3:
		return
	demolition_timer = 0
	for cell in EXPANSIONS[expansion_job]:
		if expansion_cells.has(cell):
			expansion_cells.erase(cell)
			stored_scrap += 3
			total_mined += 3
			recovered_scrap += 3
			break
	var remains := false
	for cell in EXPANSIONS[expansion_job]:
		remains = remains or expansion_cells.has(cell)
	if not remains:
		completed_sites.append(expansion_job)
		message = EXPANSION_NAMES[expansion_job] + " 확보 완료. 다른 폐허를 지정할 수 있습니다."
		expansion_job = -1
	human_grid = null
	rebuild_navigation()
	invalidate_routes()

func extra_facility_entities() -> Array[Dictionary]:
	var entities := super.extra_facility_entities()
	for cell in expansion_cells:
		entities.append({"kind": "debris", "depth": cell_center(cell).y, "cell": cell})
	for index in built_sites:
		entities.append({"kind": "extension_depot" if index == 0 else "extension_workshop", "depth": 440 if index == 0 else 560})
	for index in range(2):
		if not completed_sites.has(index):
			entities.append({"kind": "site_label_a" if index == 0 else "site_label_b", "depth": 440 if index == 0 else 560})
	return entities

func paint_extra_facility(kind: String) -> void:
	if kind in ["site_label_a", "site_label_b"]:
		var point := Vector2(392, 380 if kind == "site_label_a" else 500)
		draw_style_box(styled(Color("17292c"), Color("647975"), 3), Rect2(point, Vector2(88, 23)))
		text_at(point + Vector2(6, 16), "자재 폐허" if kind == "site_label_a" else "정비 폐허", 11, Color("d9cfaa"))
	elif kind == "extension_depot":
		paint_piece(1, Vector2(420, 450), Vector2(74, 62))
		text_at(Vector2(385, 466), "자재 중계소", 11, Color("b5d7de"))
	elif kind == "extension_workshop":
		paint_piece(2, Vector2(420, 570), Vector2(74, 60))
		text_at(Vector2(385, 586), "보조 제작대", 11, Color("c3dba5"))
	else:
		super.paint_extra_facility(kind)

func iteration_fields() -> Array[String]:
	return ["spent_scrap", "workshop_scrap", "pending_orders", "expansion_cells", "expansion_job", "completed_sites", "recovered_scrap", "built_sites", "aux_building", "aux_timer", "salvage_enabled", "salvage_timer", "used_test_speed", "ore_saved", "supply_started", "supply_complete", "supply_timer"]

func campaign_snapshot() -> Dictionary:
	var state := super.campaign_snapshot()
	state["iteration_version"] = 2
	for field in iteration_fields():
		state[field] = get(field)
	return state.duplicate(true)

func valid_campaign(state: Dictionary) -> bool:
	var checked := state.duplicate(true)
	if checked.get("robots") is Array:
		for robot in checked.robots:
			if robot is Dictionary and robot.get("state") in ["feed_pick", "feed_drop"]:
				robot.state = "to_warehouse"
	if not super.valid_campaign(checked) or state.get("iteration_version") != 2:
		return false
	for field in iteration_fields():
		if not state.has(field) or typeof(state[field]) != typeof(get(field)):
			return false
	for field in ["spent_scrap", "workshop_scrap", "recovered_scrap", "ore_saved"]:
		if not SaveData.number_between(state[field], 0, 100000000):
			return false
	if state.workshop_scrap > 8 or state.pending_orders.size() > 3 or state.aux_building < -1 or state.aux_building > 1 or state.expansion_job < -1 or state.expansion_job > 1:
		return false
	for field in ["aux_timer", "salvage_timer", "supply_timer"]:
		if not SaveData.number_between(state[field], -0.2, 100):
			return false
	var orders: Array = []
	for order in state.pending_orders:
		if not order is int or order < 0 or order > 6 or order == state.assembly or orders.has(order):
			return false
		orders.append(order)
	for field in ["completed_sites", "built_sites"]:
		var unique: Array = []
		for index in state[field]:
			if not index is int or index not in [0, 1] or unique.has(index):
				return false
			unique.append(index)
	for index in state.built_sites:
		if not state.completed_sites.has(index):
			return false
	if state.supply_complete and not state.supply_started or state.supply_started and (not state.transmitter_restored or state.built_sites.is_empty()):
		return false
	if state.aux_building >= 0 and (not state.completed_sites.has(state.aux_building) or state.built_sites.has(state.aux_building) or state.assembly >= 0):
		return false
	if state.ore_saved > state.total_parts + 1 or state.recovered_scrap > state.total_mined:
		return false
	var cells: Array = []
	for cell in state.expansion_cells:
		if cell not in EXPANSIONS[0] and cell not in EXPANSIONS[1] or cells.has(cell):
			return false
		cells.append(cell)
	for index in state.completed_sites:
		for cell in EXPANSIONS[index]:
			if cells.has(cell):
				return false
	var ore: int = state.mine_stock + state.stored_scrap + state.workshop_scrap + state.human_cargo + state.total_parts * 2 + state.spent_scrap - state.ore_saved
	for robot in state.robots:
		ore += robot.carried + (2 if robot.role == 2 and robot.state == "assembling" else 0)
	if ore != state.total_mined:
		return false
	return true

func load_campaign(path: String = "user://automation.dat") -> bool:
	var state := SaveData.read_file(path)
	if not valid_campaign(state) or not super.load_campaign(path):
		return false
	for field in iteration_fields():
		var current: Variant = get(field)
		if current is Array:
			current.assign(state[field])
		else:
			set(field, state[field])
	human_grid = null
	rebuild_navigation()
	invalidate_routes()
	update_ui()
	return true


func process_supply(step: float) -> bool:
	supply_timer = maxf(0, supply_timer - step)
	if supply_timer == 0:
		supply_complete = true
		milestones["다음 거점 준비품"] = elapsed
		message = "확장 운영 목표 완료. 다음 거점으로 보낼 준비품을 만들었습니다."
		completion_dialog.title = "확장 운영 목표 완료"
		completion_dialog.dialog_text = "첫 신호와 확장 시설을 연결해 다음 거점의 준비품을 확보했습니다.\n\n고철 사용 %d · 재료 절약 %d\n외곽 회수 %d · 설치한 확장 시설 %d곳\n\nP로 작업을 재개하며 계속 운영할 수 있습니다." % [spent_scrap, ore_saved, recovered_scrap, built_sites.size()]
		completion_dialog.popup_centered(Vector2i(520, 290))
		manual_pause = true
	return true


