extends "res://journey.gd"
const F_COSTS:=[Vector2i(6,2),Vector2i(4,6)]
const F_NAMES:=["자율 전력망","자율 제어망"]
var finale:Dictionary={"requested":false,"started":false,"spent_ore":0,"spent_parts":0,"built":[false,false],"sequence":[],"order":-1,"charged":false,"work_time":0.0,"plates":0,"boards":0,"shipped_plates":0,"shipped_boards":0,"spent_plates":0,"spent_boards":0,"cargo_plate":0,"cargo_board":0,"phase":"idle","trip_time":0.0,"charge":0.0,"energy_received":0.0,"energy_spent":0.0,"priority":0,"transport":true,"ready":false}
var finale_defaults:Dictionary=finale.duplicate(true)
var finale_request:Button
var finale_projects:Array[Button]=[]
var finale_cancel:Button
var finale_status:Label
var finale_transport:Button
func create_ui() -> void:
 super.create_ui()
 finale_request=action_button(plans,"최종 재건 착수 · 고철12 / 부품6",request_finale)
 plans.move_child(finale_request,0)
 journey_nodes.append(finale_request)
 for index in range(2):
  var button:=action_button(plans,"",queue_finale.bind(index))
  button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  plans.move_child(button,index+1)
  finale_projects.append(button)
  journey_nodes.append(button)
 finale_cancel=action_button(plans,"최종 복구 취소 · 투입 자재와 전력 반환",cancel_finale)
 plans.move_child(finale_cancel,3)
 journey_nodes.append(finale_cancel)
 finale_status=label(ops,"",15,Color("d0dbd1"))
 ops.move_child(finale_status,0)
 journey_nodes.append(finale_status)
 finale_transport=action_button(ops,"10 최종 자재 운송 중단 / 재개",toggle_finale_transport)
 journey_nodes.append(finale_transport)
 for index in range(2):
  var button:=action_button(operating,["합금판 우선 상차","기판 우선 상차"][index],choose_finale_priority.bind(index))
  journey_nodes.append(button)
 for index in range(2):
  var button:=action_button(operating,["산업 생산 우선 · 팩 추가전력 사용","재건 전력 비축 · 팩 추가전력 대기"][index],choose_finale_energy.bind(index))
  journey_nodes.append(button)
func request_finale() -> bool:
 if memory.stage<3 or finale.requested:return false
 finale.requested=true
 message="최종 재건 착수 예약. 고철12·부품6으로 외곽 회수 구간을 연결합니다."
 return true
func queue_finale(index:int) -> bool:
 if index not in [0,1] or not finale.started or finale.order>=0 or finale.built[index] or journey.care_requested:return false
 finale.order=index
 finale.work_time=30.0 if index==0 else 36.0
 message=F_NAMES[index]+" 복구 지시. 산업 가공품을10번이 중앙으로 운반합니다."
 return true
func cancel_finale() -> bool:
 if finale.order<0:return false
 if finale.charged:
  var cost:Vector2i=F_COSTS[finale.order]
  finale.plates+=cost.x
  finale.boards+=cost.y
  finale.spent_plates-=cost.x
  finale.spent_boards-=cost.y
  finale.charge+=15
  finale.energy_spent-=15
 finale.order=-1
 finale.charged=false
 finale.work_time=0.0
 message="최종 복구 취소. 투입 자재와 전력은 현장에 반환하며 운송 중 자재도 배송합니다."
 return true
func toggle_finale_transport() -> void:
 finale.transport=not finale.transport
func choose_finale_priority(index:int) -> void:
 if index in [0,1]:finale.priority=index
func choose_finale_energy(index:int) -> void:
 if index in [0,1]:network.boost=index==0
func toggle_journey_care() -> bool:
 if finale.order>=0:
  message="11번이 최종 복구 중입니다. 작업 완료 또는 취소 후 귀환 설비를 정비하세요."
  return false
 return super.toggle_journey_care()
func parts_target() -> int:
 return maxi(super.parts_target(),8) if finale.requested and not finale.started else super.parts_target()
func warehouse_target() -> int:
 return maxi(super.warehouse_target(),16) if finale.requested and not finale.started else super.warehouse_target()
func scrap_reserve() -> int:
 return maxi(super.scrap_reserve(),12) if finale.requested and not finale.started else super.scrap_reserve()
func industrial_resource_total(state:Dictionary) -> int:
 var f:Dictionary=state.get("finale",{}) if state.get("finale",{}) is Dictionary else {}
 return super.industrial_resource_total(state)+80*int(f.get("started",false)==true)
func industrial_other_products(state:Dictionary) -> Vector2i:
 var f:Dictionary=state.get("finale",{}) if state.get("finale",{}) is Dictionary else {}
 return super.industrial_other_products(state)+Vector2i(f.get("shipped_plates",0),f.get("shipped_boards",0))
func industrial_export_quota(load:Vector2i) -> Vector2i:
 var quota:=super.industrial_export_quota(load)
 if not finale.started or finale.ready:return quota
 var future:=Vector2i.ZERO
 for index in range(2):
  if not finale.built[index] and not (finale.order==index and finale.charged):future+=F_COSTS[index]
 future-=Vector2i(finale.plates+finale.cargo_plate,finale.boards+finale.cargo_board)
 return Vector2i(mini(quota.x,maxi(0,int(industry.plates)-maxi(0,future.x))),mini(quota.y,maxi(0,int(industry.boards)-maxi(0,future.y))))
func industry_step(step:float) -> void:
 super.industry_step(step)
 if not finale.requested:return
 if not finale.started:
  if stored_scrap<12 or stored_parts<6:return
  stored_scrap-=12
  stored_parts-=6
  spent_scrap+=12
  spent_parts+=6
  finale.spent_ore=12
  finale.spent_parts=6
  finale.started=true
  industry.remaining+=80
  message="외곽 회수품80개 접근 확보. 건설·제작에서 두 자율망의 복구 순서를 선택하세요."
 process_finale_transport(step)
 if finale.order<0:return
 var index:int=finale.order
 if not move_central(C_SERVICES[index],step):return
 if not finale.charged:
  var cost:Vector2i=F_COSTS[index]
  if finale.plates<cost.x or finale.boards<cost.y or finale.charge+network.bank<15:return
  finale.plates-=cost.x
  finale.boards-=cost.y
  finale.spent_plates+=cost.x
  finale.spent_boards+=cost.y
  var local:=minf(15.0,finale.charge)
  finale.charge-=local
  var received:=15-local
  network.bank-=received
  network.used+=received
  finale.energy_received+=received
  finale.energy_spent+=15
  finale.charged=true
 finale.work_time=maxf(0,finale.work_time-step*1.5)
 if finale.work_time<=0:
  finale.built[index]=true
  finale.sequence.append(index)
  finale.order=-1
  finale.charged=false
  finale.ready=finale.built[0] and finale.built[1]
  message=F_NAMES[index]+" 복구 완료."+(" 두 자율망 가동 준비가 끝났습니다." if finale.ready else " 남은 자율망을 복구하세요.")
func process_finale_transport(step:float) -> void:
 if central.phase!="idle":return
 if finale.phase=="idle":
  if not finale.transport or finale.order<0 or finale.charged:return
  var need:Vector2i=F_COSTS[finale.order]-Vector2i(finale.plates,finale.boards)
  var cargo:=Vector2i.ZERO
  for slot in range(4):
   var plate:bool=need.x>cargo.x and industry.plates>cargo.x
   var board:bool=need.y>cargo.y and industry.boards>cargo.y
   if plate and (finale.priority==0 or not board):cargo.x+=1
   elif board:cargo.y+=1
   else:break
  if cargo==Vector2i.ZERO:return
  industry.plates-=cargo.x
  industry.boards-=cargo.y
  finale.cargo_plate=cargo.x
  finale.cargo_board=cargo.y
  finale.shipped_plates+=cargo.x
  finale.shipped_boards+=cargo.y
  finale.phase="outbound"
  finale.trip_time=16.0
 elif finale.phase=="outbound":
  finale.trip_time=maxf(0,finale.trip_time-step)
  if finale.trip_time<=0:
   finale.plates+=finale.cargo_plate
   finale.boards+=finale.cargo_board
   finale.cargo_plate=0
   finale.cargo_board=0
   finale.phase="return"
   finale.trip_time=16.0
 else:
  finale.trip_time=maxf(0,finale.trip_time-step)
  if finale.trip_time<=0:finale.phase="idle"
func journey_next() -> String:
 if not finale.requested:return "건설·제작 → 최종 재건 착수 · 기록은 선택 목표"
 if not finale.started:return "최종 재건 물자 확보 · 고철12 / 부품6"
 if finale.ready:return "두 자율망 복구 완료 · 최종 가동 준비"
 if finale.order<0:return "건설·제작 → 자율 전력망/제어망 복구 순서 선택"
 if finale.charged:return "%s 복구 %.1f초" % [F_NAMES[finale.order],finale.work_time/1.5]
 if not finale.transport:return "로봇 → 10 최종 자재 운송 재개"
 var cost:Vector2i=F_COSTS[finale.order]
 if finale.plates<cost.x or finale.boards<cost.y:return "%s 자재: 합금판%d/%d 기판%d/%d" % [F_NAMES[finale.order],finale.plates,cost.x,finale.boards,cost.y]
 if finale.charge+network.bank<15:return "운영 → 재건 전력 비축 · 공급망 충전팩 확인"
 return "11번 현장 이동 / 시운전 준비"
func guide_destination() -> Array:
 if journey_view:
  if not finale.started or finale.order<0:return ["제작 · 최종 재건",1]
  return ["운영 · 생산·전력 비축",3]
 return super.guide_destination()
func update_ui() -> void:
 super.update_ui()
 if finale_request==null:return
 if not journey_view:return
 ui_set(finale_request,"disabled",finale.requested)
 finale_request.text="✓ 최종 재건 착수 완료" if finale.started else "최종 재건 물자 준비 중" if finale.requested else "최종 재건 착수 · 고철12 / 부품6"
 for index in range(2):
  finale_projects[index].text=("✓ " if finale.built[index] else "복구 → ")+F_NAMES[index]+" · 합금판%d / 기판%d / 전력15" % [F_COSTS[index].x,F_COSTS[index].y]
  ui_set(finale_projects[index],"disabled",not finale.started or finale.order>=0 or finale.built[index] or journey.care_requested)
 ui_set(finale_cancel,"visible",finale.order>=0)
 ui_set(finale_transport,"disabled",not finale.started)
 finale_transport.text="10 추가 자재 출발 정지" if finale.transport else "10 최종 자재 운송 재개"
 ui_set(journey_care,"disabled",journey.care_done or finale.order>=0)
 finale_status.text="최종 재건 · %s\n현장 합금판%d / 기판%d\n10 적재 판%d / 기판%d\n운송 %s · %.1f초\n현장 비축전력 %.1f / 공급망 %.1f\n\n%s" % ["복구 완료" if finale.ready else "복구 진행",finale.plates,finale.boards,finale.cargo_plate,finale.cargo_board,{"idle":"대기","outbound":"배송","return":"복귀"}[finale.phase],finale.trip_time,finale.charge,network.bank,journey_next()]
 demo_goal.text=journey_next()
func paint_central_environment() -> void:
 super.paint_central_environment()
 if finale.started:
  paint_tag("자율 전력망","연결 완료" if finale.built[0] else "연결 대기",Vector2(35,345),Color("b8cfbc"))
  paint_tag("자율 제어망","연결 완료" if finale.built[1] else "연결 대기",Vector2(35,390),Color("b3ccd6"))
func _draw() -> void:
 super._draw()
 if central_view and finale.phase!="idle":
  var t:float=1-finale.trip_time/16.0
  var point:=Vector2(60,620).lerp(C_HOME,t if finale.phase=="outbound" else 1-t)
  paint_network_vehicle(point,Color("b5d2df"))
  text_at(point+Vector2(-25,30),"10 최종 자재" if finale.phase=="outbound" else "10 복귀",11)
func iteration_fields() -> Array[String]:
 var fields:=super.iteration_fields()
 fields.append("finale")
 return fields
func upgrade_continuation_state(state:Dictionary) -> Dictionary:
 state=super.upgrade_continuation_state(state)
 if not state.has("finale"):state.finale=finale_defaults.duplicate(true)
 return state
func valid_campaign(state:Dictionary) -> bool:
 if not super.valid_campaign(state) or not state.has("finale") or not state.finale is Dictionary:return false
 var f:Dictionary=state.finale
 if not f.has_all(finale_defaults.keys()):return false
 for key in ["requested","started","charged","transport","ready"]:
  if not f[key] is bool:return false
 for key in ["spent_ore","spent_parts","plates","boards","shipped_plates","shipped_boards","spent_plates","spent_boards","cargo_plate","cargo_board","priority"]:
  if not f[key] is int or not SaveData.number_between(f[key],0,10000):return false
 if not f.order is int or f.order not in [-1,0,1] or f.priority not in [0,1] or f.phase not in ["idle","outbound","return"]:return false
 if not f.built is Array or f.built.size()!=2 or not f.sequence is Array or f.sequence.size()>2:return false
 for value in f.built:
  if not value is bool:return false
 var seen:Array[int]=[]
 var cost:=Vector2i.ZERO
 var energy:=0
 for index in f.sequence:
  if not index is int or index not in [0,1] or seen.has(index) or not f.built[index]:return false
  seen.append(index)
 for index in range(2):
  if f.built[index]:
   if not seen.has(index):return false
   cost+=F_COSTS[index]
   energy+=15
 if f.order>=0 and f.built[f.order] or f.charged and f.order<0:return false
 if f.charged:
  cost+=F_COSTS[f.order]
  energy+=15
 if f.spent_plates!=cost.x or f.spent_boards!=cost.y or absf(f.energy_spent-energy)>0.01:return false
 if f.shipped_plates!=f.plates+f.cargo_plate+f.spent_plates or f.shipped_boards!=f.boards+f.cargo_board+f.spent_boards:return false
 if f.cargo_plate+f.cargo_board>4 or f.phase!="outbound" and f.cargo_plate+f.cargo_board>0:return false
 for pair in [["work_time",36],["trip_time",16],["charge",30],["energy_received",100000],["energy_spent",100000]]:
  if not SaveData.number_between(f[pair[0]],0,pair[1]):return false
 if absf(f.energy_received-f.energy_spent-f.charge)>0.01 or f.energy_received+state.central.energy_received>state.network.used+0.01:return false
 if f.requested and state.memory.stage<3 or f.started and not f.requested:return false
 if (f.order>=0 or not f.sequence.is_empty() or f.shipped_plates+f.shipped_boards>0) and not f.started:return false
 if f.order>=0 and state.journey.care_requested:return false
 if f.ready!=(f.built[0] and f.built[1]):return false
 if f.spent_ore!=12*int(f.started) or f.spent_parts!=6*int(f.started):return false
 if f.spent_ore+state.journey.spent_ore+state.memory.spent_ore+state.central.spent_ore+state.network.spent_ore+state.industry.spent_ore+state.equipment.spent_ore+state.development.spent_ore>state.spent_scrap:return false
 if f.spent_parts+state.journey.spent_parts+state.memory.spent_parts+state.central.spent_parts+state.network.spent_parts+state.industry.spent_parts+state.equipment.spent_parts+state.development.spent_parts+state.frontier.base_parts>state.spent_parts:return false
 return true
