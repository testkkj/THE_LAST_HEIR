extends "res://settlement.gd"

const REFIT_ORE:=4
const REFIT_PARTS:=2
const REFIT_SECONDS:=6.0
var equipment:Dictionary={"actor":-1,"target":-1,"charged":false,"time":0.0,"completed":0,"spent_ore":0,"spent_parts":0,"worker_ready":false,"carrier_mode":0,"counts":[0,0,0]}
var equipment_dialog:AcceptDialog
var equipment_choices:OptionButton
var equipment_preview:Label
var equipment_confirm:Button
var equipment_cancel:Button
var equipment_open:Button
var equipment_info:Label

func create_ui() -> void:
	super.create_ui()
	equipment_open=action_button(ops,"로봇 장비 개조 · 역할 선택",open_equipment)
	equipment_info=label(ops,"",14,Color("dfcca6"))
	equipment_cancel=action_button(ops,"개조 예약 취소 · 차감 재료 반환",cancel_refit)
	for node in [equipment_open,equipment_info,equipment_cancel]:
		robot_nodes.append(node)
		frontier_nodes.append(node)
	ops.move_child(equipment_open,0)
	ops.move_child(equipment_info,1)
	ops.move_child(equipment_cancel,2)
	equipment_dialog=AcceptDialog.new()
	equipment_dialog.title="로봇 장비 개조"
	equipment_dialog.get_ok_button().text="닫기"
	var box:=VBoxContainer.new()
	equipment_dialog.add_child(box)
	box.custom_minimum_size=Vector2(524,0)
	box.offset_left=16
	box.offset_top=16
	box.offset_right=540
	equipment_choices=OptionButton.new()
	box.add_child(equipment_choices)
	equipment_choices.item_selected.connect(update_refit_preview)
	equipment_preview=label(box,"",16,Color("e4d4b6"))
	equipment_preview.autowrap_mode=TextServer.AUTOWRAP_OFF
	equipment_preview.custom_minimum_size=Vector2(520,0)
	equipment_confirm=action_button(box,"선택한 장비로 개조 예약",confirm_refit)
	add_child(equipment_dialog)
func role_name(actor:int,target:int) -> String:
	if actor==1:return "04 현장 해체 장비"
	return ("04 " if actor==0 else "05 ")+("보급·운반 장비" if target==1 and actor==0 or target==0 and actor==2 else "철거 장비" if actor==0 else "현장 건설 장비")
func open_equipment() -> void:
	equipment_choices.clear()
	var choices:Array[Vector2i]=[]
	if not frontier.started:
		choices=[Vector2i(0,1),Vector2i(0,0)]
	else:
		if not equipment.worker_ready:choices.append(Vector2i(1,2))
		if settlement.carrier:choices.append_array([Vector2i(2,0),Vector2i(2,1)])
	for choice in choices:
		equipment_choices.add_item(role_name(choice.x,choice.y))
		equipment_choices.set_item_metadata(equipment_choices.item_count-1,choice)
	update_refit_preview()
	equipment_dialog.popup_centered(Vector2i(560,480))
func update_refit_preview(_index:int=0) -> void:
	if equipment_choices.item_count==0:
		equipment_preview.text="먼저 건설·제작에서 적재장과 운반기를 준비하세요."
		ui_set(equipment_confirm,"disabled",true)
		return
	var choice:Vector2i=equipment_choices.get_item_metadata(equipment_choices.selected)
	var current:bool=supply_role==(choice.y==1) if choice.x==0 else equipment.worker_ready if choice.x==1 else equipment.carrier_mode==choice.y
	equipment_preview.text="선택: %s\n고철 %d + 부품 %d · 현장 작업 %.0f초\n현재 재고: 고철 %d / 부품 %d\n\n" % [role_name(choice.x,choice.y),REFIT_ORE,REFIT_PARTS,REFIT_SECONDS,stored_scrap,stored_parts]
	equipment_preview.text+="현재 장착 중인 장비입니다." if current else "현재 장비를 유지하며 정비 위치로 복귀합니다.\n짐을 먼저 배송하고, 재료가 준비되면 차감합니다.\n작업 완료 후 역할과 외형이 변경됩니다.\n취소 시 이번 개조 재료를 전부 반환합니다."
	if choice.x==2 and choice.y==1:equipment_preview.text+="\n\n건설 중에는 회로를 운반하지 않습니다.\n비축 회로 %d · 전력에 6 / 기록소에 10 필요.\n회로가 부족하면 운반 장비로 다시 개조해야 합니다." % frontier.circuits
	ui_set(equipment_confirm,"disabled",current or equipment.actor>=0 or frontier.order>=0 and not can_refit_during_order(choice.x) or settlement.job>=0)
func confirm_refit() -> void:
	if equipment_choices.item_count==0:return
	var choice:Vector2i=equipment_choices.get_item_metadata(equipment_choices.selected)
	if request_refit(choice.x,choice.y):equipment_dialog.hide()
func request_refit(actor:int,target:int) -> bool:
	if equipment.actor>=0 or frontier.order>=0 and not can_refit_during_order(actor) or settlement.job>=0:return false
	if actor==0:
		if frontier.started or not transmitter_restored or robots.size()!=4 or supply_started and not supply_complete or target not in [0,1] or supply_role==(target==1):return false
	elif actor==1:
		if not frontier.started or not settlement.carrier or equipment.worker_ready or target!=2:return false
	elif actor==2:
		if not frontier.started or not settlement.carrier or target not in [0,1] or target==equipment.carrier_mode:return false
	else:return false
	equipment.actor=actor
	equipment.target=target
	equipment.charged=false
	equipment.time=REFIT_SECONDS
	message=role_name(actor,target)+" 개조 예약. 화물 배송 → 정비 위치 복귀 → 재료 차감 → 작업 완료 후 전환."
	update_ui()
	return true
func cancel_refit() -> bool:
	if equipment.actor<0:return false
	var canceled_actor:int=equipment.actor
	if equipment.charged:
		stored_scrap+=REFIT_ORE
		stored_parts+=REFIT_PARTS
		spent_scrap-=REFIT_ORE
		spent_parts-=REFIT_PARTS
		equipment.spent_ore-=REFIT_ORE
		equipment.spent_parts-=REFIT_PARTS
	equipment.actor=-1
	equipment.target=-1
	equipment.charged=false
	equipment.time=0.0
	if canceled_actor==2:
		frontier.phase="to_hub" if frontier.cargo>0 else "to_source"
		frontier.timer=0.0
		frontier_target=Vector2.INF
	message="개조를 취소했습니다. 기존 장비를 유지하고 이번 개조 재료를 반환했습니다."
	update_ui()
	return true
func advance_refit(step:float) -> void:
	var actor:int=equipment.actor
	var arrived:=false
	if actor==0:arrived=approach(robots[3],Vector2(580,420),step)
	elif actor==1:
		if field.worker.distance_to(HUB)>1:move_worker(HUB,step)
		arrived=field.worker.distance_to(HUB)<1
	else:arrived=move_frontier(HUB,step)
	if not arrived:return
	if not equipment.charged:
		if stored_scrap<REFIT_ORE or stored_parts<REFIT_PARTS:return
		stored_scrap-=REFIT_ORE
		stored_parts-=REFIT_PARTS
		spent_scrap+=REFIT_ORE
		spent_parts+=REFIT_PARTS
		equipment.spent_ore+=REFIT_ORE
		equipment.spent_parts+=REFIT_PARTS
		equipment.charged=true
	equipment.time=maxf(0,equipment.time-step)
	if equipment.time>0:return
	var target:int=equipment.target
	if actor==0:
		supply_role=target==1
		robots[3].state="idle"
	elif actor==1:equipment.worker_ready=true
	else:
		equipment.carrier_mode=target
		frontier.phase="to_source"
		frontier.timer=0.0
		frontier_target=Vector2.INF
	equipment.completed+=1
	equipment.counts[actor]+=1
	equipment.actor=-1
	equipment.target=-1
	equipment.charged=false
	message=role_name(actor,target)+" 개조 완료."
	if frontier.started:log_event(message)
	update_ui()
func convert_role() -> void:
	open_equipment()
func process_demolition(robot:Dictionary,step:float) -> void:
	if equipment.actor==0:
		if robot.carried>0:super.process_demolition(robot,step)
		else:advance_refit(step)
		return
	super.process_demolition(robot,step)
func frontier_step(step:float) -> void:
	if equipment.actor==1:
		advance_refit(step)
	elif equipment.actor==2:
		if frontier.cargo==0:advance_refit(step)
	super.frontier_step(step)
func can_field_worker_work() -> bool:
	return equipment.worker_ready and equipment.actor!=1
func can_field_carrier_work() -> bool:
	if equipment.actor==2 and frontier.cargo==0:return false
	return equipment.carrier_mode==0 or frontier.order>=0
func field_worker_texture() -> Texture2D:
	return polish_sprites[0] if equipment.worker_ready else worker_art[3]
func field_carrier_texture() -> Texture2D:
	return polish_sprites[0] if equipment.carrier_mode==1 else worker_art[3]
func set_worksite(index:int) -> void:
	if not equipment.worker_ready or equipment.actor==1:
		message="로봇 장비 개조에서 04번의 현장 해체 장비를 장착하세요."
		return
	super.set_worksite(index)
func frontier_requirement(index:int) -> bool:
	return equipment.actor<0 and has_field_constructor() and super.frontier_requirement(index)
func queue_frontier(index:int) -> bool:
	if index not in [0,1,2,3]:return false
	if not has_field_constructor():
		message="05번은 운반 장비입니다. 로봇에서 현장 건설 장비로 개조한 뒤 건설을 지시하세요."
		return false
	if frontier.circuits<PROJECT_COSTS[index].z and not can_queue_without_circuits():
		message="회로가 부족합니다. 운반 장비로 회로를 배송한 뒤 건설 장비를 선택하세요."
		return false
	return super.queue_frontier(index)
func start_setup(index:int) -> bool:
	if equipment.actor>=0:return false
	return super.start_setup(index)
func deploy_frontier() -> bool:
	if equipment.actor>=0:return false
	return super.deploy_frontier()
func start_supply() -> bool:
	if equipment.actor>=0:return false
	return super.start_supply()
func parts_target() -> int:
	return maxi(super.parts_target(),REFIT_PARTS+2) if equipment.actor>=0 and not equipment.charged else super.parts_target()
func warehouse_target() -> int:
	return maxi(super.warehouse_target(),REFIT_ORE+6) if equipment.actor>=0 and not equipment.charged else super.warehouse_target()
func scrap_reserve() -> int:
	return maxi(super.scrap_reserve(),REFIT_ORE) if equipment.actor>=0 and not equipment.charged else super.scrap_reserve()
func update_ui() -> void:
	super.update_ui()
	if equipment_open==null:return
	ui_set(equipment_open,"visible",frontier.started and map_view==1 and settlement.carrier or not frontier.started and transmitter_restored)
	ui_set(equipment_open,"disabled",equipment.actor>=0 or frontier.order>=0 and not can_refit_during_order(2) or settlement.job>=0)
	ui_set(equipment_info,"visible",ui_get(equipment_open,"visible"))
	ui_set(equipment_cancel,"visible",equipment.actor>=0 and (map_view==1 if frontier.started else true))
	ui_set(conversion_button,"visible",false)
	equipment_info.text="개조: 고철4 + 부품2 · 6초\n"
	if equipment.actor>=0:
		equipment_info.text+=role_name(equipment.actor,equipment.target)+"\n"+("정비 위치에서 작업 · %.1f초" % equipment.time if equipment.charged else "배송·복귀·재료 준비 대기")
	else:equipment_info.text+="04 "+("현장 해체" if equipment.worker_ready else "보급 장비")+" / 05 "+("현장 건설" if equipment.carrier_mode==1 else "회로 운반") if frontier.started else "장비를 선택하고 개조를 예약하세요."
	if map_view!=1:return
	for button in field_work_buttons:ui_set(button,"disabled",not equipment.worker_ready or equipment.actor>=0)
	for button in field_priority_buttons:ui_set(button,"disabled",equipment.carrier_mode!=0 or equipment.actor==2)
	for index in range(4):
		var button:=frontier_projects[index]
		var cost:Vector3i=PROJECT_COSTS[index]
		button.text=("✓ " if frontier_done(index) else "")+PROJECT_NAMES[index]+"\n고철%d · 부품%d · 회로%d" % [cost.x,cost.y,cost.z]
		if frontier.order==index:button.text+="\n"+("현장 작업 %.1f초" % frontier.timer if frontier.charged else "연구소 재료 준비 중")
		elif not frontier_done(index):
			if not has_field_constructor():button.text+="\n로봇 → 05 현장 건설 장비 개조 필요"
			elif not super.frontier_requirement(index):button.text+="\n필요: "+("운반기 조립과 첫 회수지 배정" if index<2 else "지름길 또는 적재함 개선" if index==2 else "전력 건설 + 먼 폐허 회로 배송4")
			elif frontier.circuits<cost.z:button.text+="\n회로 배송 먼저 · 비축%d / 필요%d" % [frontier.circuits,cost.z]
		ui_set(button,"disabled",frontier.order>=0 or not frontier_requirement(index) or frontier.circuits<cost.z and not can_queue_without_circuits())
	if not equipment.worker_ready and settlement.carrier:
		field_info.text="04번은 보급 장비를 유지하고 있습니다.\n로봇 장비 개조 → 04 현장 해체 선택\n고철4 + 부품2 · 6초 후 회수지 배정 가능"
	frontier_robot.text="04 "+("현장 해체" if equipment.worker_ready else "보급 장비")+" / 05 "+("현장 건설 · 회로 운반 중지" if equipment.carrier_mode==1 else "회로 운반")+"\n역할과 외형은 개조 완료 때만 변경됩니다."
	if equipment.carrier_mode==1 and frontier.order<0 and equipment.actor<0:
		frontier_robot.text+="\n건설 대기 · 회로 배송은 운반 장비로 개조 후 재개"
	if equipment_dialog.visible:update_refit_preview()
	frontier_goal.text=frontier_goal.text.replace("첫 회수지 배정","해체 장비 개조·회수지 배정")
	frontier_ops.text+="\n\n장비 개조 %d회 · 사용 고철%d / 부품%d" % [equipment.completed,equipment.spent_ore,equipment.spent_parts]
func demo_next_goal() -> String:
	if map_view==1 and settlement.carrier and not equipment.worker_ready:return "로봇 → 04 현장 해체 장비 개조"
	if map_view==1 and frontier.relay and not frontier.archive and field.delivered_sites[1]<4 and field.worksite!=1:return "로봇 → 먼 장비 폐허 배정 · 회로 배송4"
	if map_view==1 and settlement.assigned and not frontier.archive and frontier.order<0 and equipment.actor<0:
		var index:=0 if not (frontier.cleared or frontier.upgraded) else 2 if not frontier.relay else 3
		if equipment.carrier_mode==0 and frontier.circuits>=PROJECT_COSTS[index].z and (index!=3 or field.delivered_sites[1]>=4):return "05 건설 장비 개조 → "+PROJECT_NAMES[index]
		if equipment.carrier_mode==1 and (frontier.circuits<PROJECT_COSTS[index].z or index==3 and field.delivered_sites[1]<4):return "로봇 → 05 보급·운반 장비로 개조 · 회로 배송 재개"
	return super.demo_next_goal()
func needs_equipment_action() -> bool:
	if map_view!=1 or not settlement.carrier:return false
	if not equipment.worker_ready:return true
	if frontier.relay and not frontier.archive and field.delivered_sites[1]<4 and field.worksite!=1:return true
	if not settlement.assigned or frontier.archive or frontier.order>=0 or equipment.actor>=0:return false
	var index:=0 if not (frontier.cleared or frontier.upgraded) else 2 if not frontier.relay else 3
	return equipment.carrier_mode==0 and frontier.circuits>=PROJECT_COSTS[index].z and (index!=3 or field.delivered_sites[1]>=4) or equipment.carrier_mode==1 and (frontier.circuits<PROJECT_COSTS[index].z or index==3 and field.delivered_sites[1]<4)
func guide_destination() -> Array:
	if map_view==1 and frontier.relay and not frontier.archive and field.delivered_sites[1]<4 and field.worksite!=1:return ["로봇 · 회수지 배정",0]
	if needs_equipment_action():return ["로봇 · 장비 개조",0]
	return super.guide_destination()
func show_next_action() -> void:
	if needs_equipment_action():demo_tabs.current_tab=0
	elif not frontier.started and transmitter_restored and not supply_role:
		demo_tabs.current_tab=0
		(ops.get_parent() as ScrollContainer).call_deferred("ensure_control_visible",equipment_open)
	else:super.show_next_action()
func iteration_fields() -> Array[String]:
	var fields:=super.iteration_fields()
	fields.append("equipment")
	return fields
func valid_campaign(state:Dictionary) -> bool:
	if not super.valid_campaign(state) or not state.has("equipment") or not state.equipment is Dictionary:return false
	var e:Dictionary=state.equipment
	if not e.has_all(["actor","target","charged","time","completed","spent_ore","spent_parts","worker_ready","carrier_mode","counts"]):return false
	for key in ["actor","target","completed","spent_ore","spent_parts","carrier_mode"]:
		if not e[key] is int:return false
	if e.actor not in [-1,0,1,2] or e.carrier_mode not in [0,1] or not e.charged is bool or not e.worker_ready is bool:return false
	if not SaveData.number_between(e.time,0,REFIT_SECONDS) or not SaveData.number_between(e.completed,0,100000):return false
	if not e.counts is Array or e.counts.size()!=3:return false
	for value in e.counts:
		if not value is int or not SaveData.number_between(value,0,100000):return false
	if e.completed!=e.counts[0]+e.counts[1]+e.counts[2] or e.counts[1]>1:return false
	if state.supply_role!=(e.counts[0]%2==1) or e.worker_ready!=(e.counts[1]==1) or e.carrier_mode!=e.counts[2]%2:return false
	if e.spent_ore!=REFIT_ORE*(e.completed+int(e.charged)) or e.spent_parts!=REFIT_PARTS*(e.completed+int(e.charged)):return false
	if e.spent_ore>state.spent_scrap or e.spent_parts+state.frontier.base_parts>state.spent_parts:return false
	if e.actor<0 and (e.charged or e.target!=-1 or e.time!=0):return false
	if e.actor>=0 and (state.frontier.order>=0 and not valid_parallel_refit(state) or state.settlement.job>=0):return false
	if e.actor==0 and (state.frontier.started or e.target not in [0,1] or state.supply_role==(e.target==1)):return false
	if e.actor==1 and (not state.settlement.carrier or e.worker_ready or e.target!=2):return false
	if e.actor==2 and (not state.settlement.carrier or e.target not in [0,1] or e.target==e.carrier_mode):return false
	if state.settlement.assigned and not e.worker_ready:return false
	if state.frontier.order>=0 and not valid_construction_equipment(state):return false
	return true

func field_carrier_label() -> String:
	return "05 건설" if equipment.carrier_mode==1 else "05 운반"
func field_worker_label() -> String:
	return "04 해체" if equipment.worker_ready else "04 보급"

func _draw() -> void:
	super._draw()
	if equipment.actor<0 or not equipment.charged or (equipment.actor==0 and map_view!=0) or (equipment.actor!=0 and map_view!=1):return
	var point:Vector2=robots[3].pos if equipment.actor==0 else field.worker if equipment.actor==1 else frontier.pos
	paint_sparks(point+Vector2(18,-12),3)
	draw_rect(Rect2(point+Vector2(-24,35),Vector2(48,5)),Color("112831"))
	draw_rect(Rect2(point+Vector2(-24,35),Vector2(48*(1-equipment.time/REFIT_SECONDS),5)),Color("e6b87b"))
	text_at(point+Vector2(-28,-45),"장비 개조",11,Color("e9c58f"))

func has_field_constructor() -> bool:
	return equipment.carrier_mode==1
func can_queue_without_circuits() -> bool:
	return false
func valid_construction_equipment(state:Dictionary) -> bool:
	return state.equipment.carrier_mode==1

func can_refit_during_order(_actor:int) -> bool:
	return false
func valid_parallel_refit(_state:Dictionary) -> bool:
	return false
