extends "res://expedition.gd"

var settlement:Dictionary={"camp":false,"carrier":false,"assigned":false,"read":false,"job":-1,"time":0.0,"stage":0,"history":[]}
var establish_button:Button
var assemble_button:Button
var apply_button:Button
var settlement_status:Label

func create_ui() -> void:
	super.create_ui()
	establish_button=action_button(plans,"회수 적재장 설치 지시 · 가져온 보급 키트 사용",start_setup.bind(0))
	assemble_button=action_button(plans,"현장 운반기 05 조립 지시 · 가져온 보급 키트 사용",start_setup.bind(1))
	apply_button=action_button(plans,"회수한 제작 설계 적용 지시 · 제작 시간 25% 단축",start_setup.bind(2))
	settlement_status=label(plans,"",15,Color("e5d5b3"))
	projects.move_child(record_button,0)
	for node in projects.get_children():
		if node is Button and node.text.begins_with("건설·제작에서 외곽"):node.text="현재 단계의 작업 메뉴로 →"
	for node in [establish_button,assemble_button,apply_button,settlement_status]:frontier_nodes.append(node)
	plans.move_child(establish_button,0)
	plans.move_child(assemble_button,1)
	plans.move_child(apply_button,2)
	plans.move_child(settlement_status,3)

func show_field_hub() -> bool:
	return settlement.camp
func show_field_carrier() -> bool:
	return settlement.carrier
func deploy_frontier() -> bool:
	if not super.deploy_frontier():return false
	frontier.phase="idle"
	log_event("외곽 진입 · 기록보관소 발견")
	message="기록보관소 외에는 운영 시설이 없습니다. 건설·제작에서 가져온 보급 키트로 회수 적재장 설치를 지시하세요."
	demo_tabs.current_tab=2
	update_ui()
	return true
func start_setup(index:int) -> bool:
	if not frontier.started or settlement.job>=0 or frontier.order>=0:return false
	if index==0 and settlement.camp:return false
	if index==1 and (not settlement.camp or settlement.carrier):return false
	if index==2 and (not frontier.archive or not settlement.read or field.reward):return false
	if index not in [0,1,2]:return false
	settlement.job=index
	settlement.time=[8.0,6.0,6.0][index]
	message=["적재장 설치 지시 접수. 04번이 보급 착륙 지점으로 이동합니다.","운반기 조립 지시 접수. 04번이 보급 키트를 조립합니다.","회수 설계 적용 지시 접수. 04번이 적재장에서 연구소 연결 장비를 조정합니다."][index]
	update_ui()
	return true
func set_worksite(index:int) -> void:
	if not settlement.carrier or settlement.job>=0:
		message="먼저 건설·제작에서 적재장과 현장 운반기를 준비하세요."
		return
	if index not in [0,1] or field.remaining[index]<=0:return
	if not settlement.assigned or field.worksite!=index:log_event("해체 배정 · "+SITE_NAMES[index])
	settlement.assigned=true
	super.set_worksite(index)
func set_priority(index:int) -> void:
	if not settlement.carrier:return
	super.set_priority(index)
func frontier_requirement(index:int) -> bool:
	if not settlement.carrier or not settlement.assigned or settlement.job>=0:return false
	return super.frontier_requirement(index)
func frontier_step(step:float) -> void:
	if settlement.job>=0:
		if field.worker.distance_to(HUB)>1:
			move_worker(HUB,step)
		else:
			settlement.time=maxf(0,settlement.time-step)
			if settlement.time<=0:
				var job:int=settlement.job
				settlement.job=-1
				if job==0:
					settlement.camp=true
					message="회수 적재장이 가동됩니다. 건설·제작에서 현장 운반기 조립을 지시하세요."
					log_event("회수 적재장 설치 완료")
				elif job==1:
					settlement.carrier=true
					frontier.pos=HUB+Vector2(80,0)
					message="운반기 05 조립 완료. 로봇에서 첫 회수지를 지정하면 해체·운반이 시작됩니다."
					log_event("운반기 05 조립 완료")
				else:
					field.reward=true
					log_event("회수 설계 연구소 적용 완료")
					completion_dialog.title="THE LAST HEIR · 두 거점 연결 완료"
					completion_dialog.dialog_text="거점 설치 → 로봇 조립 → 회수지 배정 → 동선 개선 → 전력 건설 → 기록 회수 → 기술 적용\n\n외곽에서 되찾은 제작 설계를 연구소에 적용했습니다.\n첫 거점의 부품 제작 시간이 25% 단축되었습니다.\n\n01 연구소에서 개선을 확인할 수 있습니다. 이번 데모를 완료했습니다."
					completion_dialog.popup_centered(Vector2i(570,350))
					manual_pause=true
				update_ui()
		return
	if not settlement.carrier or not settlement.assigned:return
	if frontier.order==2 and not frontier.relay:
		if Rect2(160,440,120,100).has_point(field.worker):
			move_worker(SITES[field.worksite],step)
			return
		reserve_power_site()
	var was_cleared:bool=frontier.cleared
	var was_upgraded:bool=frontier.upgraded
	var was_relay:bool=frontier.relay
	super.frontier_step(step)
	if frontier.cleared and not was_cleared:log_event("잔해 지름길 개방 완료")
	if frontier.upgraded and not was_upgraded:log_event("화물 적재함 확장 완료")
	if frontier.relay and not was_relay:
		log_event("전력 중계기 건설 완료")
		# A new facility becomes a real obstacle only after it has been constructed.
		rebuild_frontier()
func finish_frontier() -> void:
	# Archive restoration is a milestone; applying the recovered design is the final player action.
	field.reward=false
	log_event("기록보관소 복구 완료")
	completion_record["frontier_time"]=elapsed
	completion_record["circuits"]=frontier.total_circuits
	completion_dialog.title="기록보관소 복구 · 다음은 기록 해석"
	completion_dialog.dialog_text="AI: 보관된 유지보수 설계를 읽을 수 있습니다.\n남자: 돌아가서 쓸 수 있는지 살펴보자.\n\n다음 행동: 계속 운영 → 목표에서 회수 기록 읽기 → 건설·제작에서 설계 적용 지시.\n연구소 제작 개선은 설계를 적용한 뒤 활성화됩니다."
	completion_dialog.popup_centered(Vector2i(570,350))
	manual_pause=true
func show_record() -> void:
	if not frontier.archive:return
	settlement.read=true
	record_dialog.dialog_text="전시관의 오래된 장비도 아직 움직인다.\n새 모델이 들어온 뒤에도, 나는 이 회로를 버리지 못했다.\n— 이름이 지워진 정비 기록\n\n남자: …이 설계라면 우리 제작소에도 쓸 수 있겠어.\nAI: 적용 지시를 기다립니다.\n\n건설·제작 탭에서 ‘회수한 제작 설계 적용’을 지시하세요.\n적용하면 첫 거점의 부품 제작 시간이 25% 단축됩니다." if not field.reward else "회수한 유지보수 설계를 연구소에 적용했습니다.\n첫 거점의 부품 제작 시간이 25% 단축되었습니다.\n\n버려진 구형 장비의 기록이, 다음 작업을 이어갑니다."
	record_dialog.popup_centered(Vector2i(550,360))
	update_ui()
func stage_number() -> int:
	if field.reward:return 7
	if frontier.archive:return 6
	if frontier.relay:return 5
	if frontier.cleared or frontier.upgraded:return 4
	if settlement.assigned:return 3
	if settlement.carrier:return 2
	if settlement.camp:return 1
	return 0
func demo_next_goal() -> String:
	if map_view!=1:return super.demo_next_goal()
	return ["01 회수 적재장 설치 지시","02 현장 운반기 조립 지시","03 첫 회수지 직접 배정","04 운영 확인 후 지름길·적재함 개선","05 전력 중계기 새로 건설","06 먼 폐허 회수 → 기록소 복구","07 회수 기록 읽기 → 제작 설계 적용","완료 · 두 거점 연결"][stage_number()]
func show_next_action() -> void:
	if map_view!=1:
		super.show_next_action()
		return
	var stage:=stage_number()
	if stage==2:demo_tabs.current_tab=0
	elif stage==6 and not settlement.read:demo_tabs.current_tab=2
	else:demo_tabs.current_tab=1
func open_frontier_projects() -> void:
	show_next_action()
func update_ui() -> void:
	super.update_ui()
	if establish_button==null:return
	if map_view!=1:return
	var stage:=stage_number()
	ui_set(establish_button,"visible",not settlement.camp)
	ui_set(establish_button,"disabled",settlement.job>=0)
	ui_set(assemble_button,"visible",settlement.camp and not settlement.carrier)
	ui_set(assemble_button,"disabled",settlement.job>=0)
	ui_set(apply_button,"visible",frontier.archive and not field.reward)
	ui_set(apply_button,"disabled",not settlement.read or settlement.job>=0 or frontier.order>=0)
	settlement_status.text=""
	if settlement.job>=0:
		settlement_status.text="진행 중: "+["회수 적재장 설치","현장 운반기 조립","연구소 제작 설계 적용"][settlement.job]+(" · 보급 지점으로 이동 중" if field.worker.distance_to(HUB)>1 else " · 남은 %.1f초" % settlement.time)
	elif not settlement.camp:settlement_status.text="운영 시설이 없는 빈 부지입니다.\n01에서 가져온 키트 사용 · 추가 재료 소비 없음\n설치 지시 → 04번 현장 작업 → 적재장 등장"
	elif not settlement.carrier:settlement_status.text="적재장 설치 완료. 다음은 보급 상자의 운반기를 조립할 차례입니다."
	elif not settlement.assigned:settlement_status.text="운반기 조립 완료. 로봇 탭에서 첫 회수지를 직접 지정하세요."
	elif frontier.archive and not field.reward:settlement_status.text="목표에서 기록을 읽은 뒤 설계 적용을 지시하세요."
	for button in frontier_projects:ui_set(button,"visible",settlement.carrier and settlement.assigned)
	frontier_projects[2].text=frontier_projects[2].text.replace("복구","건설")
	ui_set(frontier_cancel,"visible",settlement.carrier and frontier.order>=0)
	ui_set(record_button,"visible",frontier.archive)
	record_button.text="회수 기록 읽기" if not settlement.read else "회수 기록 다시 읽기"
	for button in field_work_buttons:ui_set(button,"disabled",not settlement.carrier or settlement.job>=0)
	for button in field_priority_buttons:ui_set(button,"disabled",not settlement.carrier)
	if not settlement.assigned:
		for i in range(2):field_work_buttons[i].text="해체 배정 → "+("가까운 폐허" if i==0 else "먼 폐허")
		field_info.text="04번은 작업 지시를 기다립니다.\n"+("로봇에서 첫 회수지를 직접 지정하세요." if settlement.carrier else "건설·제작에서 회수 적재장 → 운반기 조립을 지시하세요.")
	ui_set(frontier_route,"visible",settlement.carrier)
	if not settlement.carrier:frontier_robot.text="04 해체 로봇 · 현장 준비 대기\n운반기는 아직 조립하지 않았습니다."
	frontier_goal.text="외곽 재건 계획\n\n"
	var names:=["회수 적재장 설치","현장 운반기 조립","첫 회수지 배정","운송 개선","전력 중계기 건설","기록보관소 복구","기록 해석·설계 적용"]
	for i in range(names.size()):frontier_goal.text+=("✓ " if i<stage else "▶ " if i==stage else "· ")+names[i]+"\n"
	frontier_goal.text+="\n현재: "+demo_next_goal()+"\n\n목표는 안내입니다. 실제 지시는 제작·로봇에서 실행합니다.\n시설은 지시와 현장 작업을 마쳐야 등장합니다.\n먼 장비 폐허에서 회로 4개 이상 배송해야 기록소를 복구할 수 있습니다."
	frontier_ops.text+="\n\n현장 작업 기록\n"+"\n".join(settlement.history)
	demo_progress.max_value=7
	demo_progress.value=stage
func _draw() -> void:
	super._draw()
	if map_view!=1 or font==null:return
	if not settlement.camp:
		draw_rect(Rect2(HUB+Vector2(-47,-30),Vector2(94,62)),Color(0.55,0.8,0.8,0.1))
		draw_rect(Rect2(HUB+Vector2(-47,-30),Vector2(94,62)),Color("7facb6"),false,1)
		text_at(HUB+Vector2(-46,-38),"회수 거점 후보지",12,Color("bcd6d8"))
		if settlement.job==0:paint_sparks(HUB+Vector2(30,0),3)
	if not frontier.relay:
		text_at(Vector2(160,485),"전력 설비 부지",12,Color("bcd6d8"))
		if frontier.order==2 and frontier.charged:
			draw_rect(Rect2(176,465,86,58),Color(0.7,0.75,0.4,0.16))
			paint_sparks(RELAY+Vector2(8,-12),3)
	if settlement.job>=0:
		draw_rect(Rect2(16,679,708,49),Color("081923"))
		text_at(Vector2(27,701),"진행 중 · "+["회수 적재장 설치","현장 운반기 조립","제작 설계 적용"][settlement.job],14,Color("e6c991"))
		text_at(Vector2(27,721),"로봇이 보급 지점에 도착하면 현장 작업을 진행합니다.",11)
func iteration_fields() -> Array[String]:
	var fields:=super.iteration_fields()
	fields.append("settlement")
	return fields
func valid_campaign(state:Dictionary) -> bool:
	if not super.valid_campaign(state) or not state.has("settlement") or not state.settlement is Dictionary:return false
	var s:Dictionary=state.settlement
	if not s.has_all(["camp","carrier","assigned","read","job","time","stage","history"]):return false
	for key in ["camp","carrier","assigned","read"]:
		if not s[key] is bool:return false
	if not s.job is int or s.job not in [-1,0,1,2] or not SaveData.number_between(s.time,0,8):return false
	if not s.history is Array or s.history.size()>12:return false
	for item in s.history:
		if not item is String or item.length()>100:return false
	if s.carrier and not s.camp or s.assigned and not s.carrier:return false
	if not state.frontier.started and (s.camp or s.carrier or s.assigned or s.job>=0):return false
	if not s.carrier and (state.frontier.total_circuits>0 or state.frontier.order>=0):return false
	if s.read and not state.frontier.archive or state.field.reward and (not s.read or not state.frontier.archive):return false
	if s.job>=0 and state.frontier.order>=0:return false
	if s.job==0 and s.camp or s.job==1 and (not s.camp or s.carrier) or s.job==2 and (not s.read or not state.frontier.archive or state.field.reward):return false
	return true

func field_has_assignment() -> bool:
	return settlement.assigned

func reserve_power_site() -> void:
	for x in range(4,7):
		for y in range(11,13):frontier_grid.set_point_solid(Vector2i(x,y),true)
	frontier_target=Vector2.INF
func rebuild_frontier() -> void:
	super.rebuild_frontier()
	if frontier.order==2 and not Rect2(160,440,120,100).has_point(field.worker):reserve_power_site()
func cancel_frontier() -> bool:
	var result:=super.cancel_frontier()
	if result:rebuild_frontier()
	return result

func _unhandled_input(event:InputEvent) -> void:
	if map_view==1 and not settlement.camp and event_key.is_empty() and not storage_layer.visible and not settings_dialog.visible and not completion_dialog.visible and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and get_global_mouse_position().distance_to(HUB)<75:
		demo_tabs.current_tab=1
		get_viewport().set_input_as_handled()
		return
	super._unhandled_input(event)

func log_event(text:String) -> void:
	settlement.history.append(text)
	while settlement.history.size()>12:settlement.history.pop_front()

func guide_destination() -> Array:
	if map_view!=1:return super.guide_destination()
	if stage_number()==2:return ["로봇",0]
	if stage_number()==6 and not settlement.read:return ["목표 · 회수 기록",2]
	return ["제작",1]
