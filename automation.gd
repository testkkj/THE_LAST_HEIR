extends "res://facilities.gd"

const SITE := [Vector2i(6, 4), Vector2i(7, 4), Vector2i(6, 5), Vector2i(7, 5)]
const RECIPES := ["회수 로봇", "운반 로봇", "제작 로봇", "철거 로봇", "발전기 조립 키트", "제작 로봇 II", "송신기 조립 키트"]
const COSTS := [2, 3, 4, 5, 8, 6, 12]
const AUTO_FIELDS := ["mine_stock", "stored_scrap", "stored_parts", "total_mined", "total_delivered", "total_parts", "elapsed", "human_pos", "human_phase", "human_timer", "human_cargo", "human_active", "assembly", "assembly_timer", "spent_parts", "site_cleared", "demolition_timer", "power_restored", "transmitter_restored", "tier_two", "named_robot", "flower_saved", "demo_finished", "free_play", "human_work_seconds", "milestones", "story_seen", "story_log", "completion_record"]
var bootstrapping := true
var human_pos := Vector2(128, 623)
var human_phase := "idle"
var human_timer := 0.0
var human_cargo := 0
var human_active := false
var human_work_seconds := 0.0
var assembly := -1
var assembly_timer := 0.0
var spent_parts := 0
var site_cleared := false
var demolition_timer := 0.0
var tier_two := false
var milestones: Dictionary = {}
var human_grid: AStarGrid2D
var human_info: Label
var queue_info: Label
var roster_info: Label
var quest_info: Label
var human_button: Button
var recipe_buttons: Array[Button] = []

func add_robot(role: int) -> void:
	if not bootstrapping:
		super.add_robot(mini(role, 2))
		robots.back().role = role
		robots.back().pos = workshop_port({})

func _ready() -> void:
	super._ready()
	bootstrapping = false
	debris.assign(SITE)
	roads.clear()
	human_grid = null
	rebuild_navigation()
	message = "남자와 AI, 낡은 제작대만 남았습니다. 로봇 관리에서 사람 작업을 예약하세요."
	update_ui()

func create_ui() -> void:
	super.create_ui()
	for column in [ops, plans, projects]:
		for child in column.get_children():
			child.hide()
	label(ops, "사람이 하던 일을 로봇에게", 19, Color("eed5a3"))
	human_info = label(ops, "", 14)
	human_button = action_button(ops, "사람 작업 예약하기", toggle_human)
	label(ops, "한 번 예약하면 필요한 회수·운반·제작을 이어갑니다. 로봇이 맡은 일은 사람이 하지 않습니다.", 13, Color("a7c7ce"))
	roster_info = label(ops, "", 14)
	label(plans, "부품제작소 · 조립 예약", 19, Color("eed5a3"))
	queue_info = label(plans, "", 14)
	for index in range(RECIPES.size()):
		var button := action_button(plans, "", queue_recipe.bind(index))
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		recipe_buttons.append(button)
	label(plans, "로봇과 시설 키트는 이곳에서 만듭니다. 초기 조립은 남자가, 제작 로봇 완성 후에는 로봇이 맡습니다. 도로는 이번 성장 실험에서 사용하지 않습니다.", 13, Color("a7c7ce"))
	quest_info = label(projects, "", 15, Color("e8d39c"))
	action_button(projects, "부품제작소 열기 →", open_facilities)
	action_button(projects, "[남겨진 흔적 이벤트] 익숙한 호출", give_name)
	action_button(projects, "[남겨진 흔적 이벤트] 쓸모없는 작은 정원", care_flower)
	label(projects, "상위 기술: 발전기 → 제작 로봇 II → 송신기 정밀 조립. 남겨진 흔적 이벤트는 선택 활동입니다.", 13, Color("a7c7ce"))
	demo_tabs.set_tab_title(1, "부품제작소")
	demo_layout.hide()
	for child in journal.get_children():
		if child is Label and child.text.contains("v0.60"):
			child.text = "자동화 성장 실험 · 이전 데모와 별도 저장입니다."
		elif child is Label and child.text.contains("일반 진행은"):
			child.text = "기본 1배속 · P: 정지/재개\n조립 예약은 한 번에 하나씩 진행됩니다."

func update_ui() -> void:
	if human_info == null:
		return
	demo_info.text = "회수장 %d · 창고 고철 %d · 부품 %d\n경과 %02d:%02d · 로봇 %d/4" % [mine_stock, stored_scrap, stored_parts, int(elapsed) / 60, int(elapsed) % 60, robots.size()]
	demo_goal.text = demo_next_goal()
	demo_progress.value = robots.size() + int(site_cleared) + int(power_restored) + int(tier_two) + int(transmitter_restored)
	demo_progress.max_value = 8
	next_action_button.text = "목표와 자동화 진행 확인"
	human_info.text = "남자: %s\n수작업 시간 %.0f초 · 고철 적재 %d" % [human_status(), human_work_seconds, human_cargo]
	if human_phase in ["mining", "crafting"]:
		human_info.text += "\n이번 작업 남은 시간 %.1f초" % maxf(0, human_timer)
	human_button.text = "사람 작업 예약 중 · 새 작업 중지" if human_active else "사람 작업 예약하기"
	roster_info.text = "작업 로봇이 없습니다. 첫 회수 로봇을 제작하세요." if robots.is_empty() else "작업 분담"
	for robot in robots:
		roster_info.text += "\n%s%s · %s" % [RECIPES[int(robot.role)], " II" if robot.role == 2 and tier_two else "", status_name(robot.state).replace("채굴", "회수") if robot.role != 3 else ("부지 확보 완료" if site_cleared else "철거 작업 중")]
	queue_info.text = "조립 대기 · 첫 회수 로봇은 부품 2개" if assembly < 0 else "%s 조립 예약\n남은 작업 %.1f초 · %s 담당" % [RECIPES[assembly], assembly_timer, "제작 로봇" if robots.size() >= 3 else "남자"]
	if assembly < 0 and not robots.is_empty():
		queue_info.text = "조립 대기 · 필요한 부품을 모아 다음 항목을 예약하세요." if not demo_finished else "필수 조립 완료 · 거점 계속 운영 가능"
	for index in range(recipe_buttons.size()):
		var done := recipe_done(index)
		recipe_buttons[index].text = ("✓ " if done else "") + RECIPES[index] + " · 부품 %d" % COSTS[index] + ("\n완료" if done else ("\n" + recipe_requirement(index) if not recipe_unlocked(index) else "\n조립 예약"))
		ui_set(recipe_buttons[index],"disabled",done or assembly >= 0 or not recipe_unlocked(index) or stored_parts < COSTS[index])
	quest_info.text = "주요 목표 · 사람이 하던 일을 자동화하기\n"
	var checks := [robots.size() >= 1, robots.size() >= 2, robots.size() >= 3, robots.size() >= 4, site_cleared, power_restored, tier_two, transmitter_restored]
	var titles := ["회수 로봇 제작", "운반 로봇 제작", "제작 로봇 제작", "철거 로봇 제작", "발전기 부지 확보", "발전기 조립", "제작 로봇 II 해금", "송신기 조립 · 첫 신호"]
	for index in range(checks.size()):
		quest_info.text += "\n%s %s" % ["✓" if checks[index] else "□", titles[index]]
	demo_message.text = message
	story_label.text = "함께 남긴 기록\n" + "\n".join(story_log)
	checkpoint_label.text = "자동화 도달 시간"
	for key in milestones:
		checkpoint_label.text += "\n%s · %.0f초" % [key, milestones[key]]

func human_status() -> String:
	if human_phase == "idle" and robots.size() >= 3:
		return "자동화 완료 · 연구실에서 대기"
	return {"idle": "다음 작업 대기" if human_active else "작업 예약 대기", "mine_walk": "고철 회수장으로 이동", "mining": "손으로 고철 회수", "haul_pick": "고철 수거하러 이동", "haul_drop": "창고로 고철 운반", "craft_pick": "제작 원료 받으러 이동", "craft_drop": "부품제작소로 이동", "crafting": "수동 부품 제작", "assembly": "로봇·키트 조립", "rest": "자동화 완료 · 연구실로 복귀"}.get(human_phase, human_phase)

func demo_next_goal() -> String:
	if transmitter_restored:
		return "자동화 거점 가동 완료 · 첫 신호 송신"
	if robots.is_empty():
		return "첫 자동화 · 사람 작업 예약 → 부품 2개 → 회수 로봇"
	if robots.size() < 4:
		return "다음 자동화 · %s 제작 / 부품 %d" % [RECIPES[robots.size()], COSTS[robots.size()]]
	if not site_cleared:
		return "철거 로봇이 발전기 부지를 확보하고 있습니다"
	if not power_restored:
		return "발전기 조립 키트 제작 · 부품 8"
	if not tier_two:
		return "상위 기술 · 제작 로봇 II 조립 / 부품 6"
	return "송신기 정밀 조립 · 부품 12"

func recipe_done(index: int) -> bool:
	return robots.size() > index if index < 4 else (power_restored if index == 4 else tier_two if index == 5 else transmitter_restored)

func recipe_unlocked(index: int) -> bool:
	return robots.size() == index if index < 4 else (site_cleared if index == 4 else power_restored if index == 5 else tier_two)

func recipe_requirement(index: int) -> String:
	return "앞 단계 로봇 필요" if index < 4 else ("철거 로봇의 부지 확보 필요" if index == 4 else "발전기 필요" if index == 5 else "제작 로봇 II 필요")

func queue_recipe(index: int) -> bool:
	if index < 0 or index >= 7 or assembly >= 0 or recipe_done(index) or not recipe_unlocked(index) or stored_parts < COSTS[index]:
		return false
	stored_parts -= COSTS[index]
	spent_parts += COSTS[index]
	assembly = index
	assembly_timer = 5.0 if robots.size() >= 3 else 10.0
	human_active = true
	message = "%s 조립을 예약했습니다. 현재 작업 후 제작소에서 조립합니다." % RECIPES[index]
	update_ui()
	return true

func toggle_human() -> void:
	human_active = not human_active
	update_ui()

func refresh_demo_robots() -> void:
	if demo_robot_select == null:
		return
	demo_robot_select.clear()
	for robot in robots:
		demo_robot_select.add_item(RECIPES[int(robot.role)])
	if not robots.is_empty():
		demo_robot_select.select(clampi(selected_index, 0, robots.size() - 1))

func simulation_step(delta: float) -> void:
	if not event_key.is_empty() or demo_finished and not free_play:
		return
	var step := minf(delta, 0.1)
	elapsed += step
	while not part_times.is_empty() and part_times[0] < elapsed - 60:
		part_times.pop_front()
	process_human(step)
	for robot in robots:
		match int(robot.role):
			0: process_miner(robot, step)
			1: process_hauler(robot, step)
			2:
				if assembly >= 0:
					if approach(robot, workshop_port(robot), step):
						process_assembly(step)
				else:
					process_crafter(robot, step)
			3: process_demolition(robot, step)
	ui_timer += step
	if ui_timer >= 0.2:
		ui_timer = 0
		update_ui()
	queue_redraw()

func process_human(step: float) -> void:
	if human_phase == "idle":
		if assembly >= 0 and robots.size() < 3:
			human_phase = "assembly"
		elif human_active:
			if robots.size() < 3 and stored_scrap >= 2:
				human_phase = "craft_pick"
			elif robots.size() < 2 and mine_stock > 0:
				human_phase = "haul_pick"
			elif robots.is_empty():
				human_phase = "mine_walk"
			elif robots.size() >= 3:
				human_phase = "rest"
	if human_phase not in ["idle", "rest"]:
		human_work_seconds += step
	match human_phase:
		"mine_walk":
			if walk_human(salvage_port(), step):
				human_phase = "mining"
				human_timer = 5
		"mining":
			human_timer -= step
			if human_timer <= 0:
				mine_stock += 2
				total_mined += 2
				human_phase = "idle"
		"haul_pick":
			if walk_human(salvage_port(), step):
				human_cargo = mini(4, mine_stock)
				mine_stock -= human_cargo
				human_phase = "haul_drop"
		"haul_drop":
			if walk_human(warehouse_supply_port(), step):
				stored_scrap += human_cargo
				total_delivered += human_cargo
				human_cargo = 0
				human_phase = "idle"
		"craft_pick":
			if walk_human(warehouse_supply_port(), step):
				if stored_scrap >= 2:
					stored_scrap -= 2
					human_cargo = 2
					human_phase = "craft_drop"
				else:
					human_phase = "idle"
		"craft_drop":
			if walk_human(Vector2(460, 620), step):
				human_phase = "crafting"
				human_timer = 6
		"crafting":
			human_timer -= step
			if human_timer <= 0:
				human_cargo = 0
				stored_parts += 1
				total_parts += 1
				part_times.append(elapsed)
				human_phase = "idle"
		"assembly":
			if walk_human(Vector2(460, 620), step):
				process_assembly(step)
		"rest":
			if walk_human(Vector2(128, 623), step):
				human_phase = "idle"

func walk_human(target: Vector2, step: float) -> bool:
	if human_pos.distance_to(target) < 1:
		human_pos = target
		return true
	if world_cell(human_pos) == world_cell(target):
		human_pos = human_pos.move_toward(target, 100 * step)
		return human_pos.distance_to(target) < 1
	if human_grid == null:
		human_grid = empty_terrain_grid()
		# People can use the living courtyard; machinery still cannot.
		for x in range(WALK_REGION.position.x, WALK_REGION.end.x):
			for y in range(WALK_REGION.position.y, WALK_REGION.end.y):
				var cell := Vector2i(x, y)
				human_grid.set_point_solid(cell, false)
		for footprint in solid_footprints(WAREHOUSE, WORKSHOP):
			if footprint == LIVING_AREA:
				continue
			for x in range(WALK_REGION.position.x, WALK_REGION.end.x):
				for y in range(WALK_REGION.position.y, WALK_REGION.end.y):
					if footprint.grow(10).has_point(cell_center(Vector2i(x, y))):
						human_grid.set_point_solid(Vector2i(x, y), true)
		for cell in debris:
			human_grid.set_point_solid(cell, true)
		for cell in get("expansion_cells"):
			human_grid.set_point_solid(cell, true)
		for x in range(WALK_REGION.position.x, WALK_REGION.end.x):
			for y in range(WALK_REGION.position.y, WALK_REGION.end.y):
				if Rect2(FLOWER - Vector2(55, 40), Vector2(110, 80)).has_point(cell_center(Vector2i(x, y))):
					human_grid.set_point_solid(Vector2i(x, y), true)
	var path := world_path(human_grid, human_pos, target)
	if path.is_empty():
		return false
	human_pos = human_pos.move_toward(path[0], 100 * step)
	return human_pos.distance_to(target) < 1

func process_assembly(step: float) -> void:
	if assembly < 0:
		return
	assembly_timer -= step
	if assembly_timer > 0:
		return
	var completed := assembly
	assembly = -1
	if robots.size() >= 3 and robots[2].state != "assembling":
		robots[2].state = "to_workshop" if robots[2].carried > 0 else "to_warehouse"
	human_phase = "idle" if human_phase == "assembly" else human_phase
	if completed < 4:
		add_robot(completed)
	elif completed == 4:
		power_restored = true
	elif completed == 5:
		tier_two = true
		robots[2].level = 2
	else:
		transmitter_restored = true
		finish_demo()
	milestones[RECIPES[completed]] = elapsed
	human_grid = null
	rebuild_navigation()
	invalidate_routes()
	message = RECIPES[completed] + " 완성. 다음 일을 자동화할 수 있습니다."
	update_ui()

func process_demolition(robot: Dictionary, step: float) -> void:
	if site_cleared:
		robot.state = "idle"
		return
	robot.state = "to_site"
	if approach(robot, Vector2(380, 260), step):
		robot.state = "demolishing"
		demolition_timer += step
		if demolition_timer >= 3:
			demolition_timer = 0
			if not debris.is_empty():
				debris.pop_back()
			site_cleared = debris.is_empty()
			human_grid = null
			rebuild_navigation()
			invalidate_routes()
			if site_cleared:
				milestones["부지 확보"] = elapsed

func crafting_interval(_robot: Dictionary) -> float:
	return 1.5 if tier_two else 2.7

func extra_facility_entities() -> Array[Dictionary]:
	var entities: Array[Dictionary] = []
	if power_restored:
		entities.append({"kind": "power", "depth": GENERATOR.y + 20})
	if transmitter_restored:
		entities.append({"kind": "transmitter", "depth": TRANSMITTER.y + 20})
	return entities

func solid_footprints(warehouse: Vector2, workshop: Vector2) -> Array[Rect2]:
	var footprints := super.solid_footprints(warehouse, workshop)
	if not transmitter_restored:
		footprints.pop_back()
	if not power_restored:
		footprints.erase(Rect2(GENERATOR + Vector2(-58, -38), Vector2(116, 84)))
	return footprints

func paint_robot(robot: Dictionary) -> void:
	if robot.role != 3:
		super.paint_robot(robot)
		if robot.role == 2 and tier_two:
			draw_rect(Rect2(robot.pos + Vector2(15, -37), Vector2(20, 16)), Color("173d49"))
			text_at(robot.pos + Vector2(19, -24), "II", 12, Color("8de4ef"))
	else:
		paint_piece(4, robot.pos + Vector2(0, 13), Vector2(62, 62), Color("bdc4ca"))
		text_at(robot.pos + Vector2(-22, 36), "04 철거", 11, Color("e2e5eb"))
		if robot.state == "demolishing":
			paint_sparks(robot.pos + Vector2(-20, -5), 5)

func resident_rect(index: int) -> Rect2:
	var rect := super.resident_rect(index)
	if index == 0:
		rect.position += human_pos - HUMAN_FEET
	return rect

func paint_people() -> void:
	for index in range(2):
		var feet := human_pos if index == 0 else AI_FEET
		if resident_sprites.size() == 2:
			draw_texture_rect(resident_sprites[index], resident_rect(index), false)
		text_at(feet + Vector2(-18, 20), "남자" if index == 0 else "AI", 12, Color("e6ddbb"))
	if human_phase in ["mining", "crafting", "assembly"]:
		paint_sparks(human_pos + Vector2(10, -15), 3)

func path_visible_for(_start: Vector2) -> bool:
	return false

func should_draw_routes() -> bool:
	return false

func select_demo_robot(index: int) -> void:
	selected_index = clampi(index, 0, maxi(0, robots.size() - 1))
	update_ui()

func give_name() -> void:
	if robots.is_empty():
		message = "첫 로봇을 만든 뒤 이름을 붙여주세요."
		update_ui()
	else:
		super.give_name()

func restore_power() -> bool:
	return queue_recipe(4)

func restore_transmitter() -> bool:
	return queue_recipe(6)

func unlock_clearance() -> bool:
	return false

func edit_debris(_cell: Vector2i, _removing: bool) -> bool:
	return false

func choose_road(_kind: int) -> void:
	pass

func toggle_layout() -> void:
	pass

func build_robot() -> void:
	queue_recipe(robots.size())

func campaign_snapshot() -> Dictionary:
	var state := {"automation_version": 1, "robots": robots.duplicate(true), "debris": debris.duplicate()}
	for field in AUTO_FIELDS:
		state[field] = get(field)
	for robot in state.robots:
		for field in ["route", "route_target", "route_revision"]:
			robot.erase(field)
	return state

func valid_campaign(state: Dictionary) -> bool:
	if state.get("automation_version") != 1 or not state.has_all(AUTO_FIELDS) or not state.get("robots") is Array or not state.get("debris") is Array:
		return false
	for field in ["mine_stock", "stored_scrap", "stored_parts", "total_mined", "total_delivered", "total_parts", "spent_parts", "human_cargo"]:
		if not state[field] is int or not SaveData.number_between(state[field], 0, 100000000):
			return false
	for field in ["elapsed", "human_work_seconds", "human_timer", "assembly_timer", "demolition_timer"]:
		if not SaveData.number_between(state[field], -0.2, 100000000):
			return false
	for field in ["human_active", "site_cleared", "power_restored", "transmitter_restored", "tier_two", "named_robot", "flower_saved", "demo_finished", "free_play"]:
		if not state[field] is bool:
			return false
	if not SaveData.vector_valid(state.human_pos) or not Rect2(0, 120, 740, 560).has_point(state.human_pos) or state.human_phase not in ["idle", "mine_walk", "mining", "haul_pick", "haul_drop", "craft_pick", "craft_drop", "crafting", "assembly", "rest"]:
		return false
	if not state.assembly is int or state.assembly < -1 or state.assembly > 6 or state.robots.size() > 4:
		return false
	for index in range(state.robots.size()):
		var robot: Variant = state.robots[index]
		if not robot is Dictionary or not robot.has_all(["id", "role", "level", "pos", "state", "timer", "carried", "done", "mined_total", "hauled_total", "crafted_total"]):
			return false
		if robot.role != index or robot.id != index + 1 or robot.level not in [1, 2] or not SaveData.vector_valid(robot.pos) or not Rect2(0, 120, 740, 560).has_point(robot.pos):
			return false
		if robot.state not in ["", "to_mine", "mining", "wait_mine", "to_warehouse", "wait_scrap", "to_workshop", "assembling", "to_site", "demolishing", "idle"] or not SaveData.number_between(robot.timer, -0.2, 1000):
			return false
		for field in ["carried", "done", "mined_total", "hauled_total", "crafted_total"]:
			if not robot[field] is int or not SaveData.number_between(robot[field], 0, 100000000):
				return false
	for cell in state.debris:
		if cell not in SITE:
			return false
	if state.debris.size() > 4 or state.site_cleared != state.debris.is_empty() or state.power_restored and not state.site_cleared or state.tier_two and not state.power_restored or state.transmitter_restored and not state.tier_two:
		return false
	if state.total_parts != state.stored_parts + state.spent_parts:
		return false
	for field in ["milestones", "completion_record"]:
		if not state[field] is Dictionary or state[field].size() > 20:
			return false
	for key in state.milestones:
		if not key is String or key.length() > 80 or not SaveData.number_between(state.milestones[key], 0, state.elapsed):
			return false
	for field in ["story_seen", "story_log"]:
		if not state[field] is Array or state[field].size() > 32:
			return false
		for line in state[field]:
			if not line is String or line.length() > 600:
				return false
	return true

func save_campaign(path: String = "user://automation.dat") -> bool:
	var state := campaign_snapshot()
	if FileAccess.file_exists(path) and valid_campaign(SaveData.read_file(path)):
		if DirAccess.copy_absolute(path, path + ".bak") != OK:
			return false
	var ok := valid_campaign(state) and SaveData.write_file(path, state) == OK
	message = "진행 저장 완료" if ok else "저장 실패: 진행 상태를 확인하세요."
	update_ui()
	return ok

func load_campaign(path: String = "user://automation.dat") -> bool:
	var state := SaveData.read_file(path)
	if not valid_campaign(state):
		message = "저장이 없거나 손상됐습니다. 현재 진행은 유지됩니다."
		update_ui()
		return false
	for field in AUTO_FIELDS:
		set(field, state[field])
	robots.assign(state.robots)
	debris.assign(state.debris)
	selected_index = 0
	part_times.clear()
	human_grid = null
	rebuild_navigation()
	invalidate_routes()
	manual_pause = true
	layout_mode = false
	play_speed = 1
	completion_dialog.hide()
	message = "진행 복원 완료 · P로 작업을 재개하세요."
	update_ui()
	return true

func tick_campaign_auto(delta: float, path: String = "user://automation_auto.dat") -> bool:
	demo_auto_timer += delta
	if demo_auto_timer < 30:
		return false
	demo_auto_timer = 0
	return save_campaign(path)

func recover_demo_auto(slot: String = "user://automation_auto.dat") -> bool:
	for path in [slot, slot + ".bak"]:
		if load_campaign(path):
			return true
	return false

func talk_to_resident(index: int) -> void:
	message = ("남자: " + human_status()) if index == 0 else ("AI: " + demo_next_goal())
	update_ui()


