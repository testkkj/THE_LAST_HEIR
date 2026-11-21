extends "res://industry.gd"

const ROUTE_TIMES:=[32.0,18.0]
const N_BASE:=Vector2(140,360)
const N_PLANT:=Vector2(590,360)
var network:Dictionary={"requested":false,"built":false,"build_time":10.0,"upgrade_order":false,"upgraded":false,"upgrade_charged":false,"upgrade_time":10.0,"spent_ore":0,"spent_parts":0,"route":0,"policy":0,"supply_enabled":false,"phase":"idle","trip_time":0.0,"trip_total":0.0,"pack_cargo":0,"packs_sent":0,"packs_delivered":0,"bank":0.0,"used":0.0,"boost":true,"export_time":0.0,"export_total":0.0,"export_travel":false,"export_return_time":0.0,"linked_exports":0,"baseline_exports":0,"complete":false}
var network_defaults:Dictionary=network.duplicate(true)
var network_view:=false
var network_boost_now:=false
var network_boost_target:=0
var network_nodes:Array[Node]=[]
var network_button:Button
var network_build:Button
var network_upgrade:Button
var network_cancel:Button
var network_supply:Button
var network_boost:Button
var network_export:Button
var network_status:Label
var network_goal:Label
var network_stats:Label
var network_routes:Array[Button]=[]
var network_policies:Array[Button]=[]
func _ready() -> void:
 super._ready()
 if "--network" in OS.get_cmdline_user_args():call_deferred("start_network_test")
func create_ui() -> void:
 super.create_ui()
 action_button(journal,"001 진행 가져오기 · 현재002는 별도 백업",import_previous_campaign)
 network_button=action_button(map_buttons[0].get_parent(),"거점망",switch_network)
 network_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 network_button.toggle_mode=true
 network_status=label(ops,"",15,Color("c5dfdb"))
 network_nodes.append(network_status)
 network_supply=action_button(ops,"09 충전팩 왕복 운송 가동",toggle_network_supply)
 network_nodes.append(network_supply)
 network_export=action_button(ops,"08 가공품 운송 가동",toggle_exports)
 network_nodes.append(network_export)
 network_build=action_button(plans,"거점 연결 키트 설치 예약 · 고철12 / 부품6",request_network)
 network_nodes.append(network_build)
 network_upgrade=action_button(plans,"우회 운송로 복구 예약 · 고철8 / 부품4",request_network_upgrade)
 network_nodes.append(network_upgrade)
 network_cancel=action_button(plans,"운송로 복구 취소 · 투입 재료 반환",cancel_network_upgrade)
 network_nodes.append(network_cancel)
 var info:=label(plans,"연결 키트는 충전 중계기·09 운송기·외곽 회수품40개의 접근로를 확보합니다.\n연구소 표준부품1개를 소모해 충전팩1개를 준비합니다.\n도착 시 추가전력30초분. 왕복 운송 중에는 새 화물을 싣지 않습니다.",15,Color("bdcfdb"))
 network_nodes.append(info)
 network_goal=label(projects,"",16,Color("e6d6ad"))
 network_nodes.append(network_goal)
 var guide:=action_button(projects,"현재 작업 메뉴로 →",show_next_action)
 network_nodes.append(guide)
 for idx in range(2):
  var route:=action_button(operating,"",choose_network_route.bind(idx))
  network_routes.append(route)
  network_nodes.append(route)
 for idx in range(3):
  var policy:=action_button(operating,"",choose_network_policy.bind(idx))
  network_policies.append(policy)
  network_nodes.append(policy)
 network_boost=action_button(operating,"산업 추가전력 사용 / 비축",toggle_network_boost)
 network_nodes.append(network_boost)
 network_stats=label(operating,"",14,Color("bdded7"))
 network_nodes.append(network_stats)
func switch_network() -> void:
 if industry.deliveries<1:return
 industry_view=true
 network_view=true
 demo_tabs.current_tab=1 if not network.built else 0
 update_ui()
 queue_redraw()
func switch_industry() -> void:
 network_view=false
 super.switch_industry()
func switch_map(index:int) -> void:
 network_view=false
 super.switch_map(index)
func request_network() -> bool:
 if industry.deliveries<1 or network.requested:return false
 network.requested=true
 message="거점 연결 키트 예약. 연구소 고철12·부품6 확보 후 설치10초."
 return true
func request_network_upgrade() -> bool:
 if not network.built or network.upgraded or network.upgrade_order:return false
 network.upgrade_order=true
 message="우회 운송로 복구 예약. 고철8·부품4 확보 후10초. 기존 경로는 계속 사용합니다."
 return true
func cancel_network_upgrade() -> bool:
 if not network.upgrade_order:return false
 if network.upgrade_charged:
  stored_scrap+=8
  stored_parts+=4
  spent_scrap-=8
  spent_parts-=4
  network.spent_ore-=8
  network.spent_parts-=4
 network.upgrade_order=false
 network.upgrade_charged=false
 network.upgrade_time=10.0
 message="운송로 복구 취소. 투입한 고철·부품을 반환했습니다."
 return true
func choose_network_route(index:int) -> bool:
 if index not in [0,1] or not network.built or index==1 and not network.upgraded:return false
 network.route=index
 message="다음 출발부터 %s 사용. 이미 출발한 화물의 도착 시간은 유지합니다." % ("외곽 우회로18초" if index==1 else "기존 운송로32초")
 return true
func choose_network_policy(index:int) -> void:
 if index not in [0,1,2]:return
 network.policy=index
func toggle_network_supply() -> void:
 if network.built:network.supply_enabled=not network.supply_enabled
func toggle_network_boost() -> void:
 if network.built:network.boost=not network.boost
func parts_target() -> int:
 var target:=super.parts_target()
 if network.requested and not network.built:target=maxi(target,8)
 if network.upgrade_order:target=maxi(target,6)
 if network.supply_enabled:target=maxi(target,4)
 return target
func warehouse_target() -> int:
 var target:=super.warehouse_target()
 if network.requested and not network.built:target=maxi(target,16)
 if network.upgrade_order:target=maxi(target,12)
 return target
func scrap_reserve() -> int:
 return maxi(super.scrap_reserve(),12) if network.requested and not network.built or network.upgrade_order else super.scrap_reserve()
func industry_step(step:float) -> void:
 var press:bool=industry.press_reserved>0 or industry.metal>=2 and industry.plates<12
 var bench:bool=industry.bench_reserved>0 or industry.electronic>=2 and industry.boards<12
 network_boost_target=1 if industry.power==2 or industry.power==0 and not press and bench else 0
 var eligible:bool=bench if network_boost_target==1 else press
 network_boost_now=network.built and network.boost and network.bank>=step and eligible
 if network_boost_now:
  network.bank=maxf(0,network.bank-step)
  network.used+=step
 super.industry_step(step)
 network_step(step)
func industrial_energy() -> Vector2i:
 var power:=super.industrial_energy()
 if network_boost_now:
  if network_boost_target==1:power.y+=1
  else:power.x+=1
 return power
func network_step(step:float) -> void:
 if not network.requested:return
 if not network.built:
  if network.spent_ore==0:
   if stored_scrap<12 or stored_parts<6:return
   stored_scrap-=12
   stored_parts-=6
   spent_scrap+=12
   spent_parts+=6
   network.spent_ore=12
   network.spent_parts=6
  network.build_time=maxf(0,network.build_time-step)
  if network.build_time<=0:
   network.built=true
   industry.remaining+=40
   network.baseline_exports=industry.deliveries
   message="거점 연결 완료 · 외곽 회수품40개 접근 확보. 로봇에서09 충전팩 운송과08 가공품 운송을 가동하세요."
  return
 if network.upgrade_order:
  if not network.upgrade_charged and stored_scrap>=8 and stored_parts>=4:
   stored_scrap-=8
   stored_parts-=4
   spent_scrap+=8
   spent_parts+=4
   network.spent_ore+=8
   network.spent_parts+=4
   network.upgrade_charged=true
  if network.upgrade_charged:
   network.upgrade_time=maxf(0,network.upgrade_time-step)
   if network.upgrade_time<=0:
    network.upgrade_order=false
    network.upgrade_charged=false
    network.upgraded=true
    message="외곽 운송로 복구 완료. 운영에서 우회로를 선택하면 다음 운송부터32초→18초."
 if network.phase=="idle":
  var reserve:int=[1,0,3][network.policy]
  var defer:bool=network.policy==2 and industry.export_phase=="outbound"
  if network.supply_enabled and network.bank<=30 and stored_parts>reserve and not defer:
   stored_parts-=1
   spent_parts+=1
   network.spent_parts+=1
   network.packs_sent+=1
   network.pack_cargo=1
   network.phase="outbound"
   network.trip_total=ROUTE_TIMES[network.route]
   network.trip_time=network.trip_total
 elif network.phase=="outbound":
  network.trip_time=maxf(0,network.trip_time-step)
  if network.trip_time<=0:
   network.bank+=30
   network.packs_delivered+=1
   network.pack_cargo=0
   network.phase="return"
   network.trip_time=network.trip_total
   message="09 충전팩 도착. 산업 추가전력30초분 확보."
 else:
  network.trip_time=maxf(0,network.trip_time-step)
  if network.trip_time<=0:network.phase="idle"
 network.linked_exports=industry.deliveries-network.baseline_exports
 if not network.complete and network.packs_delivered>=2 and network.used>=20 and network.linked_exports>=1:
  network.complete=true
  completion_dialog.title="본편 2단계 · 왕복 공급망 가동"
  completion_dialog.dialog_text="연구소 충전팩 → 산업 추가전력 → 가공품 → 연구소 지원\n\n충전팩2회 도착, 추가전력20초 사용, 연결 후 가공품 배송을 달성했습니다.\n\n중앙 연구단지 재건은 다음 개발 단계입니다.\n현재 세 구역은 계속 운영할 수 있습니다."
  completion_dialog.popup_centered(Vector2i(580,350))
  manual_pause=true
func industrial_export_allowed() -> bool:
 if not network.built:return true
 return not (network.policy==1 and network.bank<10 and network.supply_enabled and (stored_parts>0 or network.phase=="outbound"))
func industrial_export_quota(load:Vector2i) -> Vector2i:
 if network.built and network.linked_exports==0:
  return Vector2i(mini(2,int(industry.plates)),mini(2,int(industry.boards)))
 return load
func process_industrial_exports(step:float) -> void:
 if network.built and industry.export_phase=="return" and network.export_return_time>0:
  network.export_return_time=maxf(0,network.export_return_time-step)
  return
 var before:String=industry.export_phase
 super.process_industrial_exports(step)
 if network.built and before=="outbound" and industry.export_phase=="return":network.export_return_time=network.export_total
 if network.built and before=="idle" and industry.export_phase=="outbound":
  network.export_total=ROUTE_TIMES[network.route]
  network.export_time=network.export_total
func industrial_export_arrived(step:float) -> bool:
 if not network.built:return super.industrial_export_arrived(step)
 industry.export_pos=industry.export_pos.move_toward(I_EXIT,45*step)
 if industry.export_pos.distance_to(I_EXIT)>=1:return false
 if not network.export_travel:
  network.export_travel=true
  if network.export_total<=0:
   network.export_total=ROUTE_TIMES[network.route]
   network.export_time=network.export_total
  return false
 network.export_time=maxf(0,network.export_time-step)
 if network.export_time>0:return false
 network.export_travel=false
 return true
func network_next() -> String:
 if not network.requested:return "건설·제작 → 거점 연결 키트 설치 예약"
 if not network.built:return "거점 연결 키트 물자 준비 / 설치"
 if network.complete:return "왕복 공급망 가동 완료 · 중앙 연구단지는 다음 단계"
 if not network.supply_enabled:return "로봇 → 09 충전팩 운송 가동"
 if not industry.export_enabled:return "로봇 → 08 가공품 운송 가동"
 if not network.boost:return "운영 → 산업 추가전력 사용"
 if network.bank<=0 and network.phase=="idle":return "연구소 부품 부족 / 비축 기준 확인"
 if network.packs_delivered<2:return "충전팩 %d/2회 · 공급망 운송 중" % network.packs_delivered
 if network.used<20:return "산업에서 추가전력 %.0f/20초 사용 · 생산 배분 확인" % network.used
 return "연결 후 가공품 지원 배송 대기 · 산업 생산 확인"
func guide_destination() -> Array:
 if network_view:
  if not network.built:return ["제작 · 거점 연결",1]
  if not network.supply_enabled or not industry.export_enabled:return ["로봇 · 왕복 운송",0]
  return ["운영 · 운송 정책",3]
 if industry.deliveries>0 and not network.complete:return ["거점망 · 기반시설",1]
 return super.guide_destination()
func show_next_action() -> void:
 if network_view:demo_tabs.current_tab=int(guide_destination()[1])
 elif industry.deliveries>0 and not network.complete:switch_network()
 else:super.show_next_action()
func update_ui() -> void:
 super.update_ui()
 if network_button==null:return
 ui_set(network_button,"disabled",industry.deliveries<1)
 network_button.set_pressed_no_signal(network_view)
 for node in network_nodes:ui_set(node,"visible",network_view)
 if not network_view:return
 for button in map_buttons:button.set_pressed_no_signal(false)
 industrial_button.set_pressed_no_signal(false)
 for column in [ops,plans,projects,operating]:
  for node in column.get_children():ui_set(node,"visible",false)
 for node in network_nodes:ui_set(node,"visible",true)
 ui_set(network_build,"disabled",network.requested)
 network_build.text="연결 키트 설치 %.1f초" % network.build_time if network.requested and not network.built else "✓ 거점 연결 완료" if network.built else "거점 연결 키트 설치 예약 · 고철12 / 부품6"
 ui_set(network_upgrade,"disabled",not network.built or network.upgrade_order or network.upgraded)
 network_upgrade.text="✓ 우회 운송로 복구 완료" if network.upgraded else "복구 예약 / 작업 %.1f초" % network.upgrade_time if network.upgrade_order else "우회 운송로 복구 예약 · 고철8 / 부품4"
 ui_set(network_cancel,"visible",network.upgrade_order)
 ui_set(network_supply,"disabled",not network.built)
 network_supply.text="09 추가 충전팩 출발 정지" if network.supply_enabled else "09 충전팩 운송 가동 · 부품1/팩"
 ui_set(network_export,"disabled",not network.built)
 network_export.text="08 추가 가공품 출발 정지" if industry.export_enabled else "08 가공품 운송 가동"
 ui_set(network_boost,"disabled",not network.built)
 network_boost.text="● 추가전력 사용" if network.boost else "추가전력 비축 중 · 사용 전환"
 network_status.text="09 충전팩 운송기 · 연구소 → 산업\n상태: %s / 남은 %.1f초\n충전팩 도착%d회 · 충전량 %.1f/60\n08 가공품 · 산업 → 연구소\n연결 후 배송%d회%s" % [{"idle":"대기","outbound":"배송","return":"복귀"}[network.phase],network.trip_time,network.packs_delivered,network.bank,network.linked_exports," · 거점 간 이동 %.1f초" % network.export_time if network.export_travel else ""]
 network_goal.text="본편2 · 왕복 공급망\n\n1. 연결 키트 설치 (제작)\n2.09 충전팩 운송 가동 (로봇)\n3.08 가공품 운송 가동 (로봇)\n4. 산업 구역에서 가공을 유지하며 추가전력 사용\n5. 충전팩2회 도착 + 추가전력20초 + 연결 후 가공품1회 도착\n\n현재: "+network_next()+"\n\n선택 투자: 운송로 복구 후 운영에서 우회로 선택. 기존32초 → 우회18초(편도). 이미 출발한 화물에는 적용하지 않습니다."
 for idx in range(2):
  network_routes[idx].text=("● " if network.route==idx else "")+(["기존 운송로 · 편도32초","외곽 우회로 · 편도18초"][idx])
  ui_set(network_routes[idx],"disabled",not network.built or idx==1 and not network.upgraded)
 for idx in range(3):
  network_policies[idx].text=("● " if network.policy==idx else "")+(["균형 · 연구소 부품1 비축","전력 우선 · 비축0 / 충전10 미만 가공품 대기","가공품 우선 · 부품3 비축 / 08 배송 중 팩 출발 대기"][idx])
  network_policies[idx].autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  ui_set(network_policies[idx],"disabled",not network.built)
 network_stats.text="부품 소비%d · 충전팩 준비%d / 도착%d\n추가전력 누적 %.1f초 · 남은 %.1f초\n추가전력: 압연에+1, 기판 집중이면 기판에+1.\n균형 배분에서 압연이 쉬면 기판을 지원합니다.\n생산할 원료가 없으면 충전량을 비축합니다.\n\n정지해도 운송 중 화물은 도착합니다.\n부품 부족 시 연구소 생산 또는 산업 기판 지원을 기다립니다.\n가공품 재료가 없으면03 산업에서 분해 방향을 바꾸세요." % [network.spent_parts,network.packs_sent,network.packs_delivered,network.used,network.bank]
 demo_goal.text=network_next()
 demo_info.text="거점 공급망 · 본편 개발2단계"
 next_action_button.text="안내 → "+guide_destination()[0]
 demo_progress.max_value=4
 demo_progress.value=int(network.built)+int(network.packs_delivered>=2)+int(network.used>=20)+int(network.linked_exports>=1)
func _draw() -> void:
 if not network_view:
  super._draw()
  if industry_view and network.built:
   draw_circle(Vector2(650,590),28,Color("173744"))
   text_at(Vector2(625,583),"충전 중계기",11,Color("89dce2"))
   text_at(Vector2(625,604),"%.0f / 60" % network.bank,13)
  return
 super.paint_hud()
 draw_rect(Rect2(0,62,740,678),Color("0b1d29"))
 text_at(Vector2(28,110),"거점 간 운송·전력 공급망",24,Color("92d7da"))
 text_at(Vector2(28,144),"연구소의 부품을 산업 전력으로 · 산업의 가공품을 연구소 자원으로",14)
 var upper:=PackedVector2Array([N_BASE,Vector2(280,220),Vector2(450,220),N_PLANT])
 var lower:=PackedVector2Array([N_BASE,Vector2(280,510),Vector2(450,510),N_PLANT])
 draw_polyline(upper,Color("2f606d"),7)
 draw_polyline(lower,Color("265267"),7)
 if network.upgraded:draw_line(N_BASE,N_PLANT,Color("4b9296"),5,true)
 draw_circle(N_BASE,53,Color("20465b"))
 draw_circle(N_PLANT,53,Color("36584d"))
 text_at(N_BASE+Vector2(-45,-10),"01 연구소",17)
 text_at(N_BASE+Vector2(-45,18),"부품 %d" % stored_parts,15)
 text_at(N_PLANT+Vector2(-45,-10),"03 산업",17)
 text_at(N_PLANT+Vector2(-45,18),"충전 %.0f" % network.bank,15)
 text_at(Vector2(270,198),"09 충전팩 · 부품1 → 추가전력30초",14,Color("9ccfef"))
 text_at(Vector2(270,551),"08 가공품 · 연구소 고철/부품 보급",14,Color("d8cda3"))
 if network.phase!="idle":
  var t:float=1-network.trip_time/maxf(1,network.trip_total)
  var point:Vector2=N_BASE.lerp(N_PLANT,t) if network.phase=="outbound" else N_PLANT.lerp(N_BASE,t)
  point.y-=70*sin(t*PI) if network.trip_total>20 else 0
  paint_network_vehicle(point,Color("9bdaf5"))
  text_at(point+Vector2(-20,-22),"09"+(" 팩" if network.pack_cargo>0 else " 복귀"),12)
 if network.export_travel:
  var t:float=1-network.export_time/maxf(1,network.export_total)
  var point:=N_PLANT.lerp(N_BASE,t)
  point.y+=70*sin(t*PI) if network.export_total>20 else 0
  paint_network_vehicle(point,Color("e3c17d"))
  text_at(point+Vector2(-20,28),"08 화물",12)
 if network.export_return_time>0:
  var t:float=1-network.export_return_time/maxf(1,network.export_total)
  var point:=N_BASE.lerp(N_PLANT,t)
  point.y+=70*sin(t*PI) if network.export_total>20 else 0
  paint_network_vehicle(point,Color("b0b9bb"))
  text_at(point+Vector2(-20,28),"08 복귀",12)
 text_at(Vector2(28,610),network_next(),17,Color("e5cea0"))
 text_at(Vector2(28,645),"충전팩 도착 %d/2회 · 추가전력 %.0f/20초 · 가공품 %d/1회" % [network.packs_delivered,network.used,network.linked_exports],15)
 text_at(Vector2(28,695),clipped(message,690,12),12)
func _unhandled_input(event:InputEvent) -> void:
 if not network_view:super._unhandled_input(event)
 elif event is InputEventKey:super._unhandled_input(event)
func iteration_fields() -> Array[String]:
 var fields:=super.iteration_fields()
 fields.append_array(["network","network_view"])
 return fields
func valid_campaign(state:Dictionary) -> bool:
 if not super.valid_campaign(state) or not state.has("network") or not state.network is Dictionary or not state.has("network_view") or not state.network_view is bool:return false
 var n:Dictionary=state.network
 if not n.has_all(network.keys()):return false
 for key in ["requested","built","upgrade_order","upgraded","upgrade_charged","supply_enabled","boost","export_travel","complete"]:
  if not n[key] is bool:return false
 for key in ["spent_ore","spent_parts","route","policy","pack_cargo","packs_sent","packs_delivered","linked_exports","baseline_exports"]:
  if not n[key] is int or not SaveData.number_between(n[key],0,10000):return false
 if n.route not in [0,1] or n.policy not in [0,1,2] or n.phase not in ["idle","outbound","return"] or n.pack_cargo not in [0,1]:return false
 for pair in [["build_time",10],["upgrade_time",10],["trip_time",32],["trip_total",32],["bank",60],["used",300000],["export_time",32],["export_total",32],["export_return_time",32]]:
  if not SaveData.number_between(n[pair[0]],0,pair[1]):return false
 if n.requested and state.industry.deliveries<1 or n.built and not n.requested or state.network_view and (not state.industry_view or state.industry.deliveries<1):return false
 if (n.upgraded or n.upgrade_order or n.supply_enabled or n.packs_sent>0) and not n.built:return false
 if n.upgraded and n.upgrade_order or n.upgrade_charged and not n.upgrade_order or n.route==1 and not n.upgraded:return false
 if n.pack_cargo!=int(n.phase=="outbound") or n.packs_sent!=n.packs_delivered+n.pack_cargo:return false
 if absf(n.packs_delivered*30-n.used-n.bank)>0.01:return false
 var initial:=int(n.built or n.requested and n.spent_ore>0)
 var upgrade:=int(n.upgraded or n.upgrade_charged)
 if n.spent_ore!=12*initial+8*upgrade or n.spent_parts!=6*initial+4*upgrade+n.packs_sent:return false
 if n.spent_ore+state.industry.spent_ore+state.equipment.spent_ore+state.development.spent_ore>state.spent_scrap:return false
 if n.spent_parts+state.industry.spent_parts+state.equipment.spent_parts+state.development.spent_parts+state.frontier.base_parts>state.spent_parts:return false
 if n.built and n.linked_exports!=state.industry.deliveries-n.baseline_exports:return false
 if n.export_travel and (not n.built or state.industry.export_phase!="outbound"):return false
 if n.export_return_time>0 and (not n.built or state.industry.export_phase!="return"):return false
 if n.complete and (n.packs_delivered<2 or n.used<20 or n.linked_exports<1):return false
 return true
func start_network_test() -> void:
 if load_campaign("res://network_start.dat"):
  continue_demo()
  network_view=true
  industry_view=true
  demo_tabs.current_tab=1
  update_ui()
 else:message="거점망 테스트 상태를 불러오지 못했습니다.03 산업부터 진행하세요."

func industrial_resource_total(state:Dictionary) -> int:
 return 80+40*int(state.has("network") and state.network is Dictionary and state.network.get("built",false))

func industrial_next() -> String:
 if industry.deliveries>0 and not network.complete:return "거점망 → 기반시설 연결 · 본편2단계"
 return super.industrial_next()

func paint_network_vehicle(point:Vector2,tint:Color) -> void:
 if worker_art.size()<4:return
 var tex:Texture2D=worker_art[3]
 var size:=tex.get_size()
 size*=minf(65.0/size.x,52.0/size.y)
 draw_texture_rect(tex,Rect2(point-size/2,size),false,tint)

func import_previous_campaign(path:String="") -> bool:
 if path.is_empty():
  var folder:=OS.get_environment("APPDATA").path_join("TheLastHeir001")
  var candidates:Array[String]=[]
  for name in ["automation_auto.dat","automation.dat","automation_auto.dat.bak","automation.dat.bak"]:
   var file:=folder.path_join(name)
   if FileAccess.file_exists(file):candidates.append(file)
  candidates.sort_custom(func(a:String,b:String):return FileAccess.get_modified_time(a)>FileAccess.get_modified_time(b))
  for file in candidates:
   if import_previous_campaign(file):return true
  message="001에서 가져올 유효한 자동/수동 저장이 없습니다. 현재 진행은 유지합니다."
  return false
 var state:=SaveData.read_file(path)
 if not state.has("industry") or state.has("network"):return false
 state.network=network_defaults.duplicate(true)
 state.network_view=false
 if not valid_campaign(state):return false
 if not save_campaign("user://before_import001.dat"):return false
 if SaveData.write_file("user://imported001.dat",state)!=OK:return false
 if not super.load_campaign("user://imported001.dat"):return false
 message="001 진행 가져오기 완료. 원본은 보존했고 기존002는 before_import001.dat에 백업했습니다. P로 재개하세요."
 return true
