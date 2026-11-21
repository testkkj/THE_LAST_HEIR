extends "res://polish.gd"

const HUB:=Vector2(140,340)
const SOURCE:=Vector2(620,300)
const GATE:=Vector2(300,340)
const RELAY:=Vector2(220,580)
const ARCHIVE:=Vector2(580,600)
const PROJECT_NAMES:=["잔해 지름길 개방","화물 적재함 확장","외곽 전력 중계기","기록보관소 복구"]
const PROJECT_COSTS:=[Vector3i(8,6,0),Vector3i(10,8,0),Vector3i(12,8,6),Vector3i(16,12,10)]
const PROJECT_SECONDS:=[8.0,6.0,12.0,18.0]
const F_KEYS:=["started","cleared","upgraded","relay","archive","circuits","total_circuits","used_circuits","pos","phase","timer","cargo","order","charged","base_parts","shipments"]
var frontier:Dictionary={"started":false,"cleared":false,"upgraded":false,"relay":false,"archive":false,"circuits":0,"total_circuits":0,"used_circuits":0,"pos":HUB,"phase":"idle","timer":0.0,"cargo":0,"order":-1,"charged":false,"base_parts":0,"shipments":0}
var map_view:=0
var frontier_grid:AStarGrid2D
var frontier_texture:Texture2D
var frontier_path:=PackedVector2Array()
var frontier_target:=Vector2.INF
var frontier_index:=0
var path_shown:=false
var map_buttons:Array[Button]=[]
var deploy_button:Button
var frontier_robot:Label
var frontier_projects:Array[Button]=[]
var frontier_goal:Label
var frontier_ops:Label
var frontier_cancel:Button
var frontier_route:Button
var frontier_nodes:Array[Node]=[]

func _ready() -> void:
	frontier_texture=ImageTexture.create_from_image(Image.load_from_file("res://assets/frontier_ground.png"))
	super._ready()
	rebuild_frontier()
	update_ui()

func create_ui() -> void:
	super.create_ui()
	var bar:=HBoxContainer.new()
	demo_tabs.get_parent().add_child(bar)
	demo_tabs.get_parent().move_child(bar,demo_tabs.get_index())
	for index in range(2):
		var button:=action_button(bar,"",switch_map.bind(index))
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.toggle_mode=true
		map_buttons.append(button)
	deploy_button=action_button(ops,"보급 로봇 04 → 외곽으로 파견",deploy_frontier)
	robot_nodes.append(deploy_button)
	frontier_robot=label(ops,"",15,Color("c6ded6"))
	frontier_nodes.append(frontier_robot)
	frontier_route=action_button(ops,"이동 경로 표시 / 숨기기",toggle_frontier_path)
	frontier_nodes.append(frontier_route)
	for index in range(4):
		var button:=action_button(plans,"",queue_frontier.bind(index))
		button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		frontier_projects.append(button)
		frontier_nodes.append(button)
	frontier_cancel=action_button(plans,"예약/작업 취소 · 사용 재료 반환",cancel_frontier)
	frontier_nodes.append(frontier_cancel)
	frontier_goal=label(projects,"",16,Color("e4d3ab"))
	frontier_nodes.append(frontier_goal)
	var guide:=action_button(projects,"건설·제작에서 외곽 복구 지시 →",open_frontier_projects)
	frontier_nodes.append(guide)
	frontier_ops=label(operating,"",15,Color("a5d6dd"))
	frontier_nodes.append(frontier_ops)
	for column in settings_dialog.get_children():
		if column is VBoxContainer:
			for node in column.get_children():
				if node is Label and node.text.contains("3상자"):
					node.text+="\n보급 완료 뒤 로봇 탭에서 외곽 파견. 구역 02의 운송 개선 → 전력 중계기 → 기록보관소 복구로 이어집니다."

func switch_map(index:int) -> void:
	if index not in [0,1] or index==1 and not frontier.started: return
	map_view=index
	update_ui()
	queue_redraw()
func open_frontier_projects() -> void:
	demo_tabs.current_tab=1
func toggle_frontier_path() -> void:
	path_shown=not path_shown
	queue_redraw()

func deploy_frontier() -> bool:
	if frontier.started or not supply_complete or not supply_role or robots.size()!=4 or robots[3].carried>0: return false
	frontier.started=true
	frontier.phase="to_source"
	frontier.pos=HUB
	free_play=true
	manual_pause=false
	completion_dialog.hide()
	map_view=1
	demo_tabs.current_tab=2
	message="보급 로봇 04를 외곽에 파견했습니다. 연구소는 계속 생산합니다. 먼저 지름길 또는 적재함 개선을 선택하세요."
	update_ui()
	return true

func process_demolition(robot:Dictionary,step:float) -> void:
	if frontier.started: return
	super.process_demolition(robot,step)
func convert_role() -> void:
	if frontier.started:
		message="04번 로봇은 외곽 파견 중입니다. 외곽 건설·제작 탭에서 철거 작업과 운송을 함께 맡습니다."
		return
	super.convert_role()

func rebuild_frontier() -> void:
	frontier_grid=AStarGrid2D.new()
	frontier_grid.region=WALK_REGION
	frontier_grid.cell_size=Vector2(40,40)
	frontier_grid.offset=Vector2(20,20)
	frontier_grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER
	frontier_grid.update()
	for y in range(3,14):
		if not frontier.cleared or y not in [8,9]: frontier_grid.set_point_solid(Vector2i(8,y),true)
	for cell in WALK_REGION.size.x:
		for y in range(3,17):
			var p:=cell_center(Vector2i(cell,y))
			if frontier.relay and Rect2(160,440,120,100).has_point(p) or Rect2(520,440,120,110).has_point(p):
				frontier_grid.set_point_solid(Vector2i(cell,y),true)
	frontier_path=PackedVector2Array()
	frontier_target=Vector2.INF

func move_frontier(target:Vector2,step:float) -> bool:
	if frontier.pos.distance_to(target)<1:
		frontier.pos=target
		return true
	if frontier_grid==null: rebuild_frontier()
	if frontier_target!=target or frontier_index>=frontier_path.size():
		frontier_path=world_path(frontier_grid,frontier.pos,target)
		frontier_target=target
		frontier_index=0
	if frontier_path.is_empty(): return false
	var distance:=120.0*step
	while distance>0 and frontier_index<frontier_path.size():
		var next:=frontier_path[frontier_index]
		var length:float=frontier.pos.distance_to(next)
		if length<=distance:
			frontier.pos=next
			distance-=length
			frontier_index+=1
		else:
			frontier.pos=frontier.pos.move_toward(next,distance)
			distance=0
	return frontier.pos.distance_to(target)<1

func frontier_done(index:int) -> bool:
	return bool(frontier[["cleared","upgraded","relay","archive"][index]])
func frontier_requirement(index:int) -> bool:
	if not frontier.started or frontier_done(index): return false
	if index<2: return frontier.relay or not frontier.cleared and not frontier.upgraded
	return frontier.cleared or frontier.upgraded if index==2 else frontier.relay
func queue_frontier(index:int) -> bool:
	if index not in [0,1,2,3] or frontier.order>=0 or not frontier_requirement(index): return false
	frontier.order=index
	message=PROJECT_NAMES[index]+" 예약. 연구소 재료와 외곽 회로가 준비되면 로봇이 작업합니다."
	update_ui()
	return true
func cancel_frontier() -> bool:
	if frontier.order<0: return false
	if frontier.charged:
		var cost:Vector3i=PROJECT_COSTS[frontier.order]
		stored_scrap+=cost.x
		spent_scrap-=cost.x
		stored_parts+=cost.y
		spent_parts-=cost.y
		frontier.base_parts-=cost.y
		frontier.circuits+=cost.z
		frontier.used_circuits-=cost.z
	frontier.order=-1
	frontier.charged=false
	frontier.timer=0.0
	frontier.phase="to_hub"
	frontier_target=Vector2.INF
	update_ui()
	return true

func simulation_step(delta:float) -> void:
	var before:=elapsed
	super.simulation_step(delta)
	var step:=elapsed-before
	if step>0 and frontier.started: frontier_step(step)

func frontier_step(step:float) -> void:
	if process_frontier_order(step):return
	process_frontier_transport(step)
func process_frontier_order(step:float) -> bool:
	if frontier.order>=0 and not frontier.charged:
		var cost:Vector3i=PROJECT_COSTS[frontier.order]
		if stored_scrap>=cost.x and stored_parts>=cost.y and frontier.circuits>=cost.z and frontier.cargo==0:
			if frontier.pos.distance_to(HUB)>1:
				frontier.phase="support_pickup"
				move_frontier(HUB,step)
				return true
			stored_scrap-=cost.x
			spent_scrap+=cost.x
			stored_parts-=cost.y
			spent_parts+=cost.y
			frontier.base_parts+=cost.y
			frontier.circuits-=cost.z
			frontier.used_circuits+=cost.z
			frontier.charged=true
			frontier.phase="project_walk"
			frontier.timer=PROJECT_SECONDS[frontier.order]
			frontier_target=Vector2.INF
	if frontier.phase=="project_walk":
		var target:Vector2=[GATE,HUB,RELAY,ARCHIVE][frontier.order]
		if move_frontier(target,step): frontier.phase="project_work"
		return true
	if frontier.phase=="project_work":
		frontier.timer=maxf(0,frontier.timer-step)
		if frontier.timer<=0:
			var index:int=frontier.order
			frontier[["cleared","upgraded","relay","archive"][index]]=true
			frontier.order=-1
			frontier.charged=false
			frontier.phase="to_source"
			message=PROJECT_NAMES[index]+" 완료."
			if index==0: rebuild_frontier()
			if index==3: finish_frontier()
		return true
	return false
func process_frontier_transport(step:float) -> void:
	match String(frontier.phase):
		"support_pickup":
			if move_frontier(HUB,step): frontier.phase="to_source"
		"idle":
			if frontier.circuits<24: frontier.phase="to_source"
		"to_source":
			if move_frontier(source_position(),step):
				frontier.phase="salvage"
				frontier.timer=5.0
		"salvage":
			frontier.timer=maxf(0,frontier.timer-step)
			if frontier.timer<=0:
				var count:=harvest_frontier()
				frontier.cargo=count
				frontier.total_circuits+=count
				frontier.phase="to_hub" if count>0 else "idle"
		"to_hub":
			if move_frontier(HUB,step):
				frontier.circuits+=frontier.cargo
				if frontier.cargo>0: frontier.shipments+=1
				frontier.cargo=0
				frontier.phase="idle" if frontier.circuits>=24 else "to_source"

func source_position() -> Vector2:
	return SOURCE
func harvest_frontier() -> int:
	return 4 if frontier.upgraded else 2

func parts_target() -> int:
	if frontier.started and frontier.order>=0 and not frontier.charged: return maxi(super.parts_target(),PROJECT_COSTS[frontier.order].y+2)
	return super.parts_target()
func warehouse_target() -> int:
	if frontier.started and frontier.order>=0 and not frontier.charged: return maxi(super.warehouse_target(),PROJECT_COSTS[frontier.order].x+6)
	return super.warehouse_target()
func scrap_reserve() -> int:
	if frontier.started and frontier.order>=0 and not frontier.charged: return PROJECT_COSTS[frontier.order].x
	return super.scrap_reserve()

func complete_mission() -> void:
	super.complete_mission()
	message="구역 01 보급 완료. 로봇에서 04번을 외곽으로 파견해 두 번째 지도를 시작하세요."
	completion_dialog.title="구역 01 · 외곽 진출 준비 완료"
	completion_dialog.dialog_text="보급 3상자를 적재했습니다.\n\n첫 거점은 계속 생산할 수 있습니다.\n로봇 탭에서 04번 보급 로봇을 외곽에 파견하세요.\n두 번째 지도에서 전력과 기록보관소를 복구합니다."
func finish_frontier() -> void:
	completion_record["frontier_time"]=elapsed
	completion_record["circuits"]=frontier.total_circuits
	completion_dialog.title="THE LAST HEIR · 두 거점 연결 완료"
	completion_dialog.dialog_text="AI: 기록보관소가 응답합니다.\n남자: 누가 남겼는지… 이제 살펴볼 수 있겠네.\n\n연구소 자동화 → 보급 → 외곽 운송 개선 → 전력 복구 → 기록 확보\n\n진행 %02d:%02d · 회로 수거 %d · 연구소 부품 사용 %d\n\n이번 두 지도 데모를 완료했습니다. 두 구역을 오가며 계속 운영할 수 있습니다.%s" % [int(elapsed)/60,int(elapsed)%60,frontier.total_circuits,frontier.base_parts,"\n테스트 배속 사용" if used_test_speed else ""]
	completion_dialog.popup_centered(Vector2i(590,390))
	manual_pause=true
	play_cue(2)

func guide_destination() -> Array:
	if map_view==1: return ["제작",1]
	if frontier.started: return ["02 외곽 기록소",4]
	if supply_complete and not frontier.started: return ["로봇",0]
	return super.guide_destination()
func show_next_action() -> void:
	if map_view==1:
		demo_tabs.current_tab=1
	elif frontier.started: switch_map(1)
	elif supply_complete and not frontier.started:
		demo_tabs.current_tab=0
		var target:Control=deploy_button if supply_role else conversion_button
		(ops.get_parent() as ScrollContainer).call_deferred("ensure_control_visible",target)
	else: super.show_next_action()
func demo_next_goal() -> String:
	if map_view==1:
		if frontier.archive: return "두 거점 연결 완료 · 기록 확보"
		if frontier.relay: return "기록보관소 복구 · 회로 10 + 연구소 재료"
		if frontier.cleared or frontier.upgraded: return "외곽 전력 중계기 복구 · 회로 6"
		return "운송 개선 선택 · 지름길 또는 적재함"
	if supply_complete and not frontier.started: return "구역 02 진출 · 로봇에서 외곽 파견"
	if frontier.started: return "두 거점 연결 완료 · 계속 운영 가능" if frontier.archive else "구역 02 기록소 복구 지원 중"
	return super.demo_next_goal()
func goal_detail() -> String:
	if frontier.started: return "연구소는 외곽에 고철·부품을 지원하며 계속 생산합니다.\n상단 02 외곽 기록소 버튼으로 파견 현장을 확인하세요."
	if supply_complete and not frontier.started: return "보급 준비 완료\n로봇 탭 → 보급 장비 확인 → 외곽 파견\n첫 거점은 생산을 유지하며 외곽에 재료를 지원합니다."
	return super.goal_detail()

func update_ui() -> void:
	super.update_ui()
	if map_buttons.is_empty() or not clean_ready: return
	for index in range(2): map_buttons[index].set_pressed_no_signal(map_view==index)
	map_buttons[0].text="01 연구소"+(" · 현재" if map_view==0 else "")
	map_buttons[1].text="02 외곽 기록소" if frontier.started else "02 외곽 · 파견 후 개방"
	ui_set(map_buttons[1],"disabled",not frontier.started)
	ui_set(deploy_button,"visible",map_view==0 and supply_complete)
	ui_set(deploy_button,"disabled",frontier.started or not supply_role or robots.size()!=4 or robots[3].carried>0)
	deploy_button.text="04번 로봇 외곽 파견 중" if frontier.started else "보급 로봇 04 → 외곽으로 파견"
	for node in frontier_nodes: ui_set(node,"visible",map_view==1)
	if frontier.started:
		roster_info.text=roster_info.text.replace("보급 로봇: 다음 폐허 지정 대기","보급 로봇: 구역 02 외곽 파견 중")
		ui_set(conversion_button,"disabled",true)
	if map_view==0: return
	for nodes in [robot_nodes,build_nodes,goal_nodes,operating_nodes]:
		for node in nodes: ui_set(node,"visible",false)
	var status:String={"idle":"회로 비축 충분 · 대기","to_source":"전자 잔해로 이동","salvage":"회로 모듈 수거 중","to_hub":"외곽 적재장으로 복귀","support_pickup":"연구소 지원 재료 수령하러 복귀","project_walk":"지원 재료를 싣고 복구 현장으로 이동","project_work":"현장 작업 중"}.get(frontier.phase,"대기")
	frontier_robot.text="파견 로봇 04 · 보급/철거 겸용\n"+status+"\n운반 중 회로 %d / 적재량 %d\n운송 완료 %d회" % [frontier.cargo,4 if frontier.upgraded else 2,frontier.shipments]
	frontier_ops.text="두 거점 연결\n연구소 고철 %d / 부품 %d\n외곽 비축 회로 %d\n운반 중 회로 %d\n연구소에서 사용한 부품 %d\n\n연구소 생산은 이 지도를 보는 동안에도 계속됩니다.\n현재 공급 우선순위: %s\n우선순위 변경은 연구소 → 운영에서 가능합니다." % [stored_scrap,stored_parts,frontier.circuits,frontier.cargo,frontier.base_parts,["자동 균형","창고 우선","제작소 우선"][power_mode]]
	frontier_goal.text=demo_next_goal()+"\n\n1. 지름길(왕복 거리 단축) 또는 적재함(2→4)\n2. 회로 6개로 전력 중계기 복구\n3. 회로 10개로 기록보관소 복구\n\n개선 하나를 마치면 전력 복구 전까지 다른 개선은 잠깁니다. 전력을 복구한 뒤 둘 다 적용할 수 있습니다."
	for index in range(4):
		var button:=frontier_projects[index]
		var cost:Vector3i=PROJECT_COSTS[index]
		button.text=("✓ " if frontier_done(index) else "")+PROJECT_NAMES[index]
		button.text+="\n고철 %d · 부품 %d · 회로 %d" % [cost.x,cost.y,cost.z]
		if frontier.order==index:
			button.text+="\n"+("작업 %.1f초" % frontier.timer if frontier.charged else "재료 대기 · 부족 %d / %d / %d" % [maxi(0,cost.x-stored_scrap),maxi(0,cost.y-stored_parts),maxi(0,cost.z-frontier.circuits)])
		elif not frontier_requirement(index) and not frontier_done(index): button.text+="\n선행 조건: "+("전력 복구 후 추가 개선 가능" if index<2 else "지름길 또는 적재함" if index==2 else "외곽 전력 중계기")
		ui_set(button,"disabled",frontier.order>=0 or not frontier_requirement(index))
	ui_set(frontier_cancel,"visible",frontier.order>=0)
	demo_progress.max_value=4
	demo_progress.value=int(frontier.cleared or frontier.upgraded)+int(frontier.relay)+int(frontier.archive)*2

func _draw() -> void:
	if map_view==0:
		super._draw()
		return
	if frontier_texture==null or colony_art.size()!=6 or font==null: return
	draw_texture_rect(frontier_texture,Rect2(0,62,740,678),false)
	for y in range(3,14):
		if frontier.cleared and y in [8,9]: continue
		paint_piece(7,cell_center(Vector2i(8,y))+Vector2(0,18),Vector2(54,48))
	if show_field_hub():art(4,HUB+Vector2(0,40),Vector2(150,105))
	paint_piece(7,SOURCE+Vector2(0,-15),Vector2(135,100))
	var generator_texture:=facility_sprites[1 if frontier.relay else 0]
	var generator_size:=generator_texture.get_size()
	generator_size*=minf(125/generator_size.x,105/generator_size.y)
	if frontier.relay:draw_texture_rect(generator_texture,Rect2(Vector2(220,540)-Vector2(generator_size.x/2,generator_size.y),generator_size),false)
	art(5,Vector2(580,550),Vector2(140,150),Color.WHITE if frontier.relay else Color("727e83"))
	if show_field_hub():paint_tag("외곽 적재장","회로 %d" % frontier.circuits,HUB+Vector2(-65,-90),Color("84d7d1"))
	paint_tag("전자 잔해","회로 모듈 수거",SOURCE+Vector2(-65,-115),Color("80d5cb"))
	if frontier.relay:paint_tag("전력 중계기","가동 중",Vector2(150,410),Color("dfc081"))
	paint_tag("기록보관소","기록 확보" if frontier.archive else "전력 연결" if frontier.relay else "전력 대기",Vector2(510,385),Color("a5d8d4"))
	text_at(Vector2(268,220),"잔해 장벽",13,Color("e6bd87"))
	if frontier.cleared: text_at(Vector2(282,320),"지름길 개방",13,Color("a9dfb2"))
	if path_shown and frontier_path.size()>1:
		draw_polyline(frontier_path,Color(0.5,0.85,1,0.55),2)
	if show_field_carrier():
		var robot_texture:Texture2D=field_carrier_texture()
		var size:=robot_texture.get_size()
		size*=minf(72/size.x,64/size.y)
		draw_texture_rect(robot_texture,Rect2(frontier.pos+Vector2(-size.x/2,13-size.y),size),false)
		text_at(frontier.pos+Vector2(-25,31),field_carrier_label(),11,Color("c6e1df"))
		if frontier.cargo>0:
			art(2,frontier.pos+Vector2(24,-18),Vector2(23,23))
			text_at(frontier.pos+Vector2(22,2),str(frontier.cargo),11)
		elif frontier.charged and frontier.phase=="project_walk": art(3,frontier.pos+Vector2(24,-18),Vector2(25,25))
		if frontier.phase in ["salvage","project_work"]: paint_sparks(frontier.pos+Vector2(14,-10),3)
	super.paint_hud()
	draw_rect(Rect2(16,77,364,66),Color("0b202a"))
	text_at(Vector2(27,96),"구역 02 · 외곽 기록소",12,Color("85cfe3"))
	text_at(Vector2(27,119),clipped(demo_next_goal(),342,14),14,Color("e5c88d"))
	draw_rect(Rect2(390,77,334,66),Color("0b202a"))
	art(2,Vector2(412,132),Vector2(28,28))
	text_at(Vector2(435,102),"연구소 지원 + 외곽 회로",12,Color("85cfe3"))
	text_at(Vector2(435,128),"비축 %d · 운반 %d" % [frontier.circuits,frontier.cargo],14)
	draw_rect(Rect2(16,679,708,49),Color("081923"))
	text_at(Vector2(27,699),"파견 → 운송 개선 → 전력 복구 → 기록 확보",13,Color("9ed4d5"))
	text_at(Vector2(27,721),clipped(message,680,11),11)

func robot_reason(robot:Dictionary) -> String:
	if frontier.started and robot.role==3: return "구역 02 외곽 기록소 파견 중"
	return super.robot_reason(robot)

func paint_robot(robot:Dictionary) -> void:
	if frontier.started and robot.role==3: return
	super.paint_robot(robot)

func iteration_fields() -> Array[String]:
	var fields:=super.iteration_fields()
	fields.append_array(["frontier","map_view"])
	return fields
func load_campaign(path:String="user://automation.dat") -> bool:
	var ok:=super.load_campaign(path)
	if ok: rebuild_frontier()
	return ok
func valid_campaign(state:Dictionary) -> bool:
	if not super.valid_campaign(state) or state.map_view not in [0,1]: return false
	var f:Dictionary=state.frontier
	if not f.has_all(F_KEYS): return false
	for key in ["started","cleared","upgraded","relay","archive","charged"]:
		if not f[key] is bool: return false
	for key in ["circuits","total_circuits","used_circuits","cargo","base_parts","shipments","order"]:
		if not f[key] is int or not SaveData.number_between(f[key],-1 if key=="order" else 0,1000000): return false
	if f.order not in [-1,0,1,2,3] or f.phase not in ["idle","to_source","salvage","to_hub","support_pickup","project_walk","project_work"]: return false
	if not SaveData.number_between(f.timer,0,30) or not SaveData.vector_valid(f.pos) or not Rect2(0,120,740,560).has_point(f.pos): return false
	if f.total_circuits!=f.circuits+f.cargo+f.used_circuits or f.cargo>(4 if f.upgraded else 2): return false
	if f.started and (not state.supply_complete or not state.supply_role or state.robots.size()!=4) or state.map_view==1 and not f.started: return false
	if not f.started and (f.total_circuits>0 or f.order>=0 or f.cleared or f.upgraded or f.relay or f.archive): return false
	if f.relay and not (f.cleared or f.upgraded) or f.archive and not f.relay: return false
	if not valid_frontier_operator(state):return false
	if f.order>=0 and f[["cleared","upgraded","relay","archive"][f.order]]: return false
	if f.order==3 and not f.relay or f.order==2 and not (f.cleared or f.upgraded): return false
	if f.base_parts>state.spent_parts or f.used_circuits>f.total_circuits: return false
	var expected_parts:=int(f.cleared)*6+int(f.upgraded)*8+int(f.relay)*8+int(f.archive)*12
	var expected_circuits:=int(f.relay)*6+int(f.archive)*10
	if f.charged:
		expected_parts+=PROJECT_COSTS[f.order].y
		expected_circuits+=PROJECT_COSTS[f.order].z
	if f.base_parts!=expected_parts or f.used_circuits!=expected_circuits: return false
	return true


func _unhandled_input(event:InputEvent) -> void:
	if map_view==1 and event_key.is_empty() and not storage_layer.visible and not settings_dialog.visible and not completion_dialog.visible and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var point:=get_global_mouse_position()
		if point.x<FIELD_W:
			if point.distance_to(frontier.pos)<45 or point.distance_to(HUB)<70:
				demo_tabs.current_tab=0
				path_shown=not path_shown
			elif point.distance_to(Vector2(580,510))<80 or point.distance_to(Vector2(220,500))<80:
				demo_tabs.current_tab=1
			get_viewport().set_input_as_handled()
			return
	super._unhandled_input(event)

func show_field_hub() -> bool:
	return true
func show_field_carrier() -> bool:
	return true

func field_carrier_texture() -> Texture2D:
	return worker_art[3]

func field_carrier_label() -> String:
	return "05 운반"

func valid_frontier_operator(state:Dictionary) -> bool:
	var f:Dictionary=state.frontier
	return not (f.charged and f.order<0) and f.charged==(f.phase in ["project_walk","project_work"])
