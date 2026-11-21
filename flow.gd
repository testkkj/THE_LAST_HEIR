extends "res://interface.gd"
var outer_options:Button
var outer_options_open:=false
func create_ui() -> void:
 super.create_ui()
 outer_options=action_button(plans,"선택 투자 보기 · 06 건설 로봇 / 추가 개선",toggle_outer_options)
 outer_options.hide()
 frontier_nodes.append(outer_options)
func toggle_outer_options() -> void:
 outer_options_open=not outer_options_open
 update_ui()
# One state resolver supplies the objective, navigation and prerequisite hints.
func outer_active() -> bool:
 return map_view==1 and not industry_view and not network_view and not central_view and not memory_view and not journey_view and frontier.started
func outer_task() -> Dictionary:
 if not outer_active():return {}
 if settlement.job>=0:return {"kind":"wait_setup","text":["적재장 설치 중","운반기 조립 중","연구소 설계 적용 중"][settlement.job]+" · 완료까지 기다리세요","tab":1}
 if not settlement.camp:return {"kind":"camp","text":"① 현장 준비 · 회수 적재장 설치","tab":1}
 if not settlement.carrier:return {"kind":"carrier","text":"① 현장 준비 · 05 운반기 조립","tab":1}
 if equipment.actor>=0:return {"kind":"wait_refit","text":"장비 개조 중 · 완료 전에는 추가 지시가 필요 없습니다","tab":0}
 if not equipment.worker_ready:return {"kind":"refit","actor":1,"target":2,"text":"② 회수 준비 · 04 현장 해체 장비 개조","tab":0}
 if not settlement.assigned:return {"kind":"assign","site":0,"text":"② 첫 회수지 선택 · 가까운 폐허 또는 먼 폐허","tab":0}
 if development.assembling:return {"kind":"wait_builder","text":"06 건설 로봇 조립 중 · 완료까지 기다리세요","tab":1}
 if frontier.order>=0:return {"kind":"wait_project","text":PROJECT_NAMES[frontier.order]+(" · 현장 작업 중" if frontier.charged else " · 지원 물자 준비 중"),"tab":1}
 if frontier.archive:
  if not settlement.read:return {"kind":"read","text":"⑥ 되찾은 기록 · 회수 기록 읽기","tab":2}
  if not field.reward:return {"kind":"apply","text":"⑥ 연구소 연결 · 회수 설계 적용 지시","tab":1}
  return {"kind":"done","text":"02 완료 · 제작 설계 적용 / 다음은 03 산업 구역","tab":0}
 var index:int=0 if not (frontier.cleared or frontier.upgraded) else 2 if not frontier.relay else 3
 var far_needed:bool=index==3 and field.delivered_sites[1]<4
 var short:bool=frontier.circuits<PROJECT_COSTS[index].z or far_needed
 if equipment.carrier_mode==1 and (short or development.built):return {"kind":"refit","actor":2,"target":0,"text":"회로 입고를 위해 05 운반 장비로 복귀","tab":0}
 if far_needed and field.worksite!=1:return {"kind":"assign","site":1,"text":"⑤ 기록소 물자 · 먼 폐허 회수지 선택","tab":0}
 if short:
  if field.remaining[field.worksite]<=0 and field.buffers[field.worksite]==0 and field.remaining[1-field.worksite]>0:return {"kind":"assign","site":1-field.worksite,"text":"회수지가 소진됐습니다 · 다른 폐허 선택","tab":0}
  return {"kind":"wait_delivery","text":"회로 입고 %d/%d%s" % [frontier.circuits,PROJECT_COSTS[index].z," · 먼 폐허 배송 %d/4" % field.delivered_sites[1] if far_needed else ""],"tab":0}
 if not has_field_constructor():return {"kind":"refit","actor":2,"target":1,"text":"%s 준비 · 05 현장 건설 장비 개조" % ("③ 첫 동선 개선" if index==0 else "④ 전력 건설" if index==2 else "⑤ 기록소 복구"),"tab":0}
 return {"kind":"project","index":index,"text":"③ 동선 개선 · 지름길 또는 적재함을 선택하세요" if index==0 else "④ 외곽 전력 중계기 건설 지시" if index==2 else "⑤ 기록보관소 복구 지시","tab":1}
func demo_next_goal() -> String:
 var task:=outer_task()
 return str(task.text) if not task.is_empty() else super.demo_next_goal()
func guide_destination() -> Array:
 var task:=outer_task()
 if task.is_empty():return super.guide_destination()
 return [["로봇","건설·제작","진행 목표","운영"][task.tab]+(" · 필요한 장비 선택" if task.kind=="refit" else " · 현재 작업 위치"),task.tab]
func open_recommended_refit(actor:int,target:int) -> void:
 super.open_equipment()
 for index in range(equipment_choices.item_count):
  if equipment_choices.get_item_metadata(index)==Vector2i(actor,target):
   equipment_choices.select(index)
   update_refit_preview(index)
   break

func open_equipment() -> void:
 var task:=outer_task()
 if not task.is_empty() and task.kind=="refit":open_recommended_refit(task.actor,task.target)
 else:super.open_equipment()
func show_next_action() -> void:
 var task:=outer_task()
 if task.is_empty():
  super.show_next_action()
  return
 demo_tabs.current_tab=task.tab
 var target:Control
 match task.kind:
  "refit":
   open_recommended_refit(task.actor,task.target)
   return
  "camp":target=establish_button
  "carrier":target=assemble_button
  "assign":target=field_work_buttons[task.site]
  "project":target=frontier_projects[task.index]
  "read":target=record_button
  "apply":target=apply_button
  "wait_delivery":target=field_info
  "wait_refit":target=equipment_info
  "wait_builder":target=builder_cancel
  "wait_project":target=frontier_projects[frontier.order]
  "wait_setup":target=settlement_status
  "done":target=industrial_button if industry.started else industrial_dispatch;demo_tabs.current_tab=0
 if target!=null:
  var column:Node=target
  while column!=null and not column is ScrollContainer:column=column.get_parent()
  if column!=null:column.call_deferred("ensure_control_visible",target)
func refresh_interface() -> void:
 super.refresh_interface()
 var task:=outer_task()
 if outer_options!=null:ui_set(outer_options,"visible",not task.is_empty() and (frontier.cleared or frontier.upgraded))
 if task.is_empty():return
 outer_options.text=("선택 투자 접기" if outer_options_open else "선택 투자 보기")+" · 06 건설 로봇 / 추가 개선"
 var next_project:int=0 if not (frontier.cleared or frontier.upgraded) else 2 if not frontier.relay else 3
 for index in range(4):
  var primary:bool=(index<2 if next_project==0 else index==next_project) and not frontier_done(index)
  ui_set(frontier_projects[index],"visible",primary or frontier.order==index or outer_options_open and index<2 and not frontier_done(index))
 ui_set(builder_button,"visible",outer_options_open and (frontier.cleared or frontier.upgraded))
 ui_set(builder_info,"visible",development.built or development.assembling or outer_options_open)
 demo_goal.text=task.text
 next_action_button.text="현재 작업 위치 보기 → "+["로봇","건설·제작","진행 목표","운영"][task.tab]
 guide_button.text=next_action_button.text
 var stages:Array[bool]=[settlement.camp and settlement.carrier,equipment.worker_ready and settlement.assigned,frontier.cleared or frontier.upgraded,frontier.relay,frontier.archive,field.reward]
 demo_progress.max_value=6
 demo_progress.value=stages.count(true)
 if not manual_pause and message.contains("진행 복원 완료"):message="진행을 이어갑니다. 현재 작업 위치 보기로 다음 지시를 확인하세요."
 var names:=["현장 준비","회수 시작","지름길 또는 적재함 개선","외곽 전력 연결","기록보관소 복구","기록 확인·연구소 적용"]
 frontier_goal.text="02 외곽 · 되찾은 설계를 연구소에 연결하기\n\n"
 for index in range(6):frontier_goal.text+=("✓ " if stages[index] else "□ ")+names[index]+"\n"
 frontier_goal.text+="\n지금 할 일\n"+task.text+"\n\n‘현재 작업 위치 보기’는 실제 버튼까지 안내합니다.\n장비 변경은 예약을 확인해야 실행됩니다."
 field_info.text+="\n\n현재: "+task.text
 if task.kind=="wait_delivery":field_info.text+="\n회로는 창고에 도착해야 사용할 수 있습니다."
 if not development.built:builder_info.text="선택 투자 · 06 전용 건설 로봇\n첫 개선 후 조립하면 05 운반을 멈추지 않고 건설할 수 있습니다."
 # A locked project can explain its required refit instead of being a dead end.
 if task.kind=="refit" and task.actor==2 and task.target==1:
  var next:int=0 if not (frontier.cleared or frontier.upgraded) else 2 if not frontier.relay else 3
  for index in ([0,1] if next==0 else [next]):
   ui_set(frontier_projects[index],"disabled",false)
   frontier_projects[index].text=PROJECT_NAMES[index]+"\n먼저 05 건설 장비 준비 → 클릭해서 개조 화면 열기"
func queue_frontier(index:int) -> bool:
 var task:=outer_task()
 if not task.is_empty() and task.kind=="refit" and task.actor==2 and task.target==1:
  var next:int=0 if not (frontier.cleared or frontier.upgraded) else 2 if not frontier.relay else 3
  if index==next or next==0 and index==1:
   open_recommended_refit(2,1)
   return false
 return super.queue_frontier(index)

func update_refit_preview(index:int=0) -> void:
 super.update_refit_preview(index)
 var task:=outer_task()
 if not task.is_empty() and task.kind=="refit" and equipment_choices.item_count>0 and equipment_choices.get_item_metadata(equipment_choices.selected)==Vector2i(task.actor,task.target):
  equipment_preview.text+="\n\n현재 목표에 필요한 장비입니다.\n아래 예약 버튼을 눌러야 비용을 사용합니다."
