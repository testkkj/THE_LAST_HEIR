extends "res://campaign.gd"

const DEPOT_PAD := Rect2(590, 630, 125, 45)
const EARLY_FIELDS := ["early_site", "early_timer", "supply_role"]
var early_site := -1
var early_timer := 0.0
var supply_role := false
var worker_art: Array[AtlasTexture] = []
var conversion_button: Button
var next_order_button: Button

func _ready() -> void:
	var image := Image.load_from_file("res://assets/workers.png")
	var texture := ImageTexture.create_from_image(image)
	var cuts := [0.0, 0.25, 0.5, 0.71, 1.0]
	for index in range(4):
		var origin := Vector2i(int(image.get_width() * cuts[index]), 0)
		var size := Vector2i(int(image.get_width() * cuts[index + 1]) - origin.x, image.get_height())
		var used := image.get_region(Rect2i(origin, size)).get_used_rect()
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(origin + used.position, used.size)
		worker_art.append(atlas)
	super._ready()
	update_ui()

func create_ui() -> void:
	super.create_ui()
	conversion_button = action_button(projects, "", convert_role)
	projects.move_child(conversion_button, 3)
	next_order_button = action_button(ops, "", recommend_order)
	next_order_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ops.move_child(next_order_button, 2)
	for column in settings_dialog.get_children():
		if column is VBoxContainer:
			for item in column.get_children():
				if item is Label and item.text.begins_with("철거 후"):
					item.text = "운반 로봇 뒤부터 폐허를 선택해 사람이 먼저 부지를 정리할 수 있습니다. 부품제작소에서 확장 시설을 설치하세요. 운영 우선순위는 속도를 바꾸지 않습니다. 첫 송신 뒤에는 보급 장비 전환 → 계획 선택 → 3상자 운송으로 완료합니다."

func assign_expansion(index: int) -> bool:
	if index not in [0, 1] or completed_sites.has(index) or robots.size() < 2 or early_site >= 0:
		return false
	if robots.size() >= 4:
		return super.assign_expansion(index)
	early_site = index
	early_timer = 6.0
	message = "현재 작업을 마친 뒤 남자가 작은 폐허를 정리합니다. 철거 로봇 전에도 확장 시설을 설치할 수 있습니다."
	update_ui()
	return true

func process_human(step: float) -> void:
	if human_phase == "idle" and assembly < 0:
		if early_site >= 0:
			if walk_human(EXPANSION_PORTS[early_site], step):
				early_timer = maxf(0, early_timer - step)
				if early_timer <= 0:
					for cell in EXPANSIONS[early_site]:
						expansion_cells.erase(cell)
						stored_scrap += 3
						total_mined += 3
						recovered_scrap += 3
					completed_sites.append(early_site)
					early_site = -1
					human_grid = null
					rebuild_navigation()
					invalidate_routes()
			return
		if aux_building >= 0 and robots.size() < 3:
			if walk_human(Vector2(460, 620), step):
				aux_timer -= step
				if aux_timer <= 0:
					built_sites.append(aux_building)
					milestones["자재 중계소" if aux_building == 0 else "보조 제작대"] = elapsed
					aux_building = -1
					human_grid = null
					rebuild_navigation()
					invalidate_routes()
			return
	super.process_human(step)

func convert_role() -> void:
	if not transmitter_restored or supply_started and not supply_complete:
		return
	supply_role = not supply_role
	if robots.size() == 4:
		robots[3].state = "idle"
	message = "철거용 해머를 분리하고 화물 플랫폼을 장착했습니다. 보급 로봇으로 전환했습니다." if supply_role else "철거 장비로 복귀했습니다."
	update_ui()

func start_supply() -> bool:
	if not supply_role:
		message = "목표에서 철거 로봇을 보급 장비로 전환하세요."
		update_ui()
		return false
	return super.start_supply()

func process_demolition(robot: Dictionary, step: float) -> void:
	if supply_role and (not supply_started or supply_complete):
		robot.state = "idle"
		if robot.pos.distance_to(Vector2(580, 420)) > 1:
			approach(robot, Vector2(580, 420), step)
		return
	super.process_demolition(robot, step)

func process_miner(robot: Dictionary, step: float) -> void:
	if mine_stock >= 8:
		robot.state = "wait_mine"
		if robot.pos.distance_to(miner_port(robot)) > 1:
			approach(robot, miner_port(robot), step)
		return
	super.process_miner(robot, step)

func process_hauler(robot: Dictionary, step: float) -> void:
	if stored_scrap >= warehouse_target() and robot.carried == 0 and robot.state not in ["feed_pick", "feed_drop"] and (robots.size() < 3 or workshop_scrap > 4):
		robot.state = "idle"
		if robot.pos.distance_to(warehouse_supply_port()) > 1:
			approach(robot, warehouse_supply_port(), step)
		return
	if robot.state == "idle":
		robot.state = "to_mine"
	super.process_hauler(robot, step)

func suggested_recipe() -> int:
	for index in range(7):
		if not recipe_done(index) and not has_job(index) and can_plan(index):
			return index
	return -1

func recommend_order() -> void:
	var recipe := suggested_recipe()
	if recipe >= 0:
		queue_recipe(recipe)
		demo_tabs.current_tab = 1

func flow_diagnosis() -> String:
	if supply_complete:
		return "데모 목표 완료 · 비축을 유지하며 대기합니다."
	if robots.size() >= 3 and workshop_scrap < (1 if built_sites.has(1) else 2) and stored_parts < parts_target():
		return "제작소가 원료를 기다립니다.\n제작소 공급 우선 또는 자재 중계소를 검토하세요."
	return super.flow_diagnosis().replace("운반 집중 전력", "제작소 공급 우선").replace("제작 집중 전력 / ", "").replace("부품 수요 충족 · 정상 대기", "부품 비축 완료 · 다음 제작을 예약하세요")

func update_ui() -> void:
	super.update_ui()
	if conversion_button == null:
		return
	ui_set(power_info,"visible",robots.size() >= 3)
	power_info.text = "운반 작업 우선순위 · " + ["자동 균형", "창고 비축 우선", "제작소 공급 우선"][power_mode] + "\n이동·제작 속도는 바뀌지 않습니다."
	for index in range(power_buttons.size()):
		ui_set(power_buttons[index],"visible",robots.size() >= 3)
		power_buttons[index].text = ("✓ " if power_mode == index + 1 else "") + ("창고 비축 우선 · 키트/시설 재료 확보" if index == 0 else "제작소 공급 우선 · 부품 생산 유지")
	for index in range(2):
		ui_set(site_buttons[index],"visible",robots.size() >= 2)
		ui_set(site_buttons[index],"disabled",completed_sites.has(index) or early_site >= 0 or (robots.size() >= 4 and not site_cleared))
		site_buttons[index].text = ("✓ 확보 완료 · " if completed_sites.has(index) else "사람이 먼저 정리 · " if robots.size() < 4 else "철거 지시 · ") + EXPANSION_NAMES[index]
		ui_set(install_buttons[index],"visible",robots.size() >= 2)
	ui_set(expansion_info,"visible",robots.size() >= 2)
	if early_site >= 0:
		expansion_info.text = "남자: %s 정리 예약 · 현장 작업 %.1f초\n현재 회수·운반 작업을 마치면 이동합니다." % [EXPANSION_NAMES[early_site], early_timer]
	elif robots.size() < 4:
		expansion_info.text = "작은 폐허는 사람이 먼저 정리할 수 있습니다.\n확장 시설을 일찍 가동해 생산 차이를 확인하세요."
	ui_set(conversion_button,"visible",transmitter_restored)
	ui_set(conversion_button,"disabled",supply_started and not supply_complete)
	conversion_button.text = "보급 로봇 장착 완료" if supply_role and not supply_complete else "철거 장비로 복귀" if supply_role else "철거 해머 → 보급 플랫폼으로 전환"
	if not supply_role and not supply_started:
		ui_set(supply_button,"disabled",true)
	var recipe := suggested_recipe()
	ui_set(next_order_button,"visible",recipe >= 0 and pending_orders.is_empty() and assembly < 0 and stored_parts >= COSTS[recipe])
	if recipe >= 0:
		next_order_button.text = "비축 부품 사용 → %s 예약" % RECIPES[recipe]
	if supply_role:
		roster_info.text = roster_info.text.replace("철거 로봇:", "보급 로봇:")
		mission_info.text = mission_info.text.replace("철거 로봇", "보급 로봇")
	if robots.size() >= 2 and built_sites.is_empty() and early_site < 0 and completed_sites.is_empty():
		next_action_button.text = "선택 개선 → 작은 폐허를 먼저 정리"

func paint_people() -> void:
	for index in range(2):
		var feet := human_pos if index == 0 else AI_FEET
		var texture: Texture2D = resident_sprites[index] if resident_sprites.size() == 2 else null
		if index == 0 and worker_art.size() == 4 and (robots.size() < 3 or human_phase != "idle" or early_site >= 0):
			texture = worker_art[2 if human_cargo > 0 else 1 if human_phase in ["mining", "crafting", "assembly"] or early_site >= 0 and human_pos.distance_to(EXPANSION_PORTS[early_site]) < 2 else 0]
		if texture != null:
			var dimensions := texture.get_size()
			dimensions *= minf(57 / dimensions.x, 76 / dimensions.y) if index == 0 else minf(58 / dimensions.x, 57 / dimensions.y)
			draw_texture_rect(texture, Rect2(feet - Vector2(dimensions.x / 2, dimensions.y), dimensions), false)
		text_at(feet + Vector2(-18, 20), "남자" if index == 0 else "AI", 12, Color("e6ddbb"))

func paint_robot(robot: Dictionary) -> void:
	if robot.role == 3 and supply_role and worker_art.size() == 4:
		var texture := worker_art[3]
		var size := texture.get_size()
		size *= minf(70 / size.x, 65 / size.y)
		draw_texture_rect(texture, Rect2(robot.pos + Vector2(-size.x / 2, 13 - size.y), size), false)
		text_at(robot.pos + Vector2(-27, 33), "04 보급", 11, Color("b0dce4"))
	else:
		super.paint_robot(robot)

func paint_hud() -> void:
	super.paint_hud()
	if robots.size() >= 3:
		draw_rect(Rect2(400, 120, 315, 20), Color("0b202a"))
		text_at(Vector2(401, 134), ["운반 우선순위: 자동 균형", "운반 우선순위: 창고 비축", "운반 우선순위: 제작소 공급"][power_mode], 10, Color("a5d6dd"))
	paint_supply_dock()

func paint_supply_dock() -> void:
	pass

func iteration_fields() -> Array[String]:
	var fields := super.iteration_fields()
	fields.append_array(EARLY_FIELDS)
	return fields

func valid_campaign(state: Dictionary) -> bool:
	if not super.valid_campaign(state):
		return false
	if state.early_site not in [-1, 0, 1] or not SaveData.number_between(state.early_timer, 0, 6.01):
		return false
	if state.early_site >= 0 and (state.robots.size() < 2 or state.completed_sites.has(state.early_site)):
		return false
	return not state.supply_started or state.supply_role or state.supply_complete

func show_next_action() -> void:
	if robots.size() >= 2 and built_sites.is_empty() and not transmitter_restored:
		demo_tabs.current_tab = 0 if completed_sites.is_empty() else 1
		var scroll := demo_tabs.get_current_tab_control() as ScrollContainer
		var target: Control = site_buttons[0] if completed_sites.is_empty() else install_buttons[completed_sites[0]]
		if scroll != null: scroll.call_deferred("ensure_control_visible", target)
	else:
		super.show_next_action()


