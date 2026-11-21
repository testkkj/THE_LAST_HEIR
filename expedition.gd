extends "res://frontier.gd"

const SITES:=[Vector2(180,220),Vector2(620,300)]
const SITE_NAMES:=["가까운 자재 폐허","먼 장비 폐허"]
var field:Dictionary={"worksite":0,"priority":-1,"pickup":0,"buffers":[0,0],"remaining":[16,40],"produced":0,"worker":Vector2(140,340),"timer":0.0,"blocked":0.0,"moving":0.0,"delivered":0,"reward":false,"delivered_sites":[0,0],"cargo_site":0}
var field_work_buttons:Array[Button]=[]
var field_priority_buttons:Array[Button]=[]
var field_info:Label
var record_button:Button
var record_dialog:AcceptDialog

func create_ui() -> void:
	super.create_ui()
	var work_row:=HBoxContainer.new()
	ops.add_child(work_row)
	frontier_nodes.append(work_row)
	var priority_row:=HBoxContainer.new()
	ops.add_child(priority_row)
	frontier_nodes.append(priority_row)
	ops.move_child(work_row,0)
	ops.move_child(priority_row,1)
	field_info=label(ops,"",15,Color("c6ded6"))
	ops.move_child(field_info,2)
	frontier_nodes.append(field_info)
	for index in range(2):
		var button:=action_button(work_row,"",set_worksite.bind(index))
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		field_work_buttons.append(button)
		frontier_nodes.append(button)
	for index in range(3):
		var button:=action_button(priority_row,"",set_priority.bind(index-1))
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		field_priority_buttons.append(button)
		frontier_nodes.append(button)
	record_button=action_button(projects,"회수 기록 읽기 · 연구소 개선 확인",show_record)
	frontier_nodes.append(record_button)
	record_dialog=AcceptDialog.new()
	record_dialog.title="회수 기록 · 유지보수 메모 017"
	record_dialog.dialog_text="전시관의 오래된 장비도 아직 움직인다.\n새 모델이 들어온 뒤에도, 나는 이 회로를 버리지 못했다.\n— 이름이 지워진 정비 기록\n\n남자: …이 설계라면 우리 제작소에도 쓸 수 있겠어.\nAI: 복원했습니다. 다음 작업부터 적용하겠습니다.\n\n보상: 연구소 부품 제작 시간 25% 단축.\n연구소로 돌아가 제작 로봇의 작업을 확인할 수 있습니다."
	add_child(record_dialog)

func deploy_frontier() -> bool:
	if not super.deploy_frontier():return false
	message="보급 상자의 현장 운반기 05 가동. 04는 해체, 05는 운반을 맡습니다. 로봇에서 작업 장소와 운반 우선순위를 선택하세요."
	return true
func set_worksite(index:int) -> void:
	if index not in [0,1] or not frontier.started:return
	field.worksite=index
	field.timer=0.0
	message=SITE_NAMES[index]+"에 해체 로봇 04 배정. 이동 후 자동 작업합니다."
	update_ui()
func set_priority(index:int) -> void:
	if index not in [-1,0,1]:return
	field.priority=index
	message="운반 우선순위 변경. 이미 실은 화물은 먼저 배송합니다. 비어 있으면 다른 폐허도 자동 지원합니다."
	update_ui()
func choose_pickup() -> int:
	if field.priority>=0 and field.buffers[field.priority]>0:return field.priority
	if field.buffers[0]>0 and field.buffers[1]>0:
		return 0 if field.buffers[0]>=field.buffers[1] else 1
	if field.buffers[1]>0:return 1
	return 0
func source_position() -> Vector2:
	return SITES[field.pickup]
func harvest_frontier() -> int:
	var index:int=field.pickup
	var count:=mini(int(field.buffers[index]),4 if frontier.upgraded else 2)
	field.buffers[index]-=count
	return count
func move_worker(target:Vector2,step:float) -> void:
	var path:=world_path(frontier_grid,field.worker,target)
	var budget:=100.0*step
	for point in path:
		var distance:float=field.worker.distance_to(point)
		if distance<=budget:
			field.worker=point
			budget-=distance
		else:
			field.worker=field.worker.move_toward(point,budget)
			break
func frontier_step(step:float) -> void:
	var index:int=field.worksite
	var limit:=8 if frontier.upgraded else 4
	if can_field_worker_work():
		if field.worker.distance_to(SITES[index])>1:
			move_worker(SITES[index],step)
			field.moving+=step
		elif field.remaining[index]<=0:
			# One-time depletion switches to the remaining site, preventing a silent deadlock.
			pass # Next salvage site is explicitly selected by the player.
		elif field.buffers[index]>=limit:
			field.blocked+=step
		else:
			field.timer+=step
			var interval:=4.0 if index==0 else 3.0
			if field.timer>=interval:
				var count:=mini(mini(1 if index==0 else 2,limit-int(field.buffers[index])),int(field.remaining[index]))
				field.buffers[index]+=count
				field.remaining[index]-=count
				field.produced+=count
				field.timer=0.0
	if not can_field_carrier_work():
		process_frontier_order(step)
		return
	# Empty source never creates cargo. Carrier waits at hub until a real buffer exists.
	if frontier.phase=="idle" and frontier.circuits<24 and field.buffers[0]+field.buffers[1]==0 and frontier.order<0:
		return
	if frontier.phase in ["idle","to_source"] and frontier.cargo==0:
		if frontier.phase=="idle" or field.buffers[field.pickup]==0:
			field.pickup=choose_pickup()
	var old_shipments:int=frontier.shipments
	var old_cargo:int=frontier.cargo
	var old_total:int=frontier.total_circuits
	super.frontier_step(step)
	if frontier.total_circuits>old_total:field.cargo_site=field.pickup
	if frontier.shipments>old_shipments:
		field.delivered=frontier.total_circuits-frontier.cargo
		field.delivered_sites[field.cargo_site]+=old_cargo
	# Loading from a prepared pile takes one second, rather than performing a second salvage job.
	if frontier.phase=="salvage":frontier.timer=minf(frontier.timer,1.0)

func frontier_requirement(index:int) -> bool:
	if index in [0,1]:return frontier.started and not frontier_done(index)
	if index==3 and field.delivered_sites[1]<4:return false
	return super.frontier_requirement(index)
func demo_next_goal() -> String:
	if map_view==1:
		if frontier.archive:return "기록 회수 완료 · 연구소 제작 개선 적용"
		if frontier.relay:return "기록보관소 · 회로 10 + 먼 폐허 회수 4"
		if frontier.cleared or frontier.upgraded:return "전력 복구 · 회로 6 · 운반 병목 조정"
		return "두 폐허 운영 · 현장 적체와 이동 거리 개선"
	return super.demo_next_goal()
func crafting_interval(robot:Dictionary) -> float:
	return super.crafting_interval(robot)*(0.75 if field.reward else 1.0)
func finish_frontier() -> void:
	field.reward=true
	super.finish_frontier()
	completion_dialog.dialog_text="AI: 유지보수 기록과 제작 회로를 복원했습니다.\n남자: 이건… 우리 제작소에서도 쓸 수 있겠네.\n\n두 폐허의 해체 → 운반 → 경로 개선 → 전력 복구 → 기록 회수 완료\n\n보상: 연구소 부품 제작 시간 25%% 단축\n현장 적체 시간 %.0f초 · 운송 %d회\n\n계속 운영을 누르면 회수 기록을 읽고, 01 연구소에서 개선된 제작소를 확인할 수 있습니다.\n테스트 배속 1/2/4/8 유지" % [field.blocked,frontier.shipments]
func show_record() -> void:
	if field.reward:record_dialog.popup_centered(Vector2i(550,360))
func update_ui() -> void:
	super.update_ui()
	if field_info==null:return
	ui_set(record_button,"visible",map_view==1 and field.reward)
	if map_view!=1:return
	frontier_robot.text="04 해체 / 05 운반기 · 보급 장비\n운반기: "+{"idle":"회수품 대기","to_source":"현장 적치장으로 이동","salvage":"적치 회로 상차","to_hub":"적재장에 회로 배송","support_pickup":"연구소 재료 수령","project_walk":"시설 복구 현장 이동","project_work":"시설 복구 작업"}.get(frontier.phase,"운영 중")
	var index:int=field.worksite
	var status:="이동 중" if field.worker.distance_to(SITES[index])>1 else "고갈 · 다음 폐허를 지정하세요" if field.remaining[index]<=0 else "적치장 가득 · 운반 필요" if field.buffers[index]>=(8 if frontier.upgraded else 4) else "자동 해체 중"
	field_info.text="해체: %s · %s\n가까운 폐허: 적치 %d · 잔여 %d\n먼 폐허: 적치 %d · 잔여 %d\n운반 중 %d · 도착한 회로 %d\n먼 폐허 배송 %d / 4 · 기록소 조건" % [SITE_NAMES[index],status,field.buffers[0],field.remaining[0],field.buffers[1],field.remaining[1],frontier.cargo,frontier.circuits,mini(4,int(field.delivered_sites[1]))]
	for i in range(2):
		field_work_buttons[i].text=("● " if field.worksite==i else "해체 → ")+("가까운 폐허" if i==0 else "먼 폐허")
	for i in range(3):field_priority_buttons[i].text=("● " if field.priority==i-1 else "")+"운반 "+["자동","가까운 곳","먼 곳"][i]
	frontier_goal.text=demo_next_goal()+"\n\n로봇: 해체 장소 / 운반 우선순위\n제작: 지름길 / 적재함 / 전력 / 기록소\n\n가까운 폐허는 안전한 짧은 운반, 먼 폐허는 빠른 해체와 긴 운반입니다.\n현장 적치가 가득 차면 해체가 멈춥니다.\n개선 둘 다 언제든 설치할 수 있습니다.\n\n기록소는 먼 장비 폐허에서 배송한 회로 4개도 필요합니다.\n기록소 복구 보상: 첫 거점 제작 시간 25% 단축과 회수 기록."
	if frontier.relay and field.delivered_sites[1]<4:
		frontier_projects[3].text+="\n먼 폐허 회로 배송 %d / 4 · 로봇에서 해체 배정" % field.delivered_sites[1]
	frontier_projects[1].text+="\n화물 2→4 · 현장 적치 4→8"
	frontier_ops.text="현장 진단\n해체 장소: %s\n적치 때문에 멈춘 시간 %.0f초\n운송 완료 %d회\n연구소 고철 %d / 부품 %d\n\n%s\n\n기록소 복구 후 연구소 제작 속도가 개선됩니다." % [SITE_NAMES[index],field.blocked,frontier.shipments,stored_scrap,stored_parts,"운반이 복구 작업 중이면 적치가 쌓입니다. 완료 후 자동 회수합니다." if frontier.charged else "적체가 많으면 적재함, 먼 폐허 왕복이 길면 지름길을 개선하세요."]

func _draw() -> void:
	super._draw()
	if map_view!=1 or font==null or colony_art.size()!=6:return
	draw_style_box(styled(Color("102a39"),Color("30586d"),5),Rect2(569,12,140,39))
	text_at(Vector2(579,37),"현장 2대" if show_field_carrier() else "현장 1대",17,Color("e3eef1"))
	paint_piece(7,SITES[0]+Vector2(0,-5),Vector2(92,65))
	paint_tag("가까운 자재 폐허","적치 %d / 잔여 %d" % [field.buffers[0],field.remaining[0]],Vector2(40,155),Color("e2c391"))
	# Cover the inherited static source label with its live buffer.
	draw_rect(Rect2(550,183,178,76),Color("0b202a"))
	text_at(Vector2(558,205),"먼 장비 폐허",14,Color("8adbd0"))
	text_at(Vector2(558,229),"적치 %d / 잔여 %d" % [field.buffers[1],field.remaining[1]],12)
	for i in range(2):
		for n in range(mini(int(field.buffers[i]),8)):
			art(2,SITES[i]+Vector2(-28+n%4*17,25+(n/4)*15),Vector2(16,18))
	if field_has_assignment():draw_arc(SITES[field.worksite]+Vector2(0,20),42,0,TAU,32,Color("edc585"),2)
	draw_rect(Rect2(510,385,138,42),Color("10252d"))
	text_at(Vector2(520,402),"기록보관소",12,Color("c7e4df"))
	text_at(Vector2(520,419),"기록 확보" if frontier.archive else "전력 연결" if frontier.relay else "전력 대기",10,Color("a5d8d4"))
	var texture:Texture2D=field_worker_texture()
	var size:=texture.get_size()
	size*=minf(65/size.x,60/size.y)
	draw_texture_rect(texture,Rect2(field.worker+Vector2(-size.x/2,12-size.y),size),false)
	text_at(field.worker+Vector2(-25,30),field_worker_label(),11,Color("f6c68d"))
	if field.worker.distance_to(SITES[field.worksite])<1:
		draw_rect(Rect2(field.worker+Vector2(-22,34),Vector2(44,4)),Color("12252a"))
		draw_rect(Rect2(field.worker+Vector2(-22,34),Vector2(44*minf(1,field.timer/(4.0 if field.worksite==0 else 3.0)),4)),Color("edc585"))
	if field.worker.distance_to(SITES[field.worksite])<1 and field.buffers[field.worksite]<(8 if frontier.upgraded else 4) and field.remaining[field.worksite]>0:paint_sparks(field.worker+Vector2(15,-12),3)
	draw_rect(Rect2(16,679,708,49),Color("081923"))
	text_at(Vector2(27,699),"폐허 클릭: 해체 배정 · 우클릭: 운반 우선 · 로봇에서 자동 복귀",13,Color("9ed4d5"))
	text_at(Vector2(27,721),clipped(message,680,11),11)
func _unhandled_input(event:InputEvent) -> void:
	if map_view==1 and event_key.is_empty() and not storage_layer.visible and not settings_dialog.visible and not completion_dialog.visible and not record_dialog.visible and event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		for i in range(2):
			if get_global_mouse_position().distance_to(SITES[i])<60:
				if event.button_index==MOUSE_BUTTON_RIGHT:set_priority(i)
				else:set_worksite(i)
				demo_tabs.current_tab=0
				get_viewport().set_input_as_handled()
				return
	super._unhandled_input(event)
func iteration_fields() -> Array[String]:
	var fields:=super.iteration_fields()
	fields.append("field")
	return fields
func valid_campaign(state:Dictionary) -> bool:
	if not super.valid_campaign(state) or not state.has("field") or not state.field is Dictionary:return false
	var f:Dictionary=state.field
	if not f.has_all(["worksite","priority","pickup","buffers","remaining","produced","worker","timer","blocked","moving","delivered","reward","delivered_sites","cargo_site"]):return false
	for key in ["worksite","priority","pickup","cargo_site"]:
		if not f[key] is int:return false
	if f.worksite not in [0,1] or f.pickup not in [0,1] or f.priority not in [-1,0,1]:return false
	if not f.buffers is Array or not f.remaining is Array or f.buffers.size()!=2 or f.remaining.size()!=2:return false
	for i in range(2):
		if not f.buffers[i] is int or not f.remaining[i] is int or not SaveData.number_between(f.buffers[i],0,8) or not SaveData.number_between(f.remaining[i],0,16 if i==0 else 40):return false
	if not f.produced is int or f.produced!=56-f.remaining[0]-f.remaining[1]:return false
	if f.produced!=f.buffers[0]+f.buffers[1]+state.frontier.total_circuits:return false
	if not SaveData.vector_valid(f.worker) or not Rect2(0,120,740,560).has_point(f.worker):return false
	for key in ["timer","blocked","moving"]:
		if not SaveData.number_between(f[key],0,10000000):return false
	if not f.delivered is int or not SaveData.number_between(f.delivered,0,56):return false
	if f.cargo_site not in [0,1] or not f.delivered_sites is Array or f.delivered_sites.size()!=2:return false
	for value in f.delivered_sites:
		if not value is int or not SaveData.number_between(value,0,56):return false
	if f.delivered_sites[0]+f.delivered_sites[1]!=state.frontier.total_circuits-state.frontier.cargo:return false
	for i in range(2):
		var extracted:int=(16 if i==0 else 40)-f.remaining[i]
		if extracted!=f.buffers[i]+f.delivered_sites[i]+(state.frontier.cargo if f.cargo_site==i else 0):return false
	if f.delivered!=f.delivered_sites[0]+f.delivered_sites[1]:return false
	if state.frontier.archive and f.delivered_sites[1]<4:return false
	if not f.reward is bool or f.reward and not state.frontier.archive:return false
	return true

func _ready() -> void:
	super._ready()
	if "--region02" in OS.get_cmdline_user_args():call_deferred("start_region_test")
func start_region_test() -> void:
	if load_campaign("res://region02_start.dat"):
		continue_demo()
		deploy_frontier()
		demo_tabs.current_tab=0
		update_ui()
	else:message="테스트 시작 자료를 불러오지 못했습니다. 새 게임으로 진행해 주세요."


func field_has_assignment() -> bool:
	return true

func can_field_worker_work() -> bool:
	return true
func can_field_carrier_work() -> bool:
	return true
func field_worker_texture() -> Texture2D:
	return polish_sprites[0]

func field_worker_label() -> String:
	return "04 해체"
