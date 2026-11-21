extends "res://development.gd"

const I_HUB:=Vector2(180,340)
const I_SOURCE:=Vector2(620,220)
const I_EXIT:=Vector2(60,620)
const CONTRACT_COSTS:=[Vector2i(8,2),Vector2i(4,6)]
const CONTRACT_NAMES:=["벌크 지원 · 합금판8 / 기판2","정밀 지원 · 합금판4 / 기판6"]
const CONTRACT_LOADS:=[Vector2i(2,1),Vector2i(1,2)]
const SORT_YIELDS:=[Vector2i(2,1),Vector2i(3,0),Vector2i(0,3)]
const SORT_NAMES:=["균형 분해 · 금속2/전자1","금속 회수 · 금속3/전자0","전자 회수 · 금속0/전자3"]
const POWER_NAMES:=["균형 · 압연1/기판1","압연 집중 · 압연2/기판0","기판 집중 · 압연0/기판2"]
var industry:Dictionary={"requested":false,"started":false,"installed":false,"active":false,"setup_time":5.0,"spent_ore":0,"spent_parts":0,"remaining":80,"collected":0,"mixed":0,"cargo":0,"pos":I_HUB,"phase":"to_source","timer":0.0,"mode":0,"power":0,"batches":[0,0,0],"metal":0,"electronic":0,"waste":0,"sort_timer":0.0,"plates":0,"boards":0,"total_plates":0,"total_boards":0,"press_reserved":0,"bench_reserved":0,"press_timer":0.0,"bench_timer":0.0,"contract":-1,"core_order":false,"core_charged":false,"core_time":0.0,"complete":false,"export_enabled":false,"export_phase":"idle","export_pos":Vector2(180,580),"export_plate":0,"export_board":0,"exported_plates":0,"exported_boards":0,"deliveries":0}
var industry_view:=false
var industrial_grid:AStarGrid2D
var industrial_path:=PackedVector2Array()
var industrial_target:=Vector2.INF
var industrial_index:=0
var industrial_route_shown:=false
var industrial_nodes:Array[Node]=[]
var industrial_button:Button
var industrial_dispatch:Button
var industrial_work:Button
var industrial_core:Button
var industrial_export:Button
var industrial_cancel:Button
var industrial_goal:Label
var industrial_status:Label
var industrial_stats:Label
var industrial_contracts:Array[Button]=[]
var industrial_modes:Array[Button]=[]
var industrial_power:Array[Button]=[]

func _ready() -> void:
 super._ready()
 rebuild_industrial_grid()
 if "--region03" in OS.get_cmdline_user_args():call_deferred("start_industrial_test")
func create_ui() -> void:
 super.create_ui()
 industrial_button=action_button(map_buttons[0].get_parent(),"03 산업",switch_industry)
 industrial_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 industrial_button.toggle_mode=true
 industrial_dispatch=action_button(ops,"03 산업 구역 파견 예약 · 고철16 + 부품8",request_industry)
 robot_nodes.append(industrial_dispatch)
 frontier_nodes.append(industrial_dispatch)
 ops.move_child(industrial_dispatch,0)
 industrial_status=label(ops,"",15,Color("c3dfd7"))
 industrial_nodes.append(industrial_status)
 industrial_work=action_button(ops,"07 회수·운반 가동",toggle_industrial_work)
 industrial_nodes.append(industrial_work)
 var route:=action_button(ops,"07 이동 경로 표시 / 숨기기",toggle_industrial_route)
 industrial_nodes.append(route)
 for index in range(2):
  var contract:=action_button(plans,"",choose_contract.bind(index))
  contract.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  industrial_contracts.append(contract)
  industrial_nodes.append(contract)
 industrial_core=action_button(plans,"운송 제어기 조립 예약 · 지원 규격을 선택하세요",queue_core)
 industrial_core.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 industrial_nodes.append(industrial_core)
 industrial_cancel=action_button(plans,"제어기 조립 취소 · 투입 제품 반환",cancel_core)
 industrial_nodes.append(industrial_cancel)
 var construction_info:=label(plans,"기본 라인은 연구소에서 보낸 고철16·부품8로 설치합니다.\n가공한 합금판과 기판으로 운송 제어기를 조립하면 연구소에 정기 지원을 보낼 수 있습니다.",15,Color("c3d5df"))
 industrial_nodes.append(construction_info)
 industrial_export=action_button(plans,"연구소 정기 지원 운송 가동",toggle_exports)
 industrial_nodes.append(industrial_export)
 industrial_goal=label(projects,"",16,Color("e5d0aa"))
 industrial_nodes.append(industrial_goal)
 var guide:=action_button(projects,"현재 작업 메뉴로 →",show_next_action)
 industrial_nodes.append(guide)
 for index in range(3):
  var button:=action_button(operating,"",choose_sorting.bind(index))
  industrial_modes.append(button)
  industrial_nodes.append(button)
 for index in range(3):
  var button:=action_button(operating,"",choose_industrial_power.bind(index))
  industrial_power.append(button)
  industrial_nodes.append(button)
 industrial_stats=label(operating,"",14,Color("c6dfd8"))
 industrial_nodes.append(industrial_stats)
func request_industry() -> bool:
 if not field.reward or industry.requested or industry.started:return false
 industry.requested=true
 message="산업 구역 파견 예약. 연구소 고철16·부품8이 준비되면 조립 키트를 보냅니다."
 update_ui()
 return true
func switch_industry() -> void:
 if not industry.started:return
 industry_view=true
 demo_tabs.current_tab=0
 update_ui()
 queue_redraw()
func switch_map(index:int) -> void:
 industry_view=false
 super.switch_map(index)
func toggle_industrial_work() -> void:
 if not industry.installed:return
 industry.active=not industry.active
 message="07 회수·운반 가동. 운영에서 분해 방향과 전력 배분을 정하세요." if industry.active else "추가 회수 정지. 운반 중인 화물은 배송합니다. 가공은 계속됩니다."
func toggle_industrial_route() -> void:
 industrial_route_shown=not industrial_route_shown
func choose_sorting(index:int) -> void:
 if index not in [0,1,2] or not industry.installed or index==industry.mode:return
 industry.sort_timer=0.0
 industry.mode=index
 message=SORT_NAMES[index]+" 선택. 다음 분해 묶음부터 적용됩니다."
func choose_industrial_power(index:int) -> void:
 if index not in [0,1,2] or not industry.installed:return
 industry.power=index
 message=POWER_NAMES[index]+" 선택. 전력이 없는 설비는 진행을 보존하고 쉽니다."
func queue_core() -> bool:
 if not industry.installed or industry.contract<0 or industry.core_order or industry.complete:return false
 industry.core_order=true
 message="운송 제어기 조립 예약. "+CONTRACT_NAMES[industry.contract]+" · 부족한 쪽의 분해·전력을 조정하세요."
 return true
func cancel_core() -> bool:
 if not industry.core_order:return false
 if industry.core_charged:
  industry.plates+=core_cost().x
  industry.boards+=core_cost().y
 industry.core_order=false
 industry.core_charged=false
 industry.core_time=0.0
 message="조립 예약 취소. 투입한 합금판과 기판을 반환했습니다."
 return true
func toggle_exports() -> void:
 if not industry.complete:return
 industry.export_enabled=not industry.export_enabled
 message="08 화물차가 남는 가공품을 연구소로 보냅니다. 합금판1→고철2, 기판1→표준부품1." if industry.export_enabled else "추가 지원 출발 정지. 이미 실은 화물은 배송합니다."
func parts_target() -> int:
 return maxi(super.parts_target(),10) if industry.requested and not industry.started else super.parts_target()
func warehouse_target() -> int:
 return maxi(super.warehouse_target(),22) if industry.requested and not industry.started else super.warehouse_target()
func scrap_reserve() -> int:
 return maxi(super.scrap_reserve(),16) if industry.requested and not industry.started else super.scrap_reserve()
func simulation_step(delta:float) -> void:
 var before:=elapsed
 var reward:bool=field.reward
 super.simulation_step(delta)
 var step:=elapsed-before
 if field.reward and not reward:
  completion_dialog.title="외곽 기술 확보 · 산업 구역 해금"
  completion_dialog.dialog_text="연구소에 회수 설계를 적용했습니다.\n\n다음: 로봇에서 03 산업 구역 파견을 예약하세요.\n혼합 회수품을 분해하고, 한정된 전력을 나눠 합금판과 회로기판을 생산합니다."
 if step>0:industry_step(step)
func industry_step(step:float) -> void:
 if industry.requested and not industry.started:
  if stored_scrap<16 or stored_parts<8:return
  stored_scrap-=16
  stored_parts-=8
  spent_scrap+=16
  spent_parts+=8
  industry.spent_ore=16
  industry.spent_parts=8
  industry.started=true
  industry_view=true
  demo_tabs.current_tab=0
  message="산업 구역 도착. 07번과 기본 분류·가공 라인을 설치합니다."
 if not industry.started:return
 if not industry.installed:
  industry.setup_time=maxf(0,industry.setup_time-step)
  if industry.setup_time<=0:
   industry.installed=true
   message="기본 라인 설치 완료. 로봇에서 07 회수·운반을 가동하세요."
  return
 process_industrial_carrier(step)
 var yields:Vector2i=SORT_YIELDS[industry.mode]
 if industry.mixed>=4 and industry.metal+yields.x<=16 and industry.electronic+yields.y<=16:
  industry.sort_timer+=step
  if industry.sort_timer>=3:
   industry.mixed-=4
   industry.metal+=yields.x
   industry.electronic+=yields.y
   industry.waste+=1
   industry.batches[industry.mode]+=1
   industry.sort_timer=0.0
 var power:Vector2i=industrial_energy()
 if power.x>0 and industry.press_reserved==0 and industry.metal>=2 and industry.plates<12:
  industry.metal-=2
  industry.press_reserved=2
  industry.press_timer=12.0
 if power.y>0 and industry.bench_reserved==0 and industry.electronic>=2 and industry.boards<12:
  industry.electronic-=2
  industry.bench_reserved=2
  industry.bench_timer=16.0
 if industry.press_reserved>0 and power.x>0:
  industry.press_timer=maxf(0,industry.press_timer-step*power.x)
  if industry.press_timer<=0:
   industry.press_reserved=0
   industry.plates+=1
   industry.total_plates+=1
 if industry.bench_reserved>0 and power.y>0:
  industry.bench_timer=maxf(0,industry.bench_timer-step*power.y)
  if industry.bench_timer<=0:
   industry.bench_reserved=0
   industry.boards+=1
   industry.total_boards+=1
 if industry.core_order:
  if not industry.core_charged and industry.plates>=core_cost().x and industry.boards>=core_cost().y:
   industry.plates-=core_cost().x
   industry.boards-=core_cost().y
   industry.core_charged=true
   industry.core_time=12.0
  if industry.core_charged:
   industry.core_time=maxf(0,industry.core_time-step)
   if industry.core_time<=0:
    industry.core_order=false
    industry.core_charged=false
    industry.complete=true
    message="운송 제어기 완성. 로봇에서 연구소 정기 지원 운송을 가동할 수 있습니다."
    completion_dialog.title="산업 제품 완성 · 첫 지원 운송 준비"
    completion_dialog.dialog_text="혼합 회수품 → 분해 방향 선택 → 전력 배분 → 합금판·회로기판 → 운송 제어기\n\n첫 산업 제품을 완성했습니다.\n계속 운영한 뒤 로봇에서 정기 지원 운송을 가동하면 남는 가공품을 연구소 보급에 사용할 수 있습니다."
    completion_dialog.popup_centered(Vector2i(580,350))
    manual_pause=true
 process_industrial_exports(step)
func process_industrial_carrier(step:float) -> void:
 if not industry.active and industry.cargo==0:return
 match String(industry.phase):
  "to_source":
   if industry.remaining<=0 or industry.mixed>=12:return
   if move_industrial(I_SOURCE,step):
    industry.phase="pickup"
    industry.timer=1.0
  "pickup":
   industry.timer=maxf(0,industry.timer-step)
   if industry.timer<=0:
    var count:=mini(4,int(industry.remaining))
    industry.remaining-=count
    industry.collected+=count
    industry.cargo=count
    industry.phase="to_hub"
  "to_hub":
   if move_industrial(I_HUB,step):
    industry.mixed+=industry.cargo
    industry.cargo=0
    industry.phase="to_source"
func process_industrial_exports(step:float) -> void:
 if industry.export_phase=="idle":
  if not industry.export_enabled or not industrial_export_allowed():return
  var load:Vector2i=CONTRACT_LOADS[industry.contract]
  var plate:int=mini(load.x,int(industry.plates)) if stored_scrap<warehouse_target() else 0
  var board:int=mini(load.y,int(industry.boards)) if stored_parts<parts_target() else 0
  if industry.deliveries==0:
   if industry.plates<load.x or industry.boards<load.y:return
   plate=load.x
   board=load.y
  var quota:Vector2i=industrial_export_quota(Vector2i(plate,board))
  plate=quota.x
  board=quota.y
  if not plate and not board:return
  industry.export_plate=int(plate)
  industry.export_board=int(board)
  industry.plates-=int(plate)
  industry.boards-=int(board)
  industry.export_phase="outbound"
 elif industry.export_phase=="outbound":
  if industrial_export_arrived(step):
   stored_scrap+=2*industry.export_plate
   stored_parts+=industry.export_board
   total_parts+=industry.export_board
   total_mined+=2*(industry.export_plate+industry.export_board)
   total_delivered+=2*(industry.export_plate+industry.export_board)
   industry.exported_plates+=industry.export_plate
   industry.exported_boards+=industry.export_board
   industry.export_plate=0
   industry.export_board=0
   industry.deliveries+=1
   industry.export_phase="return"
   message="산업 지원 도착: 합금판을 고철로, 기판을 연구소 표준부품으로 공급했습니다."
   if industry.deliveries==1:
    completion_dialog.title="본편 1단계 · 산업 지원 연결 완료"
    completion_dialog.dialog_text="회수품 분해와 생산 배분으로 만든 가공품이 연구소에 도착했습니다.\n\n첫 지원 물자가 도착해 연구소의 고철·표준부품 재고가 실제 증가했습니다.\n\n이후에는 연구소 재고가 부족할 때만 정기 지원을 출발합니다.\n세 구역을 오가며 운영할 수 있습니다."
    completion_dialog.popup_centered(Vector2i(580,350))
    manual_pause=true
 else:
  industry.export_pos=industry.export_pos.move_toward(Vector2(180,580),45*step)
  if industry.export_pos.distance_to(Vector2(180,580))<1:industry.export_phase="idle"
func rebuild_industrial_grid() -> void:
 industrial_grid=AStarGrid2D.new()
 industrial_grid.region=WALK_REGION
 industrial_grid.cell_size=Vector2(40,40)
 industrial_grid.offset=Vector2(20,20)
 industrial_grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER
 industrial_grid.update()
 for x in range(18):
  for y in range(3,17):
   var p:=cell_center(Vector2i(x,y))
   for rect in [Rect2(80,220,120,80),Rect2(300,200,120,80),Rect2(160,400,120,80),Rect2(460,400,120,80),Rect2(340,520,120,80),Rect2(540,120,120,60)]:
    if rect.has_point(p):industrial_grid.set_point_solid(Vector2i(x,y),true)
 industrial_target=Vector2.INF
func move_industrial(destination:Vector2,step:float) -> bool:
 if industry.pos.distance_to(destination)<1:
  industry.pos=destination
  return true
 if industrial_grid==null:rebuild_industrial_grid()
 if industrial_target!=destination or industrial_index>=industrial_path.size():
  industrial_path=world_path(industrial_grid,industry.pos,destination)
  industrial_target=destination
  industrial_index=0
 var budget:=160.0*step
 while budget>0 and industrial_index<industrial_path.size():
  var point:=industrial_path[industrial_index]
  var distance:float=industry.pos.distance_to(point)
  if distance<=budget:
   industry.pos=point
   budget-=distance
   industrial_index+=1
  else:
   industry.pos=industry.pos.move_toward(point,budget)
   budget=0
 return industry.pos.distance_to(destination)<1
func industrial_next() -> String:
 if not industry.installed:return "기본 분류·가공 라인 설치 중"
 if industry.contract<0:return "건설·제작 → 벌크/정밀 지원 규격 선택"
 if not industry.active and industry.collected==0:return "로봇 → 07 회수·운반 가동"
 if industry.complete:
  if industry.deliveries>0:return "산업 지원 연결 완료 · 기지 수요에 맞춰 운영"
  if industry.export_phase=="outbound":return "첫 지원 물자 연구소로 배송 중"
  if industry.export_enabled:return "첫 지원 합금판%d·기판%d 준비" % [CONTRACT_LOADS[industry.contract].x,CONTRACT_LOADS[industry.contract].y]
  return "로봇 → 정기 지원 운송 가동"
 if industry.core_charged:return "운송 제어기 조립 중"
 if industry.plates<core_cost().x or industry.boards<core_cost().y:return "합금판 %d/%d · 기판 %d/%d · 생산 조정" % [mini(core_cost().x,int(industry.plates)),core_cost().x,mini(core_cost().y,int(industry.boards)),core_cost().y]
 return "건설·제작 → 운송 제어기 조립 예약"
func industrial_diagnosis() -> String:
 var issues:Array[String]=[]
 if not industry.active:issues.append("07 추가 회수 정지")
 if industry.power==1 and industry.boards<core_cost().y:issues.append("기판 전력0 · 기판 부족: 전력 배분 변경")
 if industry.power==2 and industry.plates<core_cost().x:issues.append("압연 전력0 · 합금판 부족: 전력 배분 변경")
 if industry.mode==1 and industry.electronic<2 and industry.boards<core_cost().y:issues.append("금속만 분해 중 · 기판 원료 없음")
 if industry.mode==2 and industry.metal<2 and industry.plates<core_cost().x:issues.append("전자 원료만 분해 중 · 압연 원료 없음")
 if industry.metal>=15 or industry.electronic>=15:issues.append("원료 적치가 가득함 · 분해 방향/전력 조정")
 if industry.remaining==0:issues.append("혼합 회수품 회수 완료 · 비축 원료를 가공하세요")
 return "\n".join(issues) if not issues.is_empty() else "회수 → 분해 → 두 가공 설비가 연결되어 있습니다."
func update_ui() -> void:
 super.update_ui()
 if industrial_button==null:return
 map_buttons[0].text="01 연구소"
 map_buttons[1].text="02 외곽"
 industrial_button.text="03 산업" if industry.started else "03 산업·잠김"
 ui_set(industrial_button,"disabled",not industry.started)
 industrial_button.set_pressed_no_signal(industry_view)
 ui_set(industrial_dispatch,"visible",field.reward and not industry.started and not industry_view)
 ui_set(industrial_dispatch,"disabled",industry.requested)
 if industry.requested and not industry.started:industrial_dispatch.text="파견 물자 준비 중 · 고철%d/16 부품%d/8" % [mini(stored_scrap,16),mini(stored_parts,8)]
 for node in industrial_nodes:ui_set(node,"visible",industry_view and industry.started)
 if not industry_view:return
 for button in map_buttons:button.set_pressed_no_signal(false)
 for column in [ops,plans,projects,operating]:
  for node in column.get_children():ui_set(node,"visible",false)
 for node in industrial_nodes:ui_set(node,"visible",true)
 ui_set(industrial_work,"disabled",not industry.installed)
 industrial_work.text="07 추가 회수 정지" if industry.active else "07 회수·운반 가동"
 industrial_status.text="07 회수·운반 전용\n"+{"to_source":"혼합 폐설비로 이동 / 대기","pickup":"혼합 회수품 상차 중","to_hub":"회수품을 분류 라인으로 배송"}.get(industry.phase,"대기")+"\n화물 %d/4 · 미회수 %d\n설치 %.1f초\n\n%s" % [industry.cargo,industry.remaining,industry.setup_time,industrial_diagnosis()]
 ui_set(industrial_core,"disabled",not industry.installed or industry.contract<0 or industry.core_order or industry.complete)
 industrial_core.text="먼저 지원 규격을 선택하세요" if industry.contract<0 else "✓ 운송 제어기 완성" if industry.complete else "조립 중 %.1f초" % industry.core_time if industry.core_charged else "조립 예약됨 · 부족 합금판%d / 기판%d" % [maxi(0,core_cost().x-int(industry.plates)),maxi(0,core_cost().y-int(industry.boards))] if industry.core_order else "운송 제어기 조립 예약\n합금판%d + 기판%d · 조립12초" % [core_cost().x,core_cost().y]
 for index in range(2):
  industrial_contracts[index].text=("● " if industry.contract==index else "선택 → ")+CONTRACT_NAMES[index]+"\n운송당 합금판%d / 기판%d" % [CONTRACT_LOADS[index].x,CONTRACT_LOADS[index].y]
  ui_set(industrial_contracts[index],"disabled",not industry.installed or industry.core_order or industry.complete)
 ui_set(industrial_cancel,"visible",industry.core_order)
 ui_set(industrial_export,"visible",industry.complete)
 industrial_export.text="추가 지원 출발 정지" if industry.export_enabled else "연구소 정기 지원 운송 가동"
 industrial_goal.text="산업 구역의 목적\n회수품을 원하는 원료로 분해하고, 한정된 전력으로 필요한 제품을 생산합니다.\n\n1. 07 회수·운반 가동 (로봇)\n2. 분해 방향과 전력 배분 선택 (운영)\n3. 벌크8/2 또는 정밀4/6 규격 선택·조립 (제작)\n4. 선택한 규격의 첫 지원 물자 준비 (운영)\n5. 연구소 지원 운송 가동·도착 (로봇)\n\n현재: "+industrial_next()+"\n\n분해 묶음마다 회수품4개를 사용하고 재활용 불가 잔여물1개가 남습니다.\n전력 배분은2단위이며 전력0인 설비는 진행을 보존하고 쉽니다."
 for i in range(3):
  industrial_modes[i].text=("● " if industry.mode==i else "")+SORT_NAMES[i]
  ui_set(industrial_modes[i],"disabled",not industry.installed)
  industrial_power[i].text=("● " if industry.power==i else "")+POWER_NAMES[i]
  ui_set(industrial_power[i],"disabled",not industry.installed)
 industrial_stats.text="회수품%d · 금속%d · 전자 원료%d\n합금판%d · 기판%d\n압연: %.1f초 / 기판: %.1f초\n\n%s\n\n연구소 지원 %d회\n합금판%d → 고철%d\n기판%d → 표준부품%d\n연구소가 충분하면 추가 출발을 쉽니다." % [industry.mixed,industry.metal,industry.electronic,industry.plates,industry.boards,industry.press_timer,industry.bench_timer,industrial_diagnosis(),industry.deliveries,industry.exported_plates,industry.exported_plates*2,industry.exported_boards,industry.exported_boards]
 demo_info.text="경과 %02d:%02d · 03 산업 구역" % [int(elapsed)/60,int(elapsed)%60]
 demo_goal.text=industrial_next()
 next_action_button.text="안내 → "+guide_destination()[0]
 demo_progress.max_value=11
 demo_progress.value=10+int(industry.deliveries>0) if industry.complete else mini(core_cost().x,int(industry.plates))+mini(core_cost().y,int(industry.boards))
func demo_next_goal() -> String:
 if industry_view:return industrial_next()
 if field.reward and not industry.started:return "로봇 → 03 산업 구역 파견"
 return super.demo_next_goal()
func guide_destination() -> Array:
 if industry_view:
  if industry.contract<0:return ["제작 · 지원 규격",1]
  if not industry.active and industry.collected==0:return ["로봇",0]
  if industry.complete:
   if industry.export_enabled and industry.deliveries==0 and industry.export_phase=="idle":return ["운영 · 지원 물자 생산",3]
   return ["제작",1]
  if industry.plates>=core_cost().x and industry.boards>=core_cost().y:return ["제작",1]
  return ["운영 · 생산 배분",3]
 if field.reward and not industry.started:return ["로봇 · 산업 파견",0]
 return super.guide_destination()
func show_next_action() -> void:
 if industry_view:demo_tabs.current_tab=int(guide_destination()[1])
 elif field.reward and not industry.started:
  demo_tabs.current_tab=0
  (ops.get_parent() as ScrollContainer).call_deferred("ensure_control_visible",industrial_dispatch)
 else:super.show_next_action()
func load_campaign(path:String="user://automation.dat") -> bool:
 var ok:=super.load_campaign(path)
 if ok:rebuild_industrial_grid()
 return ok
func start_industrial_test() -> void:
 if load_campaign("res://region03_start.dat"):
  continue_demo()
  industry_view=true
  demo_tabs.current_tab=0
  update_ui()
 else:message="산업 구역 테스트 자료를 불러오지 못했습니다. 처음부터 진행해 주세요."
func iteration_fields() -> Array[String]:
 var fields:=super.iteration_fields()
 fields.append_array(["industry","industry_view"])
 return fields

func paint_product(index:int,point:Vector2,size:float=24) -> void:
 var rect:=Rect2(point-Vector2(size/2,size),Vector2(size,size*0.7))
 draw_style_box(styled(Color("ba8650") if index==0 else Color("287d72"),Color("edc18b") if index==0 else Color("81dcc9"),2),rect)
 if index==0:draw_line(rect.position+Vector2(4,5),rect.end-Vector2(4,5),Color("f2cf9b"),2)
 else:
  draw_rect(Rect2(rect.position+Vector2(6,4),Vector2(size-12,size*0.7-8)),Color("172e3a"))
func paint_industrial_entity(kind:String) -> void:
 match kind:
  "source":paint_piece(0,Vector2(620,195),Vector2(130,105))
  "warehouse":paint_piece(1,Vector2(140,300),Vector2(135,118))
  "sorter":paint_piece(2,Vector2(360,280),Vector2(135,105),Color("c5d9db"))
  "press":
   paint_piece(2,Vector2(220,480),Vector2(145,112),Color("e8c18d"))
   if industry.press_reserved>0 and industry.power!=2:paint_sparks(Vector2(225,430),3)
  "bench":
   paint_piece(2,Vector2(520,480),Vector2(145,112),Color("91ccd0"))
   if industry.bench_reserved>0 and industry.power!=1:paint_sparks(Vector2(525,430),3)
  "core":art(5,Vector2(400,600),Vector2(135,130),Color.WHITE if industry.complete else Color("849591"))
  "robot":
   var texture:Texture2D=worker_art[3]
   var size:=texture.get_size()
   size*=minf(64/size.x,60/size.y)
   draw_texture_rect(texture,Rect2(industry.pos+Vector2(-size.x/2,12-size.y),size),false)
   text_at(industry.pos+Vector2(-26,31),"07 회수",11,Color("b7dfe6"))
   if industry.cargo>0:
    art(3,industry.pos+Vector2(22,-14),Vector2(23,23))
    text_at(industry.pos+Vector2(20,5),str(industry.cargo),11)
func _draw() -> void:
 if not industry_view:
  super._draw()
  return
 if frontier_texture==null or font==null or worker_art.size()!=4:return
 draw_texture_rect(frontier_texture,Rect2(0,62,740,678),false,Color("c2cecf"))
 for pair in [[Vector2(180,340),Vector2(360,300)],[Vector2(360,300),Vector2(220,480)],[Vector2(360,300),Vector2(520,480)],[Vector2(220,480),Vector2(400,620)],[Vector2(520,480),Vector2(400,620)]]:
  draw_line(pair[0],pair[1],Color(0.4,0.8,0.8,0.32),4,true)
 var entities:Array[Dictionary]=[{"kind":"source","y":195.0},{"kind":"warehouse","y":300.0},{"kind":"sorter","y":280.0},{"kind":"press","y":480.0},{"kind":"bench","y":480.0},{"kind":"core","y":600.0},{"kind":"robot","y":float(industry.pos.y)+12}]
 entities.sort_custom(func(a:Dictionary,b:Dictionary):return a.y<b.y)
 for entity in entities:
  if entity.kind=="source" or industry.installed:paint_industrial_entity(entity.kind)
  else:
   var point:Vector2={"warehouse":Vector2(140,300),"sorter":Vector2(360,280),"press":Vector2(220,480),"bench":Vector2(520,480),"core":Vector2(400,600),"robot":I_HUB}[entity.kind]
   draw_rect(Rect2(point-Vector2(40,30),Vector2(80,40)),Color(0.6,0.8,0.8,0.15),false,1)
 if industry.installed:
  paint_tag("혼합 회수품","적재 %d / 현장 %d" % [industry.mixed,industry.remaining],Vector2(75,175),Color("cbdcbb"))
  paint_tag("분류·분해 라인","금속%d / 전자%d" % [industry.metal,industry.electronic],Vector2(300,160),Color("b4d9d6"))
  paint_tag("합금 압연기","합금판 %d" % industry.plates,Vector2(145,355),Color("e9c08c"))
  paint_tag("기판 조립기","회로기판 %d" % industry.boards,Vector2(455,355),Color("9ad8d1"))
  paint_tag("운송 제어기","완성 · 지원 운송 가능" if industry.complete else "조립 %.1f초" % industry.core_time if industry.core_charged else "지원 규격 선택" if industry.contract<0 else "합금판%d + 기판%d" % [core_cost().x,core_cost().y],Vector2(335,495),Color("c4d8a6"))
  paint_product(0,Vector2(265,485))
  paint_product(1,Vector2(565,485))
  for pos in [Vector2(190,487),Vector2(490,487)]:draw_rect(Rect2(pos,Vector2(62,5)),Color("112831"))
  if industry.press_reserved>0:draw_rect(Rect2(190,487,62*(1-industry.press_timer/12),5),Color("e0b16f"))
  if industry.bench_reserved>0:draw_rect(Rect2(490,487,62*(1-industry.bench_timer/16),5),Color("72d7c0"))
 if industry.complete:
  var texture:Texture2D=worker_art[3]
  var size:=texture.get_size()
  size*=minf(85/size.x,65/size.y)
  draw_texture_rect(texture,Rect2(industry.export_pos+Vector2(-size.x/2,12-size.y),size),false,Color("beddd4"))
  text_at(industry.export_pos+Vector2(-32,33),"08 지원 운송",11,Color("b4e2d1"))
  if industry.export_plate>0:paint_product(0,industry.export_pos+Vector2(20,-15),20)
  if industry.export_board>0:paint_product(1,industry.export_pos+Vector2(35,-10),20)
 if industrial_route_shown and industrial_path.size()>1:draw_polyline(industrial_path,Color(0.4,0.8,0.9,0.6),2)
 super.paint_hud()
 draw_rect(Rect2(16,77,364,66),Color("0b202a"))
 text_at(Vector2(27,97),"03 산업 구역 · 본편 1단계",12,Color("8ed4dd"))
 text_at(Vector2(27,123),clipped(industrial_next(),342,13),13,Color("e3ca92"))
 draw_rect(Rect2(390,77,334,66),Color("0b202a"))
 paint_product(0,Vector2(414,119))
 text_at(Vector2(435,103),"합금판 %d · 규격 미선택" % industry.plates if industry.contract<0 else "합금판 %d / %d" % [industry.plates,core_cost().x],14)
 paint_product(1,Vector2(414,142))
 text_at(Vector2(435,130),"회로기판 %d · 규격 미선택" % industry.boards if industry.contract<0 else "회로기판 %d / %d" % [industry.boards,core_cost().y],14)
 draw_rect(Rect2(16,679,708,49),Color("081923"))
 text_at(Vector2(27,699),"혼합 회수품 → 분해 방향 → 전력 배분 → 두 제품 → 연구소 지원",12,Color("a9d8d7"))
 text_at(Vector2(27,721),clipped(message,680,11),11)
func _unhandled_input(event:InputEvent) -> void:
 if not industry_view:
  super._unhandled_input(event)
  return
 if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and get_global_mouse_position().x<FIELD_W and event_key.is_empty() and not storage_layer.visible and not settings_dialog.visible and not completion_dialog.visible:
  var point:=get_global_mouse_position()
  if point.distance_to(industry.pos)<45 or point.distance_to(I_SOURCE)<65:demo_tabs.current_tab=0
  elif point.distance_to(Vector2(360,260))<90 or point.distance_to(Vector2(220,450))<90 or point.distance_to(Vector2(520,450))<90:demo_tabs.current_tab=3
  elif point.distance_to(Vector2(400,570))<90:demo_tabs.current_tab=1
  get_viewport().set_input_as_handled()
 elif event is InputEventKey:super._unhandled_input(event)
func valid_campaign(state:Dictionary) -> bool:
 if not super.valid_campaign(state) or not state.has("industry") or not state.industry is Dictionary or not state.has("industry_view") or not state.industry_view is bool:return false
 var i:Dictionary=state.industry
 if not i.has("contract") or not i.contract is int or i.contract not in [-1,0,1]:return false
 if not i.has_all(["requested","started","installed","active","setup_time","spent_ore","spent_parts","remaining","collected","mixed","cargo","pos","phase","timer","mode","power","batches","metal","electronic","waste","sort_timer","plates","boards","total_plates","total_boards","press_reserved","bench_reserved","press_timer","bench_timer","core_order","core_charged","core_time","complete","export_enabled","export_phase","export_pos","export_plate","export_board","exported_plates","exported_boards","deliveries"]):return false
 for key in ["requested","started","installed","active","core_order","core_charged","complete","export_enabled"]:
  if not i[key] is bool:return false
 for key in ["spent_ore","spent_parts","remaining","collected","mixed","cargo","mode","power","metal","electronic","waste","plates","boards","total_plates","total_boards","press_reserved","bench_reserved","export_plate","export_board","exported_plates","exported_boards","deliveries"]:
  if not i[key] is int or not SaveData.number_between(i[key],0,10000):return false
 if i.mode not in [0,1,2] or i.power not in [0,1,2] or i.cargo>4 or i.mixed>16 or i.metal>16 or i.electronic>16 or i.plates>20 or i.boards>18:return false
 if i.remaining+i.collected!=industrial_resource_total(state) or i.press_reserved not in [0,2] or i.bench_reserved not in [0,2] or i.export_plate not in [0,1,2] or i.export_board not in [0,1,2]:return false
 if not i.batches is Array or i.batches.size()!=3:return false
 for batch in i.batches:
  if not batch is int or not SaveData.number_between(batch,0,industrial_resource_total(state)/4):return false
 var b:int=i.batches[0]+i.batches[1]+i.batches[2]
 if i.collected!=i.cargo+i.mixed+b*4 or i.waste!=b:return false
 var generated_metal:int=2*i.batches[0]+3*i.batches[1]
 var generated_electronic:int=i.batches[0]+3*i.batches[2]
 if generated_metal!=i.metal+i.total_plates*2+i.press_reserved or generated_electronic!=i.electronic+i.total_boards*2+i.bench_reserved:return false
 var other:=industrial_other_products(state)
 var core:=int(i.complete or i.core_charged)
 if i.total_plates!=i.plates+core*(CONTRACT_COSTS[i.contract].x if i.contract>=0 else 0)+i.exported_plates+i.export_plate+other.x or i.total_boards!=i.boards+core*(CONTRACT_COSTS[i.contract].y if i.contract>=0 else 0)+i.exported_boards+i.export_board+other.y:return false
 if i.spent_ore!=16*int(i.started) or i.spent_parts!=8*int(i.started):return false
 if i.spent_ore+state.equipment.spent_ore+state.development.spent_ore>state.spent_scrap or i.spent_parts+state.equipment.spent_parts+state.development.spent_parts+state.frontier.base_parts>state.spent_parts:return false
 if (i.requested or i.started) and not state.field.reward or i.started and not i.requested or i.installed and not i.started or i.active and not i.installed or state.industry_view and not i.started:return false
 if not i.started and (i.collected>0 or i.complete or i.core_order or i.spent_parts>0):return false
 if (i.core_order or i.complete) and i.contract<0:return false
 if i.core_charged and not i.core_order or i.complete and i.core_order or i.export_enabled and not i.complete:return false
 if not i.complete and (i.export_phase!="idle" or i.exported_plates+i.exported_boards+i.export_plate+i.export_board>0):return false
 if i.phase not in ["to_source","pickup","to_hub"] or i.export_phase not in ["idle","outbound","return"]:return false
 for key in ["pos","export_pos"]:
  if not SaveData.vector_valid(i[key]) or not Rect2(0,120,740,560).has_point(i[key]):return false
 for pair in [["setup_time",5],["timer",1],["sort_timer",3],["press_timer",12],["bench_timer",16],["core_time",12]]:
  if not SaveData.number_between(i[pair[0]],0,pair[1]):return false
 if i.export_phase!="outbound" and i.export_plate+i.export_board>0:return false
 return true


func core_cost() -> Vector2i:
 return CONTRACT_COSTS[industry.contract] if industry.contract>=0 else Vector2i(6,4)
func choose_contract(index:int) -> bool:
 if index not in [0,1] or not industry.installed or industry.core_order or industry.complete:return false
 industry.contract=index
 message=CONTRACT_NAMES[index]+" 선택. 이 목표에 맞춰 분해 방향과 전력을 배분하세요."
 return true

func industrial_energy() -> Vector2i:
 return [Vector2i(1,1),Vector2i(2,0),Vector2i(0,2)][industry.power]
func industrial_export_allowed() -> bool:
 return true
func industrial_export_quota(load:Vector2i) -> Vector2i:
 return load
func industrial_export_arrived(step:float) -> bool:
 industry.export_pos=industry.export_pos.move_toward(I_EXIT,45*step)
 return industry.export_pos.distance_to(I_EXIT)<1

func industrial_resource_total(_state:Dictionary) -> int:
 return 80

func industrial_other_products(_state:Dictionary) -> Vector2i:
 return Vector2i.ZERO
