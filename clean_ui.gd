extends "res://feedback.gd"

var clean_ready := false
var operating: VBoxContainer
var tree_view: Control
var recipe_details: Array[Label] = []
var recipe_cards: Array[VBoxContainer] = []
var auto_button: Button
var objective_info: Label
var guide_button: Button
var start_hint: Button
var selected_recipe := 0
var extension_heading: Label
var record_heading: Label
var record_buttons: Array[Node] = []
var robot_nodes: Array[Node] = []
var build_nodes: Array[Node] = []
var goal_nodes: Array[Node] = []
var operating_nodes: Array[Node] = []

func _ready() -> void:
	super._ready()
	message="왼쪽 아래 남자를 클릭해 시작하세요. 목표는 안내, 실제 작업은 로봇·제작·운영에서 실행합니다."
	update_ui()

func demo_next_goal() -> String:
	if robots.is_empty():
		return "남자를 클릭해 작업을 시작하세요" if not human_active else "첫 부품 2개 → 건설·제작에서 회수 로봇 예약"
	return super.demo_next_goal()

func create_ui() -> void:
	super.create_ui()
	for column in [ops, plans, projects]:
		for child in column.get_children(): child.hide()
	demo_tabs.set_tab_title(0,"로봇")
	demo_tabs.set_tab_title(1,"제작")
	demo_tabs.set_tab_title(2,"목표")
	operating=demo_column("운영")
	keep_label(ops,"작업과 역할",19,robot_nodes)
	for node in [human_info,human_button,roster_info,expansion_info]: move_to(node,ops,robot_nodes)
	for node in site_buttons: move_to(node,ops,robot_nodes)
	move_to(salvage_button,ops,robot_nodes)
	move_to(conversion_button,ops,robot_nodes)
	keep_label(ops,"함께 남기는 기록",16,robot_nodes)
	record_heading=robot_nodes.back()
	var old_events: Array[Node]=[]
	for node in projects.get_children():
		if node is Button and node.text.begins_with("[남겨진 흔적 이벤트]"): old_events.append(node)
	for node in old_events:
		move_to(node,ops,robot_nodes)
		record_buttons.append(node)
	keep_label(plans,"제작 트리 · 항목을 눌러 조건 확인",17,build_nodes)
	tree_view=load("res://tech_tree.gd").new()
	tree_view.game=self
	tree_view.selected.connect(focus_recipe)
	plans.add_child(tree_view)
	build_nodes.append(tree_view)
	move_to(queue_info,plans,build_nodes)
	move_to(active_cancel_button,plans,build_nodes)
	for button in cancel_buttons: move_to(button,plans,build_nodes)
	for index in range(7):
		var card:=VBoxContainer.new()
		card.add_theme_constant_override("separation",3)
		plans.add_child(card)
		build_nodes.append(card)
		recipe_cards.append(card)
		var info:=label(card,"",14,Color("c8d6d9"))
		recipe_details.append(info)
		recipe_buttons[index].reparent(card)
		plans.move_child(card,2+index)
	keep_label(plans,"선택 확장 · 폐허 확보 후 설치",17,build_nodes)
	extension_heading=build_nodes.back()
	for button in install_buttons: move_to(button,plans,build_nodes)
	move_to(mission_info,plans,build_nodes)
	for button in plan_buttons: move_to(button,plans,build_nodes)
	move_to(supply_button,plans,build_nodes)
	for node in build_nodes: plans.move_child(node,plans.get_child_count()-1)
	for index in range(7): plans.move_child(recipe_cards[index],tree_view.get_index()+1+index)
	objective_info=label(projects,"",16,Color("e4d3ab"))
	goal_nodes.append(objective_info)
	guide_button=action_button(projects,"관련 기능 열기 →",show_next_action)
	goal_nodes.append(guide_button)
	keep_label(projects,"이곳은 진행 안내입니다. 제작·작업 지시는 각 기능 탭에서 실행합니다.",13,goal_nodes)
	keep_label(operating,"생산 상태와 공급 순서",19,operating_nodes)
	move_to(flow_info,operating,operating_nodes)
	move_to(power_info,operating,operating_nodes)
	auto_button=action_button(operating,"자동 균형으로 복귀",choose_auto)
	operating_nodes.append(auto_button)
	for button in power_buttons: move_to(button,operating,operating_nodes)
	keep_label(operating,"시설은 적재량·원료·제작 속도를 개선합니다. 이 메뉴는 운반할 작업의 순서만 바꿉니다.",13,operating_nodes)
	for node in journal.get_children():
		if node is OptionButton or node is Button and node.text.contains("가져오기"):
			node.hide()
		elif node is Label and (node.text.contains("v0.") or node.text.contains("실험")):
			node.text="THE LAST HEIR 011 · 별도 저장"
	action_button(journal,"소리·조작 설정",show_help)
	for row in demo_tabs.get_parent().get_children():
		if row is HBoxContainer:
			for button in row.get_children():
				if button is Button and button.text.contains("저장"): button.text="저장·설정"
	start_hint=Button.new()
	start_hint.theme=ui_theme
	start_hint.position=Vector2(55,640)
	start_hint.size=Vector2(235,32)
	start_hint.text="남자 클릭 → 작업 시작"
	start_hint.pressed.connect(start_human)
	add_child(start_hint)
	for column in settings_dialog.get_children():
		if column is VBoxContainer:
			for node in column.get_children():
				if node is Label:
					node.text=node.text.replace("① 로봇 관리 → 사람 작업 예약하기","① 지도 왼쪽 아래 남자를 클릭해 작업 시작").replace("② 부품제작소 →","② 건설·제작 탭 →").replace("숫자 1~3: 메뉴 / 4: 저장·기록","숫자 1~4: 메뉴 / 5: 저장·기록").replace("목표 탭에서 운반/제작 전력을 선택합니다.","운영 탭에서 공급 우선순위를 바꿉니다.").replace("첫 송신 뒤에는 보급 계획을 골라","첫 송신 뒤 로봇 탭에서 장비 전환, 건설·제작 탭에서 보급 계획을 골라")
	clean_ready=true

func keep_label(column: VBoxContainer, text: String, size: int, list: Array[Node]) -> void:
	var node:=label(column,text,size)
	list.append(node)
func move_to(node: Node,column: VBoxContainer,list: Array[Node]) -> void:
	if node.get_parent()!=column: node.reparent(column)
	else: column.move_child(node,column.get_child_count()-1)
	list.append(node)
	node.show()

func start_human() -> void:
	if not human_active:
		human_active=true
	message="남자가 필요한 회수·운반·제작을 이어갑니다. 첫 부품 2개로 회수 로봇을 예약하세요."
	update_ui()
func talk_to_resident(index: int) -> void:
	if index==0 and robots.size()<3:
		start_human()
	else:
		super.talk_to_resident(index)
func choose_auto() -> void:
	power_mode=0
	power_cooldown=0
	message="자동 균형으로 복귀했습니다. 제작소 원료와 창고 수요를 함께 보충합니다."
	update_ui()

func missing_requirements(index: int) -> String:
	var missing: Array[String]=[]
	if index<4 and robots.size()<index: missing.append("앞 단계 로봇")
	if index==4 and not site_cleared: missing.append("철거 로봇의 발전기 부지 정리")
	if index==5 and not power_restored: missing.append("발전기 가동")
	if index==6:
		if not tier_two: missing.append("제작 로봇 II")
		if built_sites.is_empty(): missing.append("확장 시설 1곳 (폐허 정리 → 시설 설치)")
	return "조건 충족" if missing.is_empty() else "필요: "+" / ".join(missing)

func update_ui() -> void:
	super.update_ui()
	if not clean_ready: return
	for data in [[ops,robot_nodes],[plans,build_nodes],[projects,goal_nodes],[operating,operating_nodes]]:
		for child in data[0].get_children():
			if not data[1].has(child): ui_set(child,"visible",false)
	for node in robot_nodes:
		if node is Label or node==human_button: ui_set(node,"visible",true)
	for node in goal_nodes: ui_set(node,"visible",true)
	for node in operating_nodes: ui_set(node,"visible",true)
	ui_set(expansion_info,"visible",robots.size()>=2)
	ui_set(record_heading,"visible",not robots.is_empty())
	for node in record_buttons: ui_set(node,"visible",not robots.is_empty())
	ui_set(auto_button,"disabled",power_mode==0)
	for button in power_buttons: ui_set(button,"disabled",robots.size()<3 or power_mode==power_buttons.find(button)+1 or power_cooldown>0)
	if robots.size()<3: power_info.text="제작 로봇 도입 후 운반 우선순위를 선택할 수 있습니다."
	for index in range(7):
		var done:=recipe_done(index)
		var pending:=has_job(index)
		recipe_details[index].text=("✓ " if done else "→ ")+RECIPES[index]
		if not done:
			recipe_details[index].text+="\n"+missing_requirements(index)
			recipe_details[index].text+="\n고철 %d · 부품 %d" % [SCRAP_COSTS[index],COSTS[index]]
		ui_set(recipe_buttons[index],"visible",not done)
		recipe_buttons[index].text="예약됨 · 제작소가 순서대로 처리" if pending else "조립 예약" if recipe_unlocked(index) else "선행 작업 후 조립 · 예약 가능" if can_plan(index) else "선행 항목을 먼저 진행하세요"
		ui_set(recipe_buttons[index],"disabled",done or pending or not can_plan(index) or pending_orders.size()>=3)
		ui_set(recipe_cards[index],"visible",selected_recipe==index)
	ui_set(extension_heading,"visible",selected_recipe==7)
	for button in install_buttons: ui_set(button,"visible",selected_recipe==7)
	if supply_started and not supply_complete and assembly<0 and aux_building<0: ui_set(active_cancel_button,"visible",false)
	objective_info.text="현재 목표\n"+demo_next_goal()+"\n\n"+goal_detail()
	guide_button.text="관련 기능 열기 → "+guide_destination()[0]
	demo_info.text="경과 %02d:%02d · 로봇 %d/4" % [int(elapsed)/60,int(elapsed)%60,robots.size()]
	demo_goal.text=demo_next_goal()
	next_action_button.text="안내 → "+guide_destination()[0]
	ui_set(start_hint,"visible",robots.is_empty() and not human_active)
	tree_view.queue_redraw()

func goal_detail() -> String:
	if supply_complete: return "✓ 수작업을 자동화하고 보급 3상자를 운송했습니다.\n계속 운영하거나 저장·설정에서 새로 시작할 수 있습니다."
	if transmitter_restored:
		return "1. 로봇 → 보급 장비 전환\n2. 건설·제작 → 보급 계획과 상자 포장\n3. 출발 준비 구역에 3상자 도착" if not supply_role else "건설·제작 탭에서 계획을 선택하고 상자를 포장하세요.\n운송 %d/3 · 다음 상자 재료도 계속 생산합니다." % delivery_count
	if tier_two: return "송신기 조건\n%s 제작 로봇 II\n%s 확장 시설 1곳\n\n확장이 없다면 로봇에서 폐허 정리, 건설·제작에서 시설 설치를 진행하세요." % ["✓" if tier_two else "□","✓" if not built_sites.is_empty() else "□"]
	if robots.is_empty(): return "왼쪽 아래 남자를 클릭하세요. 반복 클릭은 필요 없습니다.\n부품 2개가 모이면 건설·제작 탭에서 첫 로봇을 예약합니다."
	if robots.size()>=2 and built_sites.is_empty(): return "작은 폐허를 일찍 정리하면 확장 시설의 효과를 오래 활용할 수 있습니다.\n로봇: 부지 정리 → 제작: 시설 설치\n\n제작 트리의 잠긴 항목을 눌러 조건을 확인하세요."
	return "제작 트리에서 다음 항목과 선행 조건을 확인하세요.\n재료가 부족해도 예약하면 준비되는 대로 조립합니다.\n생산이 막히면 운영 탭에서 원인을 확인하세요."

func guide_destination() -> Array:
	if supply_complete: return ["저장·설정",-1]
	if robots.is_empty() and not human_active: return ["로봇",0]
	if transmitter_restored: return ["로봇",0] if not supply_role else ["제작",1]
	if tier_two and built_sites.is_empty() or robots.size()>=2 and built_sites.is_empty():
		return ["로봇",0] if completed_sites.is_empty() else ["제작",1]
	return ["제작",1]

func show_next_action() -> void:
	if not clean_ready: return
	var target:=int(guide_destination()[1])
	if target<0: open_storage()
	else:
		demo_tabs.current_tab=target
		var scroll:=demo_tabs.get_current_tab_control() as ScrollContainer
		if scroll!=null: scroll.scroll_vertical=0
		if target==1 and transmitter_restored: scroll.call_deferred("ensure_control_visible",mission_info)
		elif target==1 and built_sites.is_empty() and not completed_sites.is_empty(): focus_recipe(7)
		elif target==1:
			for index in range(7):
				if not recipe_done(index):
					focus_recipe(index)
					break
		elif target==0 and transmitter_restored: scroll.call_deferred("ensure_control_visible",conversion_button)
		elif target==0 and robots.size()>=2: scroll.call_deferred("ensure_control_visible",site_buttons[0])

func focus_recipe(index: int) -> void:
	selected_recipe=index
	var scroll:=plans.get_parent() as ScrollContainer
	if scroll!=null: scroll.scroll_vertical=0
	message="확장 시설: 로봇 탭에서 폐허 정리 후 설치합니다." if index==7 else RECIPES[index]+" · "+missing_requirements(index)
	update_ui()
	if index==7 and scroll!=null: scroll.call_deferred("ensure_control_visible",install_buttons[0])

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event_key.is_empty() and not storage_layer.visible and not settings_dialog.visible and not completion_dialog.visible:
		if event.keycode==KEY_4:
			demo_tabs.current_tab=3
			get_viewport().set_input_as_handled()
			return
		if event.keycode==KEY_5:
			open_storage()
			get_viewport().set_input_as_handled()
			return
	super._unhandled_input(event)

