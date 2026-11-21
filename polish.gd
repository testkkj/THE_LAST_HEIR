extends "res://clean_ui.gd"

var colony_art: Array[AtlasTexture]=[]
var support_total:=0
var support_info: Label

func _ready() -> void:
	var im:=Image.load_from_file("res://assets/colony_assets.png")
	var tex:=ImageTexture.create_from_image(im)
	var cut:=int(im.get_height()*0.464)
	for index in range(6):
		var row:=index/3
		var cuts: Array=[0.0,1.0/3.0,2.0/3.0,1.0] if row==0 else [0.0,0.326,0.692,1.0]
		var col:=index%3
		var origin:=Vector2i(int(im.get_width()*cuts[col]),0 if row==0 else cut)
		var size:=Vector2i(int(im.get_width()*cuts[col+1])-origin.x,cut if row==0 else im.get_height()-cut)
		var used:=im.get_region(Rect2i(origin,size)).get_used_rect()
		var sprite:=AtlasTexture.new()
		sprite.atlas=tex
		sprite.region=Rect2(origin+used.position,used.size)
		colony_art.append(sprite)
	super._ready()
	update_ui()

func create_ui() -> void:
	super.create_ui()
	support_info=label(ops,"",14,Color("8fd6d5"))
	robot_nodes.append(support_info)
	ops.move_child(support_info,roster_info.get_index()+1)
	ops.move_child(salvage_button,support_info.get_index()+1)

func expansion_step() -> String:
	if not built_sites.is_empty(): return "✓ 확장 시설 가동 중 · 생산 효과 적용됨"
	if aux_building>=0: return "3/3 시설 설치 중 · %.1f초\n설치가 끝나면 생산에 자동 적용됩니다." % maxf(0,aux_timer)
	if not completed_sites.is_empty(): return "3/3 부지 확보 완료\n건설·제작 탭 → 확장 시설 → 확보한 부지의 설치 버튼"
	if early_site>=0 or expansion_job>=0: return "2/3 폐허 정리 중\n현재 작업이 끝나면 현장으로 이동합니다. 정리 완료 뒤 시설을 설치하세요."
	return "1/3 정리할 폐허 선택\n로봇 탭의 자재/정비 폐허 중 하나를 지정하세요."

func goal_detail() -> String:
	if robots.size()>=2 and built_sites.is_empty() and not transmitter_restored:
		return expansion_step()+"\n\n자재: 운반 적재량 + 외곽 회수 지원\n정비: 원료 절약 + 제작 시간 단축"
	return super.goal_detail()

func update_ui() -> void:
	super.update_ui()
	if support_info==null or not clean_ready: return
	ui_set(expansion_info,"visible",robots.size()>=2)
	expansion_info.text=expansion_step()
	extension_heading.text="확장 시설\n"+expansion_step()
	for index in range(2):
		if built_sites.has(index): install_buttons[index].text="✓ 가동 중 · "+["자재 중계소","보조 제작대"][index]
		elif aux_building==index: install_buttons[index].text="설치 중 · %.1f초" % maxf(0,aux_timer)
		elif not completed_sites.has(index): install_buttons[index].text="잠김 · 로봇에서 "+EXPANSION_NAMES[index]+" 정리 필요"
		else: install_buttons[index].text="설치 · "+["자재 중계소","보조 제작대"][index]+"\n고철 8 + 부품 3 · 부족 %d / %d" % [maxi(0,8-stored_scrap),maxi(0,3-stored_parts)]
	if robots.size()>=3 and early_site<0:
		ui_set(human_button,"visible",false)
		human_info.text="남자: 연구실에서 거점 운영을 지켜봅니다."
	ui_set(support_info,"visible",built_sites.has(0))
	support_info.text="철거 로봇 외곽 회수 지원\n"+support_status()+"\n직접 회수한 고철 %d개" % support_total
	salvage_button.text="외곽 회수 지원 끄기" if salvage_enabled else "외곽 회수 지원 시작"
	ui_set(salvage_button,"disabled",not built_sites.has(0) or robots.size()<4 or supply_role)
	if robots.size()==4 and robots[3].carried>0:
		ui_set(conversion_button,"disabled",true)
		conversion_button.text="창고에 고철을 내려놓은 뒤 장비 전환 가능"

func process_demolition(robot: Dictionary,step:float) -> void:
	if supply_role:
		var enabled:=salvage_enabled
		salvage_enabled=false
		super.process_demolition(robot,step)
		salvage_enabled=enabled
		return
	if robot.carried>0:
		robot.state="to_warehouse"
		if approach(robot,warehouse_supply_port(),step):
			stored_scrap+=robot.carried
			robot.carried=0
			robot.state="idle"
		return
	if site_cleared and expansion_job<0 and built_sites.has(0) and salvage_enabled:
		robot.state="idle"
		if stored_scrap>=warehouse_target(): return
		if approach(robot,EXPANSION_PORTS[0],step):
			robot.state="demolishing"
			salvage_timer+=step
			if salvage_timer>=6:
				salvage_timer=0
				var count:=mini(4,warehouse_target()-stored_scrap)
				robot.carried=count
				total_mined+=count
				recovered_scrap+=count
				support_total+=count
		return
	super.process_demolition(robot,step)

func convert_role() -> void:
	if robots.size()==4 and robots[3].carried>0:
		message="운반 중인 고철을 창고에 내려놓으면 장비를 바꿀 수 있습니다."
		return
	super.convert_role()

func robot_reason(robot:Dictionary) -> String:
	if robot.role==3 and supply_role and (not supply_started or supply_complete): return "보급 적재장에서 대기 · 다음 파견 준비"
	if robot.role==3 and not supply_role and robot.carried>0: return "외곽에서 회수한 고철 %d개 → 창고" % robot.carried
	return super.robot_reason(robot)

func extra_facility_entities() -> Array[Dictionary]:
	var entities:=super.extra_facility_entities()
	entities.append({"kind":"ship_dock","depth":420})
	return entities

func art(index:int,contact:Vector2,maximum:Vector2,tint:Color=Color.WHITE) -> void:
	if colony_art.size()!=6: return
	var texture:=colony_art[index]
	var size:=texture.get_size()
	size*=minf(maximum.x/size.x,maximum.y/size.y)
	draw_texture_rect(texture,Rect2(contact-Vector2(size.x/2,size.y),size),false,tint)

func paint_extra_facility(kind:String) -> void:
	if kind!="ship_dock":
		super.paint_extra_facility(kind)
		return
	art(4,Vector2(660,400),Vector2(108,73))
	for index in range(delivery_count): art(3,Vector2(634+index*23,390),Vector2(24,26))
	draw_style_box(styled(Color("10252d"),Color("6a8178"),3),Rect2(450,331,125,25))
	text_at(Vector2(455,348),"보급 적재장 · %d/3" % delivery_count,12,Color("d8c69b"))

func paint_tag(title:String,detail:String,point:Vector2,color:Color) -> void:
	var index:=0 if title in ["폐설비 회수장","자원 창고"] else 1 if title in ["부품제작소","전력 중계기"] else 2 if title in ["외곽 적재장","전자 잔해","기록보관소"] else -1
	if index<0:
		super.paint_tag(title,detail,point,color)
		return
	draw_style_box(styled(Color("10252d"),color.darkened(0.4),4),Rect2(point,Vector2(138,42)))
	art(index,point+Vector2(18,35),Vector2(28,28))
	text_at(point+Vector2(36,17),title,12)
	text_at(point+Vector2(36,34),detail,10,color)

func paint_robot(robot:Dictionary) -> void:
	super.paint_robot(robot)
	if robot.role==3 and (robot.carried>0 or mission_phase=="outbound"):
		art(0 if robot.carried>0 else 3,robot.pos+Vector2(19,-18),Vector2(23,23))

func paint_hud() -> void:
	super.paint_hud()
	for index in range(2):
		var x:=267+index*151
		draw_style_box(styled(Color("102a39"),Color("30586d"),5),Rect2(x,12,140,39))
		art(index,Vector2(x+19,42),Vector2(25,25))
		text_at(Vector2(x+38,36),"고철" if index==0 else "부품",14,Color("b8d3d8"))
		text_at(Vector2(x+101,37),str(stored_scrap if index==0 else stored_parts),18)

func focus_recipe(index:int) -> void:
	super.focus_recipe(index)
	if index==7 and not completed_sites.is_empty():
		var scroll:=plans.get_parent() as ScrollContainer
		if scroll!=null: scroll.call_deferred("ensure_control_visible",install_buttons[completed_sites[0]])

func iteration_fields() -> Array[String]:
	var fields:=super.iteration_fields()
	fields.append("support_total")
	return fields

func valid_campaign(state:Dictionary) -> bool:
	return super.valid_campaign(state) and state.support_total>=0 and state.support_total<=state.recovered_scrap




func support_status() -> String:
	if robots.size()<4:return "철거 로봇 제작 후 지원 가능"
	if supply_role:return "보급 장비 사용 중 · 회수 지원 중단"
	if robots[3].carried>0:return "고철 %d개를 창고로 운반 중" % robots[3].carried
	if not salvage_enabled:return "회수 지시 꺼짐 · 아래 버튼으로 시작"
	if stored_scrap>=warehouse_target():return "창고 재고 충분 · 수요 대기"
	return "외곽 잔해 수거 → 직접 창고 운반"

