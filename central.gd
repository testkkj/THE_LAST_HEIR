extends "res://network.gd"

const C_COSTS:=[Vector2i(4,2),Vector2i(2,4),Vector2i(6,6)]
const C_NAMES:=["물류동","전력동","중앙 제어실"]
const C_TIMES:=[25.0,30.0,40.0]
const C_SERVICES:=[Vector2(200,320),Vector2(540,320),Vector2(380,560)]
const C_HOME:=Vector2(220,600)
var central:Dictionary={"requested":false,"started":false,"spent_ore":0,"spent_parts":0,"setup_time":8.0,"installed":false,"built":[false,false,false],"order":-1,"charged":false,"job_time":0.0,"spent_plates":0,"spent_boards":0,"plates":0,"boards":0,"shipped_plates":0,"shipped_boards":0,"cargo_plate":0,"cargo_board":0,"delivery_enabled":false,"phase":"idle","trip_time":0.0,"trip_total":0.0,"trips":0,"pos":C_HOME,"energy_policy":0,"charge":0.0,"energy_received":0.0,"energy_spent":0.0,"complete":false,"sequence":[]}
var central_defaults:Dictionary=central.duplicate(true)
var central_view:=false
var central_grid:AStarGrid2D
var central_path:=PackedVector2Array()
var central_target:=Vector2.INF
var central_path_index:=0
var central_nodes:Array[Node]=[]
var central_button:Button
var central_dispatch:Button
var central_orders:Array[Button]=[]
var central_cancel:Button
var central_delivery:Button
var central_status:Label
var central_goals:Label
var central_stats:Label
var central_energy_buttons:Array[Button]=[]
func _ready() -> void:
 super._ready()
 rebuild_central_grid()
 if "--central" in OS.get_cmdline_user_args():call_deferred("start_central_test")
func create_ui() -> void:
 super.create_ui()
 for node in journal.get_children():
  if node is Button and node.text.contains("001 진행 가져오기"):node.text="이전001·002 진행 가져오기 · 현재003 별도 백업"
 central_button=action_button(map_buttons[0].get_parent(),"04 중앙",switch_central)
 central_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 central_button.toggle_mode=true
 central_dispatch=action_button(plans,"중앙 진입 거점 설치 예약 · 고철16 / 부품8",request_central)
 central_nodes.append(central_dispatch)
 for idx in range(3):
  var button:=action_button(plans,"",queue_central.bind(idx))
  button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  central_orders.append(button)
  central_nodes.append(button)
 central_cancel=action_button(plans,"복구 예약 취소 · 투입 자재는 현장에 반환",cancel_central)
 central_nodes.append(central_cancel)
 var info:=label(plans,"물류동: 운송 적재2→4 / 편도24→16초.\n전력동: 산업 기본전력+1 / 후속 복구 속도1.5배.\n중앙 제어실: 두 시설 복구 뒤 가동.\n소요 자재는03 산업의 가공품이며10번이 실제 배송합니다.",14,Color("bcd8d5"))
 central_nodes.append(info)
 central_status=label(ops,"",15,Color("bfdcda"))
 central_nodes.append(central_status)
 central_delivery=action_button(ops,"10 중앙 자재 운송 가동",toggle_central_delivery)
 central_nodes.append(central_delivery)
 central_goals=label(projects,"",15,Color("e0d0ab"))
 central_nodes.append(central_goals)
 var guide:=action_button(projects,"현재 작업 메뉴로 →",show_next_action)
 central_nodes.append(guide)
 for idx in range(3):
  var button:=action_button(operating,"",choose_central_energy.bind(idx))
  button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  central_energy_buttons.append(button)
  central_nodes.append(button)
 var production:=action_button(operating,"03 산업 생산 조정으로 →",open_central_production)
 central_nodes.append(production)
 var power:=action_button(operating,"공급망 충전팩 운송으로 →",open_central_power)
 central_nodes.append(power)
 central_stats=label(operating,"",14,Color("bddcd9"))
 central_nodes.append(central_stats)
func request_central() -> bool:
 if not network.complete or central.requested:return false
 central.requested=true
 message="중앙 진입 거점 예약. 고철16·부품8 확보 뒤 설치8초."
 return true
func switch_central() -> void:
 if not network.complete:return
 central_view=true
 network_view=false
 industry_view=true
 demo_tabs.current_tab=1
 update_ui()
 queue_redraw()
func switch_network() -> void:
 central_view=false
 super.switch_network()
func switch_industry() -> void:
 central_view=false
 super.switch_industry()
func switch_map(index:int) -> void:
 central_view=false
 super.switch_map(index)
func queue_central(index:int) -> bool:
 if index not in [0,1,2] or not central.installed or central.order>=0 or central.built[index] or index==2 and not (central.built[0] and central.built[1]):return false
 central.order=index
 central.job_time=C_TIMES[index]
 central.charged=false
 message=C_NAMES[index]+" 복구 예약. 부족 자재는10 운송기가 산업 구역에서 가져옵니다."
 return true
func cancel_central() -> bool:
 if central.order<0:return false
 if central.charged:
  var cost:Vector2i=C_COSTS[central.order]
  central.plates+=cost.x
  central.boards+=cost.y
  central.spent_plates-=cost.x
  central.spent_boards-=cost.y
  var energy:float=10.0 if central.order==1 else 20.0 if central.order==2 else 0.0
  central.charge+=energy
  central.energy_spent-=energy
 central.order=-1
 central.charged=false
 central.job_time=0.0
 message="복구 취소. 투입 자재와 시운전 전력을 중앙 현장에 반환했습니다. 운송 중 자재도 현장까지 배송합니다."
 return true
func toggle_central_delivery() -> void:
 if central.installed:central.delivery_enabled=not central.delivery_enabled
func choose_central_energy(index:int) -> void:
 if index in [0,1,2]:central.energy_policy=index
func parts_target() -> int:
 return maxi(super.parts_target(),10) if central.requested and not central.started else super.parts_target()
func warehouse_target() -> int:
 return maxi(super.warehouse_target(),20) if central.requested and not central.started else super.warehouse_target()
func scrap_reserve() -> int:
 return maxi(super.scrap_reserve(),16) if central.requested and not central.started else super.scrap_reserve()
func industry_step(step:float) -> void:
 var enabled:bool=network.boost
 if central.built[1] and central.energy_policy==1 and central.charge<20 and not central.complete and not (central.order==2 and central.charged):network.boost=false
 super.industry_step(step)
 network.boost=enabled
 central_step(step)
func industrial_energy() -> Vector2i:
 var power:=super.industrial_energy()
 if central.built[1]:
  if industry.power==2:power.y+=1
  elif industry.power==0 and industry.plates>=12:power.y+=1
  else:power.x+=1
 return power
func industrial_resource_total(state:Dictionary) -> int:
 var c:Dictionary=state.get("central",{}) if state.get("central",{}) is Dictionary else {}
 return super.industrial_resource_total(state)+120*int(c.get("started",false)==true)
func industrial_other_products(state:Dictionary) -> Vector2i:
 var c:Dictionary=state.get("central",{}) if state.get("central",{}) is Dictionary else {}
 return Vector2i(c.get("shipped_plates",0),c.get("shipped_boards",0))
func industrial_export_quota(load:Vector2i) -> Vector2i:
 var quota:=super.industrial_export_quota(load)
 if not central.started or central.complete:return quota
 var future:=Vector2i.ZERO
 for index in range(3):
  if not central.built[index] and not (central.order==index and central.charged):future+=C_COSTS[index]
 future-=Vector2i(central.plates+central.cargo_plate,central.boards+central.cargo_board)
 return Vector2i(mini(quota.x,maxi(0,int(industry.plates)-maxi(0,future.x))),mini(quota.y,maxi(0,int(industry.boards)-maxi(0,future.y))))
func central_step(step:float) -> void:
 if not central.requested:return
 if not central.started:
  if stored_scrap<16 or stored_parts<8:return
  stored_scrap-=16
  stored_parts-=8
  spent_scrap+=16
  spent_parts+=8
  central.spent_ore=16
  central.spent_parts=8
  central.started=true
  industry.remaining+=120
  message="중앙 진입 확보. 연결된 집하장의 혼합 회수품120개에 접근합니다. 산업 구역에서 가공하세요."
 if not central.installed:
  central.setup_time=maxf(0,central.setup_time-step)
  if central.setup_time<=0:central.installed=true
  return
 process_central_transport(step)
 if central.built[1] and central.energy_policy!=2 and central.charge<20 and not central.complete and not (central.order==2 and central.charged):
  var reserve:=15.0 if central.energy_policy==0 else 0.0
  var flow:=minf(step,minf(20.0-central.charge,maxf(0,network.bank-reserve)))
  network.bank-=flow
  network.used+=flow
  central.energy_received+=flow
  central.charge+=flow
 if central.order<0:return
 var index:int=central.order
 if not move_central(C_SERVICES[index],step):return
 var cost:Vector2i=C_COSTS[index]
 var energy:float=10.0 if index==1 else 20.0 if index==2 else 0.0
 if not central.charged:
  if central.plates<cost.x or central.boards<cost.y:return
  if central.charge+network.bank<energy:return
  if index==2 and central.charge<20:return
  central.plates-=cost.x
  central.boards-=cost.y
  central.spent_plates+=cost.x
  central.spent_boards+=cost.y
  var local:=minf(central.charge,energy)
  central.charge-=local
  var received:=energy-local
  network.bank-=received
  network.used+=received
  central.energy_received+=received
  central.energy_spent+=energy
  central.charged=true
 central.job_time=maxf(0,central.job_time-step*(1.5 if central.built[1] else 1.0))
 if central.job_time<=0:
  central.built[index]=true
  central.sequence.append(index)
  central.order=-1
  central.charged=false
  message=C_NAMES[index]+" 복구 완료. "+["다음 출발부터 적재4·편도16초.","산업 기본전력+1·후속 복구1.5배. 운영에서 중앙 전력 충전을 선택하세요.","중앙 연구단지 제어 시스템 재가동."][index]
  if index==2:
   central.complete=true
   completion_dialog.title="본편 3단계 · 중앙 연구단지 재가동"
   completion_dialog.dialog_text="물류동과 전력동, 중앙 제어실을 복구했습니다.\n\n합금판·기판 생산 → 실제 자재 배송 → 전력 확보 → 연구단지 재가동\n\n복원 기록: 마지막 근무 일지의 작성자는 연구 책임자가 아니었습니다.\n남자: ‘이곳에서도, 나는 이름 없는 직원이었지.’\nAI: ‘지금 이 기록을 읽을 수 있는 것은 당신 덕분입니다.’\n\n이번 재건 구간 완료입니다. 남겨진 흔적 전체 퀘스트와 진엔딩은 후속 개발 범위입니다."
   completion_dialog.popup_centered(Vector2i(630,450))
   manual_pause=true
func process_central_transport(step:float) -> void:
 if central.phase=="idle":
  if not central.delivery_enabled or central.order<0 or central.charged:return
  var needed:Vector2i=C_COSTS[central.order]-Vector2i(central.plates,central.boards)
  var capacity:int=4 if central.built[0] else 2
  var cargo:=Vector2i.ZERO
  for slot in range(capacity):
   var plate:bool=needed.x-cargo.x>0 and industry.plates>cargo.x
   var board:bool=needed.y-cargo.y>0 and industry.boards>cargo.y
   if plate and (not board or needed.x-cargo.x>=needed.y-cargo.y):cargo.x+=1
   elif board:cargo.y+=1
   else:break
  if cargo==Vector2i.ZERO:return
  industry.plates-=cargo.x
  industry.boards-=cargo.y
  central.cargo_plate=cargo.x
  central.cargo_board=cargo.y
  central.shipped_plates+=cargo.x
  central.shipped_boards+=cargo.y
  central.phase="outbound"
  central.trip_total=16.0 if central.built[0] else 24.0
  central.trip_time=central.trip_total
 elif central.phase=="outbound":
  central.trip_time=maxf(0,central.trip_time-step)
  if central.trip_time<=0:
   central.plates+=central.cargo_plate
   central.boards+=central.cargo_board
   central.cargo_plate=0
   central.cargo_board=0
   central.trips+=1
   central.phase="return"
   central.trip_time=central.trip_total
 else:
  central.trip_time=maxf(0,central.trip_time-step)
  if central.trip_time<=0:central.phase="idle"
func rebuild_central_grid() -> void:
 central_grid=AStarGrid2D.new()
 central_grid.region=WALK_REGION
 central_grid.cell_size=Vector2(40,40)
 central_grid.offset=Vector2(20,20)
 central_grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER
 central_grid.update()
 for x in range(18):
  for y in range(3,17):
   for rect in [Rect2(120,160,160,120),Rect2(460,160,160,120),Rect2(300,380,160,140),Rect2(80,460,120,100)]:
    if rect.has_point(cell_center(Vector2i(x,y))):central_grid.set_point_solid(Vector2i(x,y),true)
 central_target=Vector2.INF
func move_central(target:Vector2,step:float) -> bool:
 if central_grid==null:rebuild_central_grid()
 if central.pos.distance_to(target)<1:return true
 if central_target!=target or central_path_index>=central_path.size():
  central_path=world_path(central_grid,central.pos,target)
  central_target=target
  central_path_index=0
 var budget:=95.0*step
 while budget>0 and central_path_index<central_path.size():
  var point:=central_path[central_path_index]
  var distance:float=central.pos.distance_to(point)
  if distance<=budget:
   central.pos=point
   budget-=distance
   central_path_index+=1
  else:
   central.pos=central.pos.move_toward(point,budget)
   budget=0
 return central.pos.distance_to(target)<1
func central_next() -> String:
 if not central.requested:return "건설·제작 → 중앙 진입 거점 설치 예약"
 if not central.installed:return "진입 물자 확보 / 거점 설치8초"
 if central.complete:return "중앙 연구단지 재가동 완료 · 계속 운영 가능"
 if central.order<0:return "건설·제작 → 물류동/전력동 복구 순서 선택" if not (central.built[0] and central.built[1]) else "건설·제작 → 중앙 제어실 복구 예약"
 if not central.delivery_enabled and not central.charged:return "로봇 → 10 자재 운송 가동"
 var cost:Vector2i=C_COSTS[central.order]
 if central.plates<cost.x or central.boards<cost.y:
  if not central.charged:return "%s 자재 확보 · 합금판%d/%d 기판%d/%d" % [C_NAMES[central.order],central.plates,cost.x,central.boards,cost.y]
 if central.order==1 and not central.charged and central.charge+network.bank<10:return "거점망 → 09 충전팩 가동 · 시운전 전력10 필요"
 if central.order==2 and not central.charged and central.charge<20:return "운영 → 중앙 충전 우선 · 전력20 확보"
 if central.charged:return "%s 복구 중 · %.1f초" % [C_NAMES[central.order],central_remaining_seconds()]
 return "복구 로봇 현장 이동 / 자재 상차·배송 중"
func guide_destination() -> Array:
 if central_view:
  if central.complete:return ["운영 · 재가동 결과",3]
  if not central.installed or central.order<0:return ["제작 · 복구 순서",1]
  if not central.delivery_enabled and not central.charged:return ["로봇 · 자재 운송",0]
  if central.order==1 and not central.charged and central.charge+network.bank<10:return ["공급망 · 충전팩 운송",0]
  if central.order==2 and not central.charged and central.charge<20:return ["운영 · 중앙 충전",3]
  return ["운영 · 생산·전력 확인",3]
 if network.complete and not central.complete:return ["04 중앙 · 연구단지 재건",1]
 return super.guide_destination()
func show_next_action() -> void:
 if central_view:
  if central.order==1 and not central.charged and central.charge+network.bank<10:open_central_power()
  else:demo_tabs.current_tab=int(guide_destination()[1])
 elif network.complete and not central.complete:switch_central()
 else:super.show_next_action()
func network_next() -> String:
 if network.complete and not central.complete:return "04 중앙 → 연구단지 복구 순서 선택"
 return super.network_next()
func update_ui() -> void:
 super.update_ui()
 if central_button==null:return
 map_buttons[0].text="01 기지"
 map_buttons[1].text="02 외곽"
 industrial_button.text="03 산업"
 network_button.text="공급망"
 ui_set(central_button,"disabled",not network.complete)
 central_button.set_pressed_no_signal(central_view)
 for node in central_nodes:ui_set(node,"visible",central_view)
 if not central_view:return
 for button in map_buttons:button.set_pressed_no_signal(false)
 industrial_button.set_pressed_no_signal(false)
 network_button.set_pressed_no_signal(false)
 for column in [ops,plans,projects,operating]:
  for node in column.get_children():ui_set(node,"visible",false)
 for node in central_nodes:ui_set(node,"visible",true)
 ui_set(central_dispatch,"disabled",central.requested)
 central_dispatch.text="✓ 진입 거점 설치 완료" if central.installed else "진입 거점 물자 확보 / 설치 %.1f초" % central.setup_time if central.requested else "중앙 진입 거점 설치 예약 · 고철16 / 부품8"
 for index in range(3):
  central_orders[index].text=("✓ " if central.built[index] else "예약 → ")+C_NAMES[index]+" 복구 · 합금판%d / 기판%d" % [C_COSTS[index].x,C_COSTS[index].y]
  ui_set(central_orders[index],"disabled",not central.installed or central.order>=0 or central.built[index] or index==2 and not (central.built[0] and central.built[1]))
 ui_set(central_cancel,"visible",central.order>=0)
 ui_set(central_delivery,"disabled",not central.installed)
 central_delivery.text="10 추가 자재 출발 정지" if central.delivery_enabled else "10 중앙 자재 운송 가동"
 central_status.text="10 중앙 자재 운송기\n상태: %s · 남은 %.1f초\n적재: 합금판%d / 기판%d\n현장 적치: 합금판%d / 기판%d\n\n복구 로봇: %s\n복구 속도 %.1f배 · 운송 적재%d\n시운전 전력 %.1f/20" % [{"idle":"대기","outbound":"산업→중앙 배송","return":"산업으로 복귀"}[central.phase],central.trip_time,central.cargo_plate,central.cargo_board,central.plates,central.boards,C_NAMES[central.order] if central.order>=0 else "작업 지시 대기",1.5 if central.built[1] else 1.0,4 if central.built[0] else 2,central.charge]
 central_goals.text="중앙 연구단지 재건\n\n물류동 먼저: 적재량과 배송 속도를 개선합니다.\n전력동 먼저: 산업 생산과 후속 복구를 가속합니다.\n두 시설이 복구되면 중앙 제어실을 선택합니다.\n\n물류동 %s / 전력동 %s / 제어실 %s\n\n현재: %s\n\n전력동 시운전10, 제어실 가동20 전력이 필요합니다. 충전팩은 기존 공급망에서 보내며, 운영에서 중앙 충전 우선을 선택할 수 있습니다." % ["완료" if central.built[0] else "미복구","완료" if central.built[1] else "미복구","완료" if central.built[2] else "미복구",central_next()]
 for index in range(3):
  central_energy_buttons[index].text=("● " if central.energy_policy==index else "")+["균형 충전 · 산업 전력15 비축 후 중앙 충전","중앙 충전 우선 · 충전 중 산업의 팩 추가전력 대기","중앙 추가 충전 정지 · 산업 전력 유지"][index]
  ui_set(central_energy_buttons[index],"disabled",not central.built[1])
 central_stats.text="중앙 시운전 전력 %.1f/20\n공급망 충전량 %.1f/60\n중앙 누적 수전 %.1f / 사용 %.1f\n\n누적 자재 배송 %d회\n합금판%d / 기판%d\n\n중앙 복구에 필요한 가공품은 연구소 출하보다 먼저 확보합니다.\n재료 부족은03 산업에서 분해 방향을 조정하세요.\n운송 출발을 정지해도 이미 실은 자재는 도착합니다." % [central.charge,network.bank,central.energy_received,central.energy_spent,central.trips,central.shipped_plates,central.shipped_boards]
 demo_goal.text=central_next()
 demo_info.text="04 중앙 연구단지 · 본편 개발3단계"
 next_action_button.text="안내 → "+guide_destination()[0]
 demo_progress.max_value=3
 demo_progress.value=int(central.built[0])+int(central.built[1])+int(central.built[2])
func _draw() -> void:
 if not central_view:
  super._draw()
  return
 super.paint_hud()
 if frontier_texture!=null:draw_texture_rect(frontier_texture,Rect2(0,62,740,678),false,Color("aab9be"))
 draw_rect(Rect2(15,77,710,69),Color("0a202b"))
 text_at(Vector2(28,103),"04 중앙 연구단지 · 복구 순서가 운영을 바꿉니다",18,Color("97d6d7"))
 text_at(Vector2(28,131),clipped(central_next(),680,13),13,Color("e2c692"))
 for pair in [[Vector2(60,620),C_HOME],[C_HOME,Vector2(220,360)],[Vector2(200,360),Vector2(540,360)],[Vector2(380,360),Vector2(500,360)],[Vector2(500,360),Vector2(500,600)],[Vector2(380,600),Vector2(500,600)]]:
  draw_line(pair[0],pair[1],Color("586b69"),12,true)
 paint_central_environment()
 for idx in range(3):
  var point:Vector2=[Vector2(200,280),Vector2(540,280),Vector2(380,520)][idx]
  var tint:=Color.WHITE if central.built[idx] else Color("727779")
  if idx==0:paint_piece(1,point,Vector2(160,125),tint)
  elif idx==1:
   var texture:Texture2D=facility_sprites[1 if central.built[1] else 0]
   var dimensions:=texture.get_size()
   dimensions*=minf(160.0/dimensions.x,125.0/dimensions.y)
   draw_texture_rect(texture,Rect2(point-Vector2(dimensions.x/2,dimensions.y),dimensions),false,tint)
  else:art(5,point,Vector2(170,145),tint)
  if not central.built[idx]:draw_line(point+Vector2(-60,-70),point+Vector2(60,-25),Color(0.9,0.5,0.25,0.55),4)
  paint_tag(C_NAMES[idx],"복구 완료" if central.built[idx] else "복구 %.1f초" % central_remaining_seconds() if central.order==idx and central.charged else "복구 예약됨" if central.order==idx else "판%d · 기판%d" % [C_COSTS[idx].x,C_COSTS[idx].y],Vector2(490,400) if idx==2 else Vector2(560,165) if idx==1 else Vector2(25,220),Color("a4d5c6") if central.built[idx] else Color("c2bbb0"))
 if central.installed:
  paint_piece(1,Vector2(145,560),Vector2(100,90),Color("abc0c2"))
  paint_tag("자재 적재장","판%d / 기판%d" % [central.plates,central.boards],Vector2(65,570),Color("c9d4b0"))
  var tex:Texture2D=polish_sprites[0] if not polish_sprites.is_empty() else worker_art[3]
  var size:=tex.get_size()
  size*=minf(58.0/size.x,65.0/size.y)
  draw_texture_rect(tex,Rect2(central.pos+Vector2(-size.x/2,12-size.y),size),false)
  text_at(central.pos+Vector2(-28,30),"11 복구",11)
  if central.phase!="idle":
   var t:float=1-central.trip_time/maxf(1,central.trip_total)
   var point:=Vector2(60,620).lerp(C_HOME,t if central.phase=="outbound" else 1-t)
   paint_network_vehicle(point,Color("d3c69c"))
   text_at(point+Vector2(-25,30),"10 자재" if central.phase=="outbound" else "10 복귀",11)
 draw_rect(Rect2(15,680,710,48),Color("0a202b"))
 text_at(Vector2(27,700),"산업 가공품 → 자재 배송 → 선택 복구 → 전력 확보 → 중앙 제어실",12,Color("bcd7d4"))
 text_at(Vector2(27,722),clipped(message,680,11),11)
func _unhandled_input(event:InputEvent) -> void:
 if not central_view:super._unhandled_input(event)
 elif event is InputEventKey:super._unhandled_input(event)
 elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and get_global_mouse_position().x<FIELD_W and not completion_dialog.visible and not storage_layer.visible and not settings_dialog.visible:
  var point:=get_global_mouse_position()
  for index in range(3):
   if point.distance_to([Vector2(200,270),Vector2(540,270),Vector2(380,480)][index])<90:demo_tabs.current_tab=1
func iteration_fields() -> Array[String]:
 var fields:=super.iteration_fields()
 fields.append_array(["central","central_view"])
 return fields
func load_campaign(path:String="user://automation.dat") -> bool:
 var ok:=super.load_campaign(path)
 if ok:rebuild_central_grid()
 return ok
func valid_campaign(state:Dictionary) -> bool:
 if not super.valid_campaign(state) or not state.has("central") or not state.central is Dictionary or not state.has("central_view") or not state.central_view is bool:return false
 var c:Dictionary=state.central
 if not c.has_all(central_defaults.keys()):return false
 for key in ["requested","started","installed","charged","delivery_enabled","complete"]:
  if not c[key] is bool:return false
 for key in ["spent_ore","spent_parts","spent_plates","spent_boards","plates","boards","shipped_plates","shipped_boards","cargo_plate","cargo_board","trips","energy_policy"]:
  if not c[key] is int or not SaveData.number_between(c[key],0,10000):return false
 if not c.order is int or c.order not in [-1,0,1,2] or c.energy_policy not in [0,1,2] or c.phase not in ["idle","outbound","return"]:return false
 if not c.built is Array or c.built.size()!=3 or not c.sequence is Array or c.sequence.size()>3:return false
 for value in c.built:
  if not value is bool:return false
 var built_plates:=0
 var built_boards:=0
 var built_energy:=0.0
 var visited:Array[int]=[]
 for index in c.sequence:
  if not index is int or index not in [0,1,2] or visited.has(index) or not c.built[index]:return false
  visited.append(index)
 for index in range(3):
  if c.built[index]:
   if not visited.has(index):return false
   built_plates+=C_COSTS[index].x
   built_boards+=C_COSTS[index].y
   built_energy+=10 if index==1 else 20 if index==2 else 0
 if c.built[2] and not (c.built[0] and c.built[1]) or c.order==2 and not (c.built[0] and c.built[1]):return false
 if c.order>=0 and c.built[c.order] or c.charged and c.order<0:return false
 if c.charged:
  built_plates+=C_COSTS[c.order].x
  built_boards+=C_COSTS[c.order].y
  built_energy+=10 if c.order==1 else 20 if c.order==2 else 0
 if c.spent_plates!=built_plates or c.spent_boards!=built_boards or absf(c.energy_spent-built_energy)>0.01:return false
 if c.shipped_plates!=c.plates+c.cargo_plate+c.spent_plates or c.shipped_boards!=c.boards+c.cargo_board+c.spent_boards:return false
 if c.cargo_plate+c.cargo_board>(4 if c.built[0] else 2) or c.phase!="outbound" and c.cargo_plate+c.cargo_board>0:return false
 for pair in [["setup_time",8],["job_time",40],["trip_time",24],["trip_total",24],["charge",30],["energy_received",100000],["energy_spent",100000]]:
  if not SaveData.number_between(c[pair[0]],0,pair[1]):return false
 if absf(c.energy_received-c.charge-c.energy_spent)>0.01 or c.energy_received>state.network.used+0.01:return false
 if c.spent_ore!=16*int(c.started) or c.spent_parts!=8*int(c.started):return false
 if c.requested and not state.network.complete or c.started and not c.requested or c.installed and not c.started:return false
 if (c.order>=0 or c.delivery_enabled or c.trips>0 or not c.sequence.is_empty()) and not c.installed:return false
 if c.complete!=c.built[2] or state.central_view and (not state.industry_view or state.network_view or not state.network.complete):return false
 if not SaveData.vector_valid(c.pos) or not Rect2(0,120,740,560).has_point(c.pos):return false
 if c.spent_ore+state.network.spent_ore+state.industry.spent_ore+state.equipment.spent_ore+state.development.spent_ore>state.spent_scrap:return false
 if c.spent_parts+state.network.spent_parts+state.industry.spent_parts+state.equipment.spent_parts+state.development.spent_parts+state.frontier.base_parts>state.spent_parts:return false
 return true
func start_central_test() -> void:
 if load_campaign("res://central_start.dat"):
  continue_demo()
  switch_central()
 else:message="중앙 테스트 상태를 불러오지 못했습니다. 거점망부터 진행하세요."
func import_previous_campaign(path:String="") -> bool:
 if path.is_empty():
  var candidates:Array[String]=[]
  for version in ["002","001"]:
   var folder:=OS.get_environment("APPDATA").path_join("TheLastHeir"+version)
   for name in ["automation_auto.dat","automation.dat","automation_auto.dat.bak","automation.dat.bak"]:
    var file:=folder.path_join(name)
    if FileAccess.file_exists(file):candidates.append(file)
  candidates.sort_custom(func(a:String,b:String):return FileAccess.get_modified_time(a)>FileAccess.get_modified_time(b))
  for file in candidates:
   if import_previous_campaign(file):return true
  message="이전 버전의 유효한 저장이 없습니다. 현재003 진행은 유지합니다."
  return false
 var state:=SaveData.read_file(path)
 if not state.has("industry") or state.has("central"):return false
 if not state.has("network"):
  state.network=network_defaults.duplicate(true)
  state.network_view=false
 state.central=central_defaults.duplicate(true)
 state.central_view=false
 if not valid_campaign(state):return false
 if not save_campaign("user://before_import_previous.dat"):return false
 if SaveData.write_file("user://imported_previous.dat",state)!=OK:return false
 if not super.load_campaign("user://imported_previous.dat"):return false
 rebuild_central_grid()
 message="이전 진행 가져오기 완료. 원본 유지, 기존003은 before_import_previous.dat에 백업. P로 재개하세요."
 return true

func open_central_production() -> void:
 switch_industry()
 demo_tabs.current_tab=3
func open_central_power() -> void:
 switch_network()
 demo_tabs.current_tab=0

func central_remaining_seconds() -> float:
 return central.job_time/(1.5 if central.built[1] else 1.0)

func paint_central_environment() -> void:
 pass
