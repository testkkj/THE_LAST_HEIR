extends "res://equipment.gd"

const BUILDER_ORE:=12
const BUILDER_PARTS:=6
const BUILDER_SECONDS:=10.0
var development:Dictionary={"built":false,"assembling":false,"charged":false,"assembly_time":0.0,"spent_ore":0,"spent_parts":0,"pos":Vector2(180,380),"phase":"idle","project_time":0.0,"long_route":0.0,"trip_start":-1.0,"trip_config":"","samples_before":[],"samples_after":[],"reward_seen":false,"reward_parts":0}
var builder_path:=PackedVector2Array()
var builder_target:=Vector2.INF
var builder_index:=0
var builder_button:Button
var builder_cancel:Button
var builder_info:Label
var benefit_info:Label
var return_button:Button

func create_ui() -> void:
	super.create_ui()
	builder_button=action_button(plans,"",start_builder)
	builder_cancel=action_button(plans,"전용 로봇 조립 예약 취소 · 차감 재료 반환",cancel_builder)
	builder_info=label(ops,"",14,Color("bce3bb"))
	benefit_info=label(operating,"",15,Color("bce0d8"))
	return_button=action_button(projects,"01 연구소로 돌아가 제작 개선 확인 →",return_to_base)
	for node in [builder_button,builder_cancel,builder_info,benefit_info,return_button]:frontier_nodes.append(node)
	plans.move_child(builder_button,0)
	plans.move_child(builder_cancel,1)
	ops.move_child(builder_info,0)
	operating.move_child(benefit_info,0)
	projects.move_child(return_button,0)
func return_to_base() -> void:
	switch_map(0)
	demo_tabs.current_tab=3
func deploy_frontier() -> bool:
	if not super.deploy_frontier():return false
	development.long_route=path_distance(world_path(frontier_grid,HUB,SITES[1]),HUB)*2
	update_ui()
	return true
func start_builder() -> bool:
	if not frontier.started or not settlement.assigned or not (frontier.cleared or frontier.upgraded) or development.built or development.assembling or equipment.actor>=0 or settlement.job>=0 or frontier.order>=0 or equipment.carrier_mode!=0:return false
	development.assembling=true
	development.assembly_time=BUILDER_SECONDS
	message="전용 건설 로봇 06 조립 예약. 04번이 적재장으로 복귀하며, 05번은 운반을 이어갑니다."
	update_ui()
	return true
func cancel_builder() -> bool:
	if not development.assembling:return false
	if development.charged:
		stored_scrap+=BUILDER_ORE
		stored_parts+=BUILDER_PARTS
		spent_scrap-=BUILDER_ORE
		spent_parts-=BUILDER_PARTS
		development.spent_ore-=BUILDER_ORE
		development.spent_parts-=BUILDER_PARTS
	development.assembling=false
	development.charged=false
	development.assembly_time=0.0
	message="06번 조립 예약을 취소했습니다. 이번 조립에 차감한 재료를 반환했습니다."
	update_ui()
	return true
func advance_builder_assembly(step:float) -> void:
	if field.worker.distance_to(HUB)>1:
		move_worker(HUB,step)
		return
	if not development.charged:
		if stored_scrap<BUILDER_ORE or stored_parts<BUILDER_PARTS:return
		stored_scrap-=BUILDER_ORE
		stored_parts-=BUILDER_PARTS
		spent_scrap+=BUILDER_ORE
		spent_parts+=BUILDER_PARTS
		development.spent_ore+=BUILDER_ORE
		development.spent_parts+=BUILDER_PARTS
		development.charged=true
	development.assembly_time=maxf(0,development.assembly_time-step)
	if development.assembly_time>0:return
	development.built=true
	development.assembling=false
	development.charged=false
	development.pos=Vector2(180,380)
	message="06 전용 건설 로봇 완성. 04 해체 / 05 운반 / 06 건설을 동시에 운영할 수 있습니다."
	log_event("06 전용 건설 로봇 조립 완료")
	update_ui()
func can_field_worker_work() -> bool:
	return not development.assembling and super.can_field_worker_work()
func can_field_carrier_work() -> bool:
	if development.built:return equipment.carrier_mode==0 and not (equipment.actor==2 and frontier.cargo==0)
	return super.can_field_carrier_work()
func frontier_step(step:float) -> void:
	if development.assembling:advance_builder_assembly(step)
	var previous_shipments:int=frontier.shipments
	var config:=str(frontier.cleared)+"/"+str(frontier.upgraded)
	if equipment.carrier_mode!=0 or equipment.actor==2 or not development.built and frontier.order>=0:
		development.trip_start=-1.0
	if development.trip_start>=0 and development.trip_config!=config:development.trip_start=-1.0
	if frontier.phase=="to_source" and frontier.pos.distance_to(HUB)<1 and equipment.carrier_mode==0 and development.trip_start<0:
		development.trip_start=elapsed
		development.trip_config=config
	super.frontier_step(step)
	if config!=str(frontier.cleared)+"/"+str(frontier.upgraded):
		development.samples_after.clear()
		development.trip_start=-1.0
	if frontier.shipments>previous_shipments:
		if development.trip_start>=0 and development.trip_config==config:
			var sample:float=elapsed-development.trip_start
			var key:="samples_after" if frontier.cleared or frontier.upgraded else "samples_before"
			development[key].append(sample)
			while development[key].size()>6:development[key].pop_front()
		development.trip_start=-1.0
func has_field_constructor() -> bool:
	return development.built or super.has_field_constructor()
func can_queue_without_circuits() -> bool:
	return development.built
func frontier_requirement(index:int) -> bool:
	return not development.assembling and super.frontier_requirement(index)
func request_refit(actor:int,target:int) -> bool:
	if development.assembling:return false
	return super.request_refit(actor,target)
func start_setup(index:int) -> bool:
	if development.assembling:return false
	return super.start_setup(index)
func set_worksite(index:int) -> void:
	if development.assembling:
		message="04번은 06번 조립에 배정되어 있습니다. 완료 또는 취소 뒤 회수지를 변경할 수 있습니다."
		return
	super.set_worksite(index)
func process_frontier_order(step:float) -> bool:
	if not development.built:return super.process_frontier_order(step)
	if frontier.order<0:return false
	if not frontier.charged:
		var cost:Vector3i=PROJECT_COSTS[frontier.order]
		if stored_scrap<cost.x or stored_parts<cost.y or frontier.circuits<cost.z:
			development.phase="waiting"
			return false
		if development.pos.distance_to(HUB)>1:
			development.phase="pickup"
			move_builder(HUB,step)
			return false
		stored_scrap-=cost.x
		spent_scrap+=cost.x
		stored_parts-=cost.y
		spent_parts+=cost.y
		frontier.base_parts+=cost.y
		frontier.circuits-=cost.z
		frontier.used_circuits+=cost.z
		frontier.charged=true
		development.phase="walk"
		development.project_time=PROJECT_SECONDS[frontier.order]
	if development.phase=="walk":
		var destination:Vector2=[GATE,HUB,RELAY,ARCHIVE][frontier.order]
		if move_builder(destination,step):development.phase="work"
	elif development.phase=="work":
		development.project_time=maxf(0,development.project_time-step)
		if development.project_time<=0:
			var index:int=frontier.order
			frontier[["cleared","upgraded","relay","archive"][index]]=true
			frontier.order=-1
			frontier.charged=false
			development.phase="idle"
			message="06번 · "+PROJECT_NAMES[index]+" 완료. 05번은 운반을 계속합니다."
			if index==0:rebuild_frontier()
			if index==3:finish_frontier()
	return false
func move_builder(destination:Vector2,step:float) -> bool:
	if development.pos.distance_to(destination)<1:
		development.pos=destination
		return true
	if builder_target!=destination or builder_index>=builder_path.size():
		builder_path=world_path(frontier_grid,development.pos,destination)
		builder_target=destination
		builder_index=0
	var budget:=110.0*step
	while budget>0 and builder_index<builder_path.size():
		var point:=builder_path[builder_index]
		var distance:float=development.pos.distance_to(point)
		if distance<=budget:
			development.pos=point
			budget-=distance
			builder_index+=1
		else:
			development.pos=development.pos.move_toward(point,budget)
			budget=0
	return development.pos.distance_to(destination)<1
func cancel_frontier() -> bool:
	var old_phase:String=frontier.phase
	var old_timer:float=frontier.timer
	var result:=super.cancel_frontier()
	if result and development.built:
		frontier.phase=old_phase
		frontier.timer=old_timer
		development.phase="idle"
		development.project_time=0.0
		builder_target=Vector2.INF
	return result
func rebuild_frontier() -> void:
	super.rebuild_frontier()
	builder_target=Vector2.INF
func parts_target() -> int:
	return maxi(super.parts_target(),BUILDER_PARTS+2) if development.assembling and not development.charged else super.parts_target()
func warehouse_target() -> int:
	return maxi(super.warehouse_target(),BUILDER_ORE+6) if development.assembling and not development.charged else super.warehouse_target()
func scrap_reserve() -> int:
	return maxi(super.scrap_reserve(),BUILDER_ORE) if development.assembling and not development.charged else super.scrap_reserve()
func simulation_step(delta:float) -> void:
	var was_reward:bool=field.reward
	super.simulation_step(delta)
	if field.reward and not was_reward:
		development.reward_seen=true
		development.reward_parts=total_parts
func field_route_length() -> float:
	if frontier_grid==null:return 0
	return path_distance(world_path(frontier_grid,HUB,SITES[1]),HUB)*2
func average(samples:Array) -> float:
	if samples.is_empty():return 0
	var value:=0.0
	for sample in samples:value+=float(sample)
	return value/samples.size()
func benefit_text() -> String:
	var text:="개선 효과"
	var distance:=field_route_length()
	text+="\n먼 폐허 왕복 거리 %.0f → %.0f칸" % [development.long_route/40,distance/40]
	if development.long_route>0:text+=" · %.0f%% 단축" % (100*(1-distance/development.long_route))
	text+="\n05 화물 2 → %d / 현장 적치 4 → %d" % [4 if frontier.upgraded else 2,8 if frontier.upgraded else 4]
	text+="\n전용 건설: "+("05 운반 + 06 공사 동시 진행" if development.built else "미확보 · 05 장비 개조로 겸용 운용")
	if not development.samples_before.is_empty():text+="\n초기 배송 실측 평균 %.1f초" % average(development.samples_before)
	else:text+="\n초기 배송 실측: 아직 없음"
	if not development.samples_after.is_empty():text+="\n개선 후 배송 실측 평균 %.1f초" % average(development.samples_after)
	else:text+="\n개선 후 배송 실측: 다음 배송부터 수집"
	text+="\n실측은 회수지·상차 대기를 포함합니다."
	if robots.size()>=3:
		var now:float=crafting_interval(robots[2])
		var before:float=now/(0.75 if field.reward else 1.0)
		text+="\n\n연구소 제작 간격 %.2f → %.2f초" % [before,now]
		text+="\n"+("회수 설계 적용 · 작업 시간 25% 단축" if field.reward else "기록 회수·설계 적용 시 단축")
		text+="\n설비 기준 생산 %.1f → %.1f개/분" % [60/before,60/now]
		text+="\n재료 공급 시 기준이며 실제 생산량과 다릅니다."
	return text
func update_ui() -> void:
	super.update_ui()
	if builder_button==null:return
	ui_set(benefit_info,"visible",frontier.started)
	benefit_info.text=benefit_text() if frontier.started else ""
	ui_set(return_button,"visible",map_view==1 and field.reward)
	ui_set(builder_button,"visible",map_view==1 and settlement.assigned)
	ui_set(builder_cancel,"visible",map_view==1 and development.assembling)
	ui_set(builder_info,"visible",map_view==1 and settlement.carrier)
	if map_view!=1:return
	demo_info.text="경과 %02d:%02d · 연구소3 / 현장%d" % [int(elapsed)/60,int(elapsed)%60,3 if development.built else 2]
	ui_set(frontier_robot,"visible",not development.built)
	builder_button.tooltip_text="조립 중 04번의 해체가 쉬며 05번 운반은 계속됩니다. 완성 후 06번이 공사를 맡습니다."
	builder_button.text="✓ 06 전용 건설 로봇 확보" if development.built else "06 전용 건설 로봇 조립 예약\n고철12 + 부품6 · 조립10초"
	builder_button.text+="\n05 운반을 멈추지 않고 공사 · 선택 투자"
	if not (frontier.cleared or frontier.upgraded):builder_button.text+="\n지름길 또는 적재함 개선 후 해금"
	elif equipment.carrier_mode!=0 and not development.built:builder_button.text+="\n05 운반 장비로 복귀한 뒤 조립 가능"
	ui_set(builder_button,"disabled",development.built or development.assembling or not (frontier.cleared or frontier.upgraded) or equipment.carrier_mode!=0 or equipment.actor>=0 or settlement.job>=0 or frontier.order>=0)
	builder_info.text="06 전용 건설 로봇: "+{"idle":"건설 지시 대기","waiting":"재료 배송 대기","pickup":"적재장에 지원 재료 수령하러 이동","walk":"공사 현장으로 이동","work":"현장 작업 %.1f초" % development.project_time}.get(development.phase,"대기") if development.built else "선택 투자: 06 건설 로봇 · 첫 개선 뒤 건설·제작에서 확보"
	if development.assembling:
		builder_info.text="04 → 06번 조립 중 · "+("%.1f초" % development.assembly_time if development.charged else "복귀·재료 준비 대기")+"\n05번은 회로를 운반합니다."
		ui_set(equipment_open,"disabled",true)
		for button in field_work_buttons:ui_set(button,"disabled",true)
		for button in frontier_projects:ui_set(button,"disabled",true)
		ui_set(apply_button,"disabled",true)
	if development.built:
		if equipment.carrier_mode!=0:
			ui_set(frontier_robot,"visible",true)
			builder_info.text+="\n05번은 건설 장비입니다. 로봇 장비 개조에서 운반으로 복귀하세요."
		frontier_robot.text="04 해체 / 05 "+("회로 운반" if equipment.carrier_mode==0 else "건설 장비 · 운반 전환 필요")+" / 06 건설\n운반과 공사를 별도로 진행합니다."
		for index in range(4):
			var button:=frontier_projects[index]
			button.text=button.text.replace("회로 배송 먼저", "06 재료 배송 대기 가능")
			if frontier.order==index:button.text=PROJECT_NAMES[index]+"\n06번: "+("현장 작업 %.1f초" % development.project_time if frontier.charged else "지원 재료·회로 배송 대기")
		frontier_goal.text+="\n\n전용 로봇 확보: 05 운반 / 06 건설 분담.\n공사는 회로가 부족해도 예약하고 배송을 기다릴 수 있습니다."
	else:frontier_goal.text+="\n\n선택 발전: 첫 개선 후 06 전용 건설 로봇 투자 또는 05 겸용 개조를 유지할 수 있습니다."
	frontier_ops.text+="\n\n전용 로봇 투자: 고철%d / 부품%d" % [development.spent_ore,development.spent_parts]
func demo_next_goal() -> String:
	if map_view!=1 or not development.built:return super.demo_next_goal()
	if equipment.carrier_mode!=0:return "로봇 → 05 운반 장비 복귀 · 06 공사 전담"
	if development.assembling:return "06 전용 건설 로봇 조립 중"
	if field.reward:return "두 거점 연결 완료 · 운영에서 개선 효과 확인"
	if frontier.archive:return "회수 기록 읽기 → 제작 설계 적용"
	if frontier.order>=0:return "06 "+PROJECT_NAMES[frontier.order]+" · 05 운반 유지"
	if frontier.relay:
		if field.delivered_sites[1]<4:return "로봇 → 먼 폐허 회수·배송 4개 확보"
		return "06 기록보관소 복구 지시"
	return "06 전력 중계기 건설 지시"
func needs_equipment_action() -> bool:
	if not development.built:return super.needs_equipment_action()
	return map_view==1 and (equipment.carrier_mode!=0 or frontier.relay and not frontier.archive and field.delivered_sites[1]<4 and field.worksite!=1)
func guide_destination() -> Array:
	if map_view!=1 or not development.built:return super.guide_destination()
	if equipment.carrier_mode!=0:return ["로봇 · 운반 장비 복귀",0]
	if needs_equipment_action():return ["로봇 · 회수지 배정",0]
	if frontier.archive and not settlement.read:return ["목표 · 회수 기록",2]
	if field.reward:return ["운영 · 개선 효과",3]
	return ["제작 · 06 건설",1]
func show_next_action() -> void:
	if map_view==1 and development.built:demo_tabs.current_tab=int(guide_destination()[1])
	else:super.show_next_action()
func _draw() -> void:
	super._draw()
	if map_view!=1 or font==null:return
	if development.built:
		draw_style_box(styled(Color("102a39"),Color("30586d"),5),Rect2(569,12,140,39))
		text_at(Vector2(579,37),"현장 3대",17,Color("e3eef1"))
		var texture:Texture2D=polish_sprites[1]
		var size:=texture.get_size()
		size*=minf(70/size.x,66/size.y)
		draw_texture_rect(texture,Rect2(development.pos+Vector2(-size.x/2,12-size.y),size),false)
		text_at(development.pos+Vector2(-26,32),"06 건설",11,Color("b7e5a4"))
		if development.phase=="work":paint_sparks(development.pos+Vector2(15,-12),3)
	if development.assembling and development.charged:paint_sparks(field.worker+Vector2(18,-12),3)
	draw_rect(Rect2(390,77,334,66),Color("0b202a"))
	art(2,Vector2(412,132),Vector2(28,28))
	text_at(Vector2(435,102),"회로 %d · 운반 중 %d" % [frontier.circuits,frontier.cargo],13,Color("aedbd9"))
	text_at(Vector2(435,128),"먼 폐허 왕복 %.0f → %.0f칸" % [development.long_route/40,field_route_length()/40],13)
func iteration_fields() -> Array[String]:
	var fields:=super.iteration_fields()
	fields.append("development")
	return fields
func valid_construction_equipment(state:Dictionary) -> bool:
	return state.has("development") and state.development is Dictionary and state.development.get("built",false)==true or super.valid_construction_equipment(state)
func valid_frontier_operator(state:Dictionary) -> bool:
	if not state.has("development") or not state.development is Dictionary or not state.development.get("built",false):return super.valid_frontier_operator(state)
	var f:Dictionary=state.frontier
	var d:Dictionary=state.development
	return not (f.charged and f.order<0) and f.phase not in ["project_walk","project_work","support_pickup"] and f.charged==(d.get("phase","") in ["walk","work"])
func valid_campaign(state:Dictionary) -> bool:
	if not super.valid_campaign(state) or not state.has("development") or not state.development is Dictionary:return false
	var d:Dictionary=state.development
	if not d.has_all(["built","assembling","charged","assembly_time","spent_ore","spent_parts","pos","phase","project_time","long_route","trip_start","trip_config","samples_before","samples_after","reward_seen","reward_parts"]):return false
	for key in ["built","assembling","charged","reward_seen"]:
		if not d[key] is bool:return false
	for key in ["spent_ore","spent_parts","reward_parts"]:
		if not d[key] is int or not SaveData.number_between(d[key],0,10000000):return false
	if d.built and d.assembling or d.charged and not d.assembling:return false
	if d.spent_ore!=BUILDER_ORE*(int(d.built)+int(d.charged)) or d.spent_parts!=BUILDER_PARTS*(int(d.built)+int(d.charged)):return false
	if d.spent_ore+state.equipment.spent_ore>state.spent_scrap or d.spent_parts+state.equipment.spent_parts+state.frontier.base_parts>state.spent_parts:return false
	if (d.built or d.assembling) and (not state.settlement.assigned or not (state.frontier.cleared or state.frontier.upgraded)):return false
	if d.assembling and (state.equipment.actor>=0 or state.frontier.order>=0 or state.settlement.job>=0 or state.equipment.carrier_mode!=0):return false
	if not SaveData.number_between(d.assembly_time,0,10) or not SaveData.number_between(d.project_time,0,30) or not SaveData.number_between(d.long_route,0,10000) or not SaveData.number_between(d.trip_start,-1,state.elapsed):return false
	if not d.trip_config is String or d.trip_config.length()>20:return false
	if not SaveData.vector_valid(d.pos) or not Rect2(0,120,740,560).has_point(d.pos):return false
	if d.phase not in ["idle","waiting","pickup","walk","work"] or not d.built and d.phase!="idle":return false
	if d.phase in ["waiting","pickup","walk","work"] and state.frontier.order<0:return false
	for key in ["samples_before","samples_after"]:
		if not d[key] is Array or d[key].size()>6:return false
		for sample in d[key]:
			if not SaveData.number_between(sample,0,10000000):return false
	if d.reward_seen!=state.field.reward or d.reward_parts>state.total_parts:return false
	return true


func can_refit_during_order(actor:int) -> bool:
	return development.built and actor==2
func valid_parallel_refit(state:Dictionary) -> bool:
	return state.equipment.actor==2 and state.has("development") and state.development is Dictionary and state.development.get("built",false)==true
