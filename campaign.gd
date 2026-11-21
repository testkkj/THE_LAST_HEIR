extends "res://release.gd"

const FINAL_FIELDS := ["power_mode", "power_cooldown", "mission_plan", "mission_phase", "delivery_count", "packed_count", "dispatch_paused"]
var mission_plan := 0
var mission_phase := ""
var delivery_count := 0
var packed_count := 0
var dispatch_paused := false
var mission_info: Label
var plan_buttons: Array[Button] = []
var power_mode := 0
var power_cooldown := 0.0
var power_buttons: Array[Button] = []
var power_info: Label
var flow_info: Label

func _ready() -> void:
	super._ready()
	message = "사람 작업을 예약하고 첫 회수 로봇을 만드세요. 생산이 막히면 로봇 관리의 흐름 진단을 확인하세요."
	update_ui()

func create_ui() -> void:
	super.create_ui()
	flow_info = label(ops, "", 14, Color("a5d6dd"))
	ops.move_child(flow_info, 1)
	power_info = label(projects, "", 15, Color("eed5a3"))
	projects.move_child(power_info, 0)
	for mode in [1, 2]:
		var button := action_button(projects, "", choose_power.bind(mode))
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		projects.move_child(button, mode)
		power_buttons.append(button)
	mission_info = label(projects, "", 15, Color("a8dcd7"))
	projects.move_child(mission_info, 0)
	for plan in [1, 2]:
		var button := action_button(projects, "", choose_plan.bind(plan))
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		projects.move_child(button, plan)
		plan_buttons.append(button)
	projects.move_child(supply_button, 3)
	for column in settings_dialog.get_children():
		if column is VBoxContainer:
			for item in column.get_children():
				if item is Label and item.text.begins_with("철거 로봇이"):
					item.text = "철거 후 폐허를 선택하고 확장 시설을 설치하세요. 발전기 복구 후 목표 탭에서 운반/제작 전력을 선택합니다. 첫 송신 뒤에는 보급 계획을 골라 상자 3개를 운송하면 데모가 끝납니다."
	for child in journal.get_children():
		if child is Button and child.text.contains("이전 자동화"):
			child.hide()

func choose_power(mode: int) -> bool:
	if robots.size() < 3 or mode not in [1, 2] or mode == power_mode or power_cooldown > 0:
		return false
	power_mode = mode
	power_cooldown = 8.0
	message = "창고 비축을 먼저 보충한 뒤 제작소에 원료를 공급합니다." if mode == 1 else "제작소 원료를 먼저 보충하고 창고 비축을 채웁니다."
	update_ui()
	return true

func crafting_interval(robot: Dictionary) -> float:
	return (3.0 if tier_two else 4.5) * (0.7 if built_sites.has(1) else 1.0)

func recipe_unlocked(index: int) -> bool:
	if index == 6 and built_sites.is_empty():
		return false
	return super.recipe_unlocked(index)

func recipe_requirement(index: int) -> String:
	if index == 6 and built_sites.is_empty():
		return "폐허 확보 후 확장 시설 1곳 설치"
	return super.recipe_requirement(index)

func simulation_step(delta: float) -> void:
	var before := elapsed
	super.simulation_step(delta)
	power_cooldown = maxf(0, power_cooldown - (elapsed - before))

func flow_diagnosis() -> String:
	if robots.size() < 3:
		return "사람이 맡은 일 → 로봇으로 전환 중\n회수 / 운반 / 제작을 차례로 자동화하세요."
	if assembly >= 0 or aux_building >= 0:
		return "제작 담당이 조립 중 · 부품 생산 잠시 중단\n조립을 마치면 자동으로 부품 제작에 복귀합니다."
	if stored_parts >= parts_target():
		return "부품 수요 충족 · 정상 대기\n다음 제작이나 확장으로 부품을 사용하세요."
	if workshop_scrap < (1 if built_sites.has(1) else 2) and robots[2].state != "assembling":
		if stored_scrap < scrap_reserve() + 2:
			return "창고 고철 부족 · 회수량이 필요합니다\n자재 중계소와 철거 로봇의 외곽 회수가 도움됩니다."
		return "제작소 원료 부족 · 운반이 병목입니다\n운반 집중 전력 또는 자재 중계소를 검토하세요."
	return "제작 중 · 제작 속도를 높일 수 있습니다\n제작 집중 전력 / 보조 제작대 / 제작 로봇 II"

func update_ui() -> void:
	super.update_ui()
	if flow_info == null:
		return
	demo_progress.max_value = 11
	demo_progress.value = robots.size() + int(site_cleared) + int(power_restored) + int(tier_two) + int(transmitter_restored) + delivery_count
	update_mission_ui()
	flow_info.text = "생산 흐름 진단\n" + flow_diagnosis() + "\n회수장 %d/8 → 창고 %d → 제작소 %d/8" % [mine_stock, stored_scrap, workshop_scrap]
	ui_set(power_info,"visible",power_restored)
	power_info.text = "발전기 전력 배분 · " + ["선택 필요", "운반 집중", "제작 집중"][power_mode] + ("\n다시 변경 가능 · %.0f초 후" % ceil(power_cooldown) if power_cooldown > 0 else "\n상황에 맞춰 변경 가능 · 변경 후 8초 유지")
	for index in range(power_buttons.size()):
		var mode := index + 1
		ui_set(power_buttons[index],"visible",power_restored)
		ui_set(power_buttons[index],"disabled",power_mode == mode or power_cooldown > 0)
		power_buttons[index].text = ("✓ " if power_mode == mode else "") + ("운반 집중 · 이동 +55% / 제작 시간 +100%" if mode == 1 else "제작 집중 · 제작 시간 -40% / 운반 이동 -20%")
	if false:
		next_action_button.text = "다음 행동 → 목표에서 전력 배분 선택"
	if tier_two and built_sites.is_empty():
		next_action_button.text = "다음 행동 → 확장 시설로 생산 개선"

func show_next_action() -> void:
	var target: Control
	if transmitter_restored:
		demo_tabs.current_tab = 3 if supply_complete else 2
	elif false:
		demo_tabs.current_tab = 2
	elif site_cleared and built_sites.is_empty():
		demo_tabs.current_tab = 0 if completed_sites.is_empty() else 1
		target = site_buttons[0] if completed_sites.is_empty() else install_buttons[completed_sites[0]]
	else:
		super.show_next_action()
	var scroll := demo_tabs.get_current_tab_control() as ScrollContainer
	if scroll != null:
		scroll.scroll_vertical = 0
		if target != null:
			scroll.call_deferred("ensure_control_visible", target)

func demo_next_goal() -> String:
	if transmitter_restored:
		return "재건 준비 완료 · 거점 001 데모 끝" if supply_complete else "보급 운송 %d/3 · 생산을 이어가세요" % delivery_count if supply_started else "최종 과제 · 보급 계획 선택 → 3상자 운송"
	if false:
		return "전력 배분 선택 · 운반 또는 제작에 집중"
	if tier_two and built_sites.is_empty():
		return "생산 개선 · 확장 시설 1곳 설치"
	return super.demo_next_goal()

func iteration_fields() -> Array[String]:
	var fields := super.iteration_fields()
	fields.append_array(FINAL_FIELDS)
	return fields

func valid_campaign(state: Dictionary) -> bool:
	if not super.valid_campaign(state):
		return false
	if state.power_mode not in [0, 1, 2] or not SaveData.number_between(state.power_cooldown, 0, 8.01):
		return false
	return valid_mission(state)

func continue_demo() -> void:
	super.continue_demo()
	if supply_complete:
		manual_pause = false

func paint_hud() -> void:
	super.paint_hud()
	draw_rect(Rect2(16, 679, 708, 49), Color("081923"))
	var chapters := ["1 수작업", "2 자동화", "3 생산 개선", "4 재건 준비"]
	var chapter := 3 if transmitter_restored else 2 if robots.size() >= 4 else 1 if robots.size() >= 1 else 0
	for index in range(4):
		var point := Vector2(24 + index * 172, 684)
		var tint := Color("edcc83") if index == chapter else Color("8fbbb9") if index < chapter else Color("566c75")
		draw_rect(Rect2(point, Vector2(164, 3)), tint)
		text_at(point + Vector2(0, 19), chapters[index], 12, tint)
	text_at(Vector2(24, 723), clipped(message, 682, 11), 11)
	draw_style_box(styled(Color("0b202a"), Color("456571"), 5), Rect2(390, 77, 334, 66))
	text_at(Vector2(401, 96), "생산 연결 · 회수 → 창고 → 제작", 12, Color("8ed4db"))
	text_at(Vector2(401, 117), "%d/8       %d       %d/8  → 부품 %d" % [mine_stock, stored_scrap, workshop_scrap, stored_parts], 14, Color("e6d5ac"))
	if power_restored:
		var tint := Color("80dbe5") if power_mode == 1 else Color("abdf97") if power_mode == 2 else Color("e1aa71")
		text_at(Vector2(401, 133), ("보급 운송 %d/3 · " % delivery_count + ("운반 집중" if power_mode == 1 else "제작 집중")) if transmitter_restored else ["목표 탭에서 전력 배분을 선택하세요", "전력 → 운반 · 속도 +55%", "전력 → 제작 · 작업 시간 -40%"][power_mode], 10, tint)

func paint_robot(robot: Dictionary) -> void:
	super.paint_robot(robot)
	if robot.role == 3 and mission_phase == "outbound":
		var p: Vector2 = robot.pos + Vector2(17, -13)
		draw_rect(Rect2(p, Vector2(22, 19)), Color("ba8c55"))
		draw_rect(Rect2(p, Vector2(22, 19)), Color("f3d69b"), false, 1)
		draw_line(p + Vector2(11, 0), p + Vector2(11, 19), Color("684d33"), 3)
	if robot.role == 2 and robot.state == "assembling":
		text_at(robot.pos + Vector2(-34, 48), "원료 %d → 부품 1" % (1 if built_sites.has(1) else 2), 10, Color("b8dca5"))

func paint_extra_facility(kind: String) -> void:
	super.paint_extra_facility(kind)
	if kind in ["extension_depot", "extension_workshop"]:
		var p := Vector2(420, 410 if kind == "extension_depot" else 530)
		draw_arc(p, 40, PI, TAU, 20, Color(0.5, 0.9, 0.78, 0.35 + sin(render_clock * 2) * 0.15), 2)
		text_at(p + Vector2(-37, -30), "운반 4 → 6" if kind == "extension_depot" else "원료 2 → 1", 10, Color("c4e4b0"))

func finish_demo() -> void:
	super.finish_demo()
	completion_dialog.title = "첫 신호 확보 · 마지막 준비"
	completion_dialog.dialog_text = "AI: 신호가 폐허 바깥까지 도달했습니다.\n남자: 그러면, 다음 장소에 가져갈 것을 준비하자.\n\n자동화와 생산 개선을 마쳤습니다.\n계속하기를 누르고 목표 탭에서 마지막 재건 준비를 진행하세요.\n\n첫 신호까지 %02d:%02d · 로봇 %d대%s" % [int(elapsed) / 60, int(elapsed) % 60, robots.size(), "\n테스트 배속 사용" if used_test_speed else ""]


func choose_plan(plan: int) -> bool:
	if not transmitter_restored or supply_started or plan not in [1, 2]:
		return false
	mission_plan = plan
	message = "재건 보급: 후속 상자당 고철 8 + 부품 4. 회수·운반이 중요합니다." if plan == 1 else "정밀 보급: 후속 상자당 고철 3 + 부품 7. 부품 생산이 중요합니다."
	update_ui()
	return true

func mission_cost() -> Vector2i:
	return Vector2i(8, 4) if mission_plan == 1 else Vector2i(3, 7)

func start_supply() -> bool:
	if supply_started:
		if not supply_complete:
			dispatch_paused = not dispatch_paused
			update_ui()
			return true
		return false
	if mission_plan == 0 or not super.start_supply():
		return false
	mission_phase = "packing"
	supply_timer = 8.0
	delivery_count = 0
	packed_count = 0
	dispatch_paused = false
	message = "첫 보급 상자 포장을 시작했습니다. 보급 로봇이 출발 준비 구역으로 운송합니다."
	update_ui()
	return true

func process_supply(step: float) -> bool:
	if dispatch_paused:
		return false
	if mission_phase == "waiting":
		var cost := mission_cost()
		if stored_scrap >= cost.x and stored_parts >= cost.y and assembly < 0 and aux_building < 0:
			stored_scrap -= cost.x
			spent_scrap += cost.x
			stored_parts -= cost.y
			spent_parts += cost.y
			mission_phase = "packing"
			supply_timer = 5.0
	if mission_phase != "packing":
		return false
	# Finish an already-started part before assigning the same robot to packing.
	if robots[2].state == "assembling":
		return false
	supply_timer = maxf(0, supply_timer - step)
	if supply_timer <= 0:
		packed_count += 1
		mission_phase = "fetch"
	return true

func process_demolition(robot: Dictionary, step: float) -> void:
	if not supply_started or supply_complete:
		super.process_demolition(robot, step)
		return
	if dispatch_paused:
		robot.state = "idle"
		return
	match mission_phase:
		"fetch":
			robot.state = "to_warehouse"
			if approach(robot, workshop_port({}), step):
				mission_phase = "outbound"
		"outbound":
			robot.state = "to_site"
			if approach(robot, Vector2(580, 420), step):
				delivery_count += 1
				play_cue(1)
				message = "보급 %d/3 운송 완료. 거점의 생산을 이어가세요." % delivery_count
				mission_phase = "return"
				if delivery_count == 3:
					complete_mission()
		"return":
			robot.state = "to_warehouse"
			if approach(robot, workshop_port({}), step):
				mission_phase = "waiting"
		_:
			# While waiting for the next crate, demolition can still recover material.
			super.process_demolition(robot, step)

func parts_target() -> int:
	if supply_started and not supply_complete:
		return maxi(10, mission_cost().y + 3)
	return super.parts_target()

func scrap_reserve() -> int:
	if supply_started and not supply_complete:
		return mission_cost().x
	return super.scrap_reserve()

func cancel_assembly() -> void:
	if assembly >= 0 or aux_building >= 0 or not supply_started or supply_complete:
		super.cancel_assembly()
	else:
		start_supply()

func robot_reason(robot: Dictionary) -> String:
	if robot.role == 3 and supply_started and not supply_complete:
		if dispatch_paused:
			return "보급 일시중지 · 목표에서 재개"
		return {"packing": "보급 상자 포장 대기", "fetch": "제작소에서 보급 상자 수령", "outbound": "출발 준비 구역으로 보급 운송", "return": "다음 상자를 받으러 복귀", "waiting": "보급 재료 대기 / 외곽 회수"}.get(mission_phase, "보급 대기")
	if robot.role == 2 and supply_started and not supply_complete:
		return "보급 상자 포장" if mission_phase == "packing" and not dispatch_paused else "다음 보급을 위한 부품 제작"
	return super.robot_reason(robot)

func update_mission_ui() -> void:
	if mission_info == null:
		return
	ui_set(mission_info,"visible",transmitter_restored)
	for index in range(plan_buttons.size()):
		ui_set(plan_buttons[index],"visible",transmitter_restored and not supply_started)
		ui_set(plan_buttons[index],"disabled",mission_plan == index + 1)
		plan_buttons[index].text = ("✓ " if mission_plan == index + 1 else "") + ("재건 보급 · 후속 상자: 고철 8 / 부품 4" if index == 0 else "정밀 보급 · 후속 상자: 고철 3 / 부품 7")
	mission_info.text = "마지막 과제 · 다음 거점으로 보급 상자 3개\n첫 상자는 고철 12 + 부품 10, 후속 2개는 선택한 계획의 재료를 사용합니다. 철거 로봇이 운송합니다."
	if supply_started:
		var cost := mission_cost()
		mission_info.text = "보급 %d/3 운송 완료 · %s\n%s" % [delivery_count, "재건 보급" if mission_plan == 1 else "정밀 보급", "일시중지 · 재료와 진행 보존" if dispatch_paused else "모든 보급 운송 완료" if supply_complete else "포장 중 · %.1f초" % supply_timer if mission_phase == "packing" else "철거 로봇이 상자를 운송 중" if mission_phase in ["fetch", "outbound", "return"] else "다음 상자 부족: 고철 %d / 부품 %d" % [maxi(0, cost.x - stored_scrap), maxi(0, cost.y - stored_parts)]]
		supply_button.text = "✓ 데모 완료 · 보급 3/3" if supply_complete else "보급 재개" if dispatch_paused else "보급 일시중지 · 진행 보존"
		ui_set(supply_button,"disabled",supply_complete)
	else:
		supply_button.text = "첫 상자 포장 · 고철 12 + 부품 10"
		ui_set(supply_button,"disabled",mission_plan == 0 or not transmitter_restored or built_sites.is_empty() or stored_parts < 10 or stored_scrap < 12 or assembly >= 0 or aux_building >= 0)
	if supply_started and not supply_complete:
		active_cancel_button.text = "보급 재개 · 진행 보존" if dispatch_paused else "보급 일시중지 · 진행 보존"
		queue_info.text = "보급 상자 포장 중" if mission_phase == "packing" else "부품을 생산해 다음 보급을 준비합니다."
	quest_info.text = quest_info.text.replace("다음 거점 준비품 조립", "보급 상자 3개 운송 · %d/3" % delivery_count)
	if transmitter_restored:
		next_action_button.text = "데모 완료 → 저장·기록" if supply_complete else "최종 과제 → 보급 계획과 운송 확인"

func complete_mission() -> void:
	supply_complete = true
	mission_phase = "complete"
	supply_timer = 0
	dispatch_paused = false
	milestones["재건 보급 3상자"] = elapsed
	completion_record["final_time"] = elapsed
	completion_record["power_mode"] = power_mode
	completion_record["mission_plan"] = mission_plan
	completion_record["deliveries"] = delivery_count
	message = "거점 001 데모 완료. 사람이 시작한 일을 로봇들이 이어가고 있습니다."
	completion_dialog.title = "THE LAST HEIR · 거점 001 완료"
	completion_dialog.dialog_text = "AI: 세 번째 보급 상자까지 도착했습니다.\n남자: 이제 여기를 떠나도, 이곳은 계속 움직이겠구나.\n\n수작업 → 자동화 → 생산 개선 → 보급 운송\n\n진행 %02d:%02d · 로봇 %d대 · 확장 시설 %d곳\n회수한 고철 %d · 생산한 부품 %d · 절약한 고철 %d\n\n거점 001의 짧은 여정이 끝났습니다. 계속 운영하거나 저장·기록에서 새로 시작할 수 있습니다.%s" % [int(elapsed) / 60, int(elapsed) % 60, robots.size(), built_sites.size(), total_mined, total_parts, ore_saved, "\n테스트 배속을 사용한 기록입니다." if used_test_speed else ""]
	completion_dialog.popup_centered(Vector2i(580, 390))
	manual_pause = true
	play_cue(2)
	update_ui()

func valid_mission(state: Dictionary) -> bool:
	if state.mission_plan not in [0, 1, 2] or state.mission_phase not in ["", "packing", "fetch", "outbound", "return", "waiting", "complete"]:
		return false
	if state.delivery_count < 0 or state.delivery_count > 3 or state.packed_count < state.delivery_count or state.packed_count > mini(3, state.delivery_count + 1):
		return false
	if not state.supply_started:
		return state.mission_phase == "" and state.delivery_count == 0 and state.packed_count == 0 and not state.dispatch_paused
	if state.mission_plan == 0 or state.mission_phase == "" or state.robots.size() != 4:
		return false
	if state.supply_complete != (state.delivery_count == 3) or state.supply_complete != (state.mission_phase == "complete"):
		return false
	if state.mission_phase in ["fetch", "outbound"] and state.packed_count != state.delivery_count + 1:
		return false
	if state.mission_phase in ["packing", "return", "waiting", "complete"] and state.packed_count != state.delivery_count:
		return false
	if state.mission_phase == "packing" and (state.delivery_count >= 3 or state.supply_timer > 8.01):
		return false
	var paid: int = state.packed_count + int(state.mission_phase == "packing")
	var cost := Vector2i(8, 4) if state.mission_plan == 1 else Vector2i(3, 7)
	if state.spent_scrap < 12 + maxi(0, paid - 1) * cost.x or state.spent_parts < 10 + maxi(0, paid - 1) * cost.y:
		return false
	return true











