extends "res://central.gd"

const M_TITLES:=["남겨진 이름","비어 있는 자리","내일의 운영"]
const M_SITE:=Rect2(540,500,160,100)
const M_SERVICE:=Vector2(620,640)
var memory:Dictionary={"stage":0,"answers":[-1,-1,-1],"dialog":false,"page":0,"pause_before":false,"build_requested":false,"funded":false,"build_time":12.0,"built":false,"spent_ore":0,"spent_parts":0}
var memory_defaults:Dictionary=memory.duplicate(true)
var memory_view:=false
var memory_button:Button
var memory_talk:Button
var memory_work:Button
var memory_record:Label
var memory_status:Label
var memory_policy:Label
var memory_choices:HBoxContainer
var memory_choice_buttons:Array[Button]=[]
var memory_save:Button
var memory_apply:Button
var memory_nodes:Array[Node]=[]
func _ready() -> void:
 super._ready()
 if "--memory" in OS.get_cmdline_user_args():call_deferred("start_memory_test")
func create_ui() -> void:
 super.create_ui()
 for node in journal.get_children():
  if node is Button and node.text.contains("이전001·002"):node.text="이전001~003 진행 가져오기 · 현재004 별도 백업"
 memory_button=action_button(demo_tabs.get_parent(),"복원 기록 · 인간과 AI",open_memory_records)
 demo_tabs.get_parent().move_child(memory_button,demo_tabs.get_index())
 memory_status=label(ops,"",15,Color("c4dbd4"))
 memory_nodes.append(memory_status)
 memory_work=action_button(plans,"생활 공간 복구 중단 / 재개",toggle_memory_work)
 memory_nodes.append(memory_work)
 var workinfo:=label(plans,"두 번째 대화에서 고른 공간을11 복구 로봇이 실제로 정비합니다.\n고철6·부품3을 한 번 사용하며 현장 도착 후12초.\n중단하면 투입 자재와 진행을 보존합니다.",15,Color("c0d9d5"))
 memory_nodes.append(workinfo)
 memory_record=label(projects,"",15,Color("e4d4b2"))
 memory_nodes.append(memory_record)
 memory_talk=action_button(projects,"대화 시작 / 이어서 읽기",open_memory_dialogue)
 memory_nodes.append(memory_talk)
 var back:=action_button(ops,"중앙 복구 현황으로 →",switch_central)
 memory_nodes.append(back)
 memory_policy=label(operating,"",15,Color("bedbd7"))
 memory_nodes.append(memory_policy)
 memory_apply=action_button(operating,"기록한 운영 방침 다시 적용",apply_memory_policy)
 memory_nodes.append(memory_apply)
 var column:=dialogue_text.get_parent()
 memory_choices=HBoxContainer.new()
 memory_choices.add_theme_constant_override("separation",12)
 column.add_child(memory_choices)
 for index in range(2):
  var choice:=action_button(memory_choices,"",choose_memory.bind(index))
  choice.custom_minimum_size=Vector2(0,58)
  choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  choice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  memory_choice_buttons.append(choice)
 memory_choices.hide()
 memory_save=action_button(dialogue_next.get_parent(),"대화 중 저장",save_memory_dialogue)
 memory_save.hide()
func open_memory_records() -> void:
 if not central.complete:return
 super.switch_central()
 memory_view=true
 demo_tabs.current_tab=2
 update_ui()
 queue_redraw()
func switch_central() -> void:
 memory_view=false
 super.switch_central()
func switch_network() -> void:
 memory_view=false
 super.switch_network()
func switch_industry() -> void:
 memory_view=false
 super.switch_industry()
func switch_map(index:int) -> void:
 memory_view=false
 super.switch_map(index)
func memory_lines(index:int) -> Array[Dictionary]:
 if index==0:return [
  {"speaker":1,"text":"복구된 기록에는 연구 책임자뿐 아니라 시설을 돌보고 야간에 남았던 직원들의 이름도 있습니다."},
  {"speaker":0,"text":"나도 그런 직원이었어. 남들처럼 대단한 걸 만든 사람은 아니었지."},
  {"speaker":1,"text":"업적만으로 사람을 분류해야 할까요? 이름을 남기는 일과, 사생활을 지키는 일 중 무엇을 우선할까요?"}]
 if index==1:return [
  {"speaker":0,"text":"기계는 다시 움직이는데, 여기 앉아 있을 자리는 없네."},
  {"speaker":1,"text":"제어실 옆의 작은 부지를 사용할 수 있습니다. 정원으로 남길까요, 함께 쉬며 손볼 작업 쉼터로 만들까요?"},
  {"speaker":0,"text":"어느 쪽이든 쓸모를 증명하려고만 머무는 곳은 아니었으면 좋겠어."}]
 return [
  {"speaker":1,"text":("작은 정원" if memory.answers[1]==0 else "작업 쉼터")+"의 정비가 끝났습니다. 기록에는 "+("개인의 이름을 남겼습니다." if memory.answers[0]==0 else "이름 대신 각자의 흔적을 남겼습니다.")},
  {"speaker":0,"text":"그다음은 뭘 해야 할까. 계속 더 많이 만들어야만 하는 걸까?"},
  {"speaker":1,"text":"생산을 이어가되 최소한을 남길 수도, 재고와 여유를 먼저 확보할 수도 있습니다. 당장의 운영 방침을 함께 정해 주세요."}]
func memory_options(index:int) -> Array[String]:
 if index==0:return ["개인의 이름을 보존한다\n기록 원칙: 이름과 일상의 흔적","일상은 남기고 이름은 가린다\n기록 원칙: 사생활과 일상의 흔적"]
 if index==1:return ["작은 정원을 복구한다\n고철6 + 부품3 · 현장 정비12초","작업 쉼터를 복구한다\n고철6 + 부품3 · 현장 정비12초"]
 return ["생산을 이어가며 최소 비축\n균형 운송 · 부품1 비축 · 팩 전력 사용","여유와 비축을 먼저 확보\n가공품 우선 · 부품3 비축 · 팩 전력 비축"]
func open_memory_dialogue() -> bool:
 if not central.complete or memory.dialog or memory.stage>=3 or memory.stage==2 and not memory.built or not event_key.is_empty() or storage_layer.visible or settings_dialog.visible or completion_dialog.visible:return false
 memory.pause_before=manual_pause
 memory.dialog=true
 manual_pause=true
 event_key="memory"
 event_lines=memory_lines(memory.stage)
 event_index=memory.page
 get_viewport().gui_release_focus()
 dialogue_layer.show()
 refresh_dialogue()
 return true
func refresh_dialogue() -> void:
 if not memory.dialog:
  if memory_choices!=null:memory_choices.hide()
  if memory_save!=null:memory_save.hide()
  dialogue_next.show()
  super.refresh_dialogue()
  return
 var lines:=memory_lines(memory.stage)
 var line:Dictionary=lines[memory.page]
 dialogue_badge.text="복원 기록 1장 · "+M_TITLES[memory.stage]+" · %d/%d · 작업 일시정지" % [memory.page+1,lines.size()]
 dialogue_speaker.text="남자" if line.speaker==0 else "AI"
 dialogue_text.text=line.text
 var choosing:bool=memory.page==lines.size()-1
 dialogue_next.visible=not choosing
 dialogue_next.text="다음 (Enter)"
 memory_choices.visible=choosing
 memory_save.show()
 var options:=memory_options(memory.stage)
 for index in range(2):
  memory_choice_buttons[index].text=options[index]
  memory_choice_buttons[index].disabled=not choosing
  portraits[index].modulate=Color.WHITE if index==line.speaker else Color("657780")
func advance_dialogue() -> void:
 if not memory.dialog:
  super.advance_dialogue()
  return
 if memory.page<memory_lines(memory.stage).size()-1:
  memory.page+=1
  event_index=memory.page
 refresh_dialogue()
func choose_memory(index:int) -> bool:
 if index not in [0,1] or not memory.dialog or memory.stage>=3 or memory.page!=memory_lines(memory.stage).size()-1:return false
 var stage:int=memory.stage
 if memory.answers[stage]>=0:return false
 memory.answers[stage]=index
 close_dialogue()
 memory.stage+=1
 memory.page=0
 if stage==1:
  memory.build_requested=true
  rebuild_central_grid()
 if stage==2:
  apply_memory_policy()
  completion_dialog.title="복원 기록 1장 · 함께 정한 내일"
  completion_dialog.dialog_text="세 대화와 생활 공간 정비를 마쳤습니다.\n\n기록의 원칙과 남겨둘 공간, 앞으로의 운영 방침이 거점에 남습니다.\n\nAI: ‘함께 정한 방침을 기억하겠습니다.’\n남자: ‘그래. 내일도 여기서 시작하자.’\n\n이번 장의 기록을 마쳤습니다. 운영 방침은 공급망에서 다시 바꿀 수 있습니다."
  completion_dialog.popup_centered(Vector2i(610,360))
  manual_pause=true
 update_ui()
 queue_redraw()
 return true
func close_dialogue() -> void:
 if not memory.dialog:
  super.close_dialogue()
  return
 memory.dialog=false
 event_key=""
 event_lines.clear()
 dialogue_layer.hide()
 memory_choices.hide()
 memory_save.hide()
 dialogue_next.show()
 manual_pause=memory.pause_before
 update_ui()
 queue_redraw()
func cancel_dialogue() -> void:
 if not memory.dialog:
  super.cancel_dialogue()
  return
 close_dialogue()
 message="대화를 잠시 나왔습니다. 선택은 확정되지 않았으며 읽던 위치에서 이어갑니다."
func save_memory_dialogue() -> bool:
 return memory.dialog and save_campaign("user://automation.dat")
func simulation_step(delta:float) -> void:
 if memory.dialog:return
 super.simulation_step(delta)
func industry_step(step:float) -> void:
 super.industry_step(step)
 if memory.answers[1]<0 or memory.built or not memory.build_requested:return
 if not memory.funded:
  if stored_scrap<6 or stored_parts<3:return
  stored_scrap-=6
  stored_parts-=3
  spent_scrap+=6
  spent_parts+=3
  memory.spent_ore=6
  memory.spent_parts=3
  memory.funded=true
 if not move_central(M_SERVICE,step):return
 memory.build_time=maxf(0,memory.build_time-step)
 if memory.build_time<=0:
  memory.built=true
  memory.build_requested=false
  message=("작은 정원" if memory.answers[1]==0 else "작업 쉼터")+" 정비 완료. 복원 기록에서 다음 대화를 시작하세요."
func toggle_memory_work() -> void:
 if memory.answers[1]>=0 and not memory.built:memory.build_requested=not memory.build_requested
func parts_target() -> int:
 return maxi(super.parts_target(),5) if memory.build_requested and not memory.funded else super.parts_target()
func warehouse_target() -> int:
 return maxi(super.warehouse_target(),10) if memory.build_requested and not memory.funded else super.warehouse_target()
func scrap_reserve() -> int:
 return maxi(super.scrap_reserve(),6) if memory.build_requested and not memory.funded else super.scrap_reserve()
func apply_memory_policy() -> bool:
 if memory.stage!=3 or memory.answers[2] not in [0,1]:return false
 network.policy=0 if memory.answers[2]==0 else 2
 network.boost=memory.answers[2]==0
 message="함께 정한 운영 방침을 적용했습니다. 공급망에서 자유롭게 다시 조정할 수 있습니다."
 return true
func rebuild_central_grid() -> void:
 super.rebuild_central_grid()
 if memory.answers[1]<0:return
 for x in range(18):
  for y in range(3,17):
   if M_SITE.has_point(cell_center(Vector2i(x,y))):central_grid.set_point_solid(Vector2i(x,y),true)
func memory_next() -> String:
 if memory.stage==3:return "복원 기록 1장 완료 · 기록과 운영 결과 확인"
 if memory.stage==2 and not memory.built:
  if not memory.build_requested:return "건설·제작 → 생활 공간 복구 재개"
  if not memory.funded:return "생활 공간 물자 확보 · 고철6 / 부품3"
  return "11 복구 로봇 이동 / 생활 공간 정비 %.1f초" % memory.build_time
 return "기록 → 대화 ‘"+M_TITLES[memory.stage]+"’ 시작"
func guide_destination() -> Array:
 if memory_view:return ["제작 · 공간 복구",1] if memory.stage==2 and not memory.built else ["목표 · 복원 기록",2]
 if central.complete and memory.stage<3:return ["복원 기록 · 인간과 AI",2]
 return super.guide_destination()
func show_next_action() -> void:
 if memory_view:demo_tabs.current_tab=int(guide_destination()[1])
 elif central.complete and memory.stage<3:open_memory_records()
 else:super.show_next_action()
func central_next() -> String:
 if central.complete and memory.stage<3:return "남겨진 흔적 → 다음 대화"
 return super.central_next()
func update_ui() -> void:
 super.update_ui()
 if memory_button==null:return
 ui_set(memory_button,"visible",central.complete)
 memory_button.text="복원 기록 · 인간과 AI · %d/3" % memory.stage
 for node in memory_nodes:ui_set(node,"visible",memory_view)
 if not memory_view:return
 for column in [ops,plans,projects,operating]:
  for node in column.get_children():ui_set(node,"visible",false)
 for node in memory_nodes:ui_set(node,"visible",true)
 ui_set(memory_apply,"disabled",memory.stage<3)
 ui_set(memory_work,"disabled",memory.answers[1]<0 or memory.built)
 memory_work.text="✓ 생활 공간 정비 완료" if memory.built else "생활 공간 복구 중단" if memory.build_requested else "생활 공간 복구 재개"
 ui_set(memory_talk,"disabled",memory.stage==3 or memory.stage==2 and not memory.built)
 memory_talk.text="✓ 이번 장 기록 완료" if memory.stage==3 else "대화 시작 / 이어서 읽기 · "+M_TITLES[memory.stage] if memory.stage!=2 or memory.built else "생활 공간 정비 뒤 다음 대화 해금"
 var names:=["이름과 일상을 보존","익명과 일상을 보존"]
 var spaces:=["작은 정원","작업 쉼터"]
 var policies:=["생산과 최소 비축","여유와 비축 우선"]
 memory_record.text="복원 기록 1장 · 함께 정한 내일\n이 장의 기록 %d/3\n\n1. 남겨진 이름: %s\n2. 비어 있는 자리: %s\n3. 내일의 운영: %s\n\n현재: %s\n\n다른 선택은 다른 흔적을 남깁니다. 기록한 방침은 공급망에서 다시 조정할 수 있습니다." % [memory.stage,names[memory.answers[0]] if memory.answers[0]>=0 else "대화 전",spaces[memory.answers[1]] if memory.answers[1]>=0 else "대화 전",policies[memory.answers[2]] if memory.answers[2]>=0 else "대화 전",memory_next()]
 memory_status.text="11 생활 공간 정비\n선택한 공간: %s\n물자: 고철%d / 부품%d 사용\n현장 정비 남은 %.1f초\n\n%s" % [spaces[memory.answers[1]] if memory.answers[1]>=0 else "미선택",memory.spent_ore,memory.spent_parts,memory.build_time,memory_next()]
 memory_policy.text="기록한 방침: %s\n\n현재 공급망: %s\n현재 충전팩 전력: %s\n\n선택한 방침은 한 번 적용합니다. 이후의 수동 조정을 잠그지 않습니다. 기록한 방침으로 돌아가려면 아래 버튼을 누르세요." % [policies[memory.answers[2]] if memory.answers[2]>=0 else "아직 함께 정하지 않음",["균형","전력 우선","가공품 우선"][network.policy],"사용" if network.boost else "비축"]
 demo_goal.text=memory_next()
 demo_info.text="복원 기록 1장 · 인간과 AI"
 demo_progress.max_value=3
 demo_progress.value=memory.stage
 next_action_button.text="안내 → "+guide_destination()[0]
func paint_central_environment() -> void:
 super.paint_central_environment()
 if memory.answers[0]>=0:paint_tag("기록 보존 원칙","이름과 일상" if memory.answers[0]==0 else "익명과 일상",Vector2(505,350),Color("b7d5d8"))
 if memory.answers[1]<0:return
 draw_style_box(styled(Color("394e44") if memory.answers[1]==0 else Color("404e53"),Color("8e9d83"),4),M_SITE)
 if memory.built:
  if memory.answers[1]==0:
   for x in range(5):
    var point:=Vector2(560+x*27,540+(x%2)*18)
    draw_line(point,point+Vector2(0,16),Color("7caa75"),3)
    for petal in range(5):draw_circle(point+Vector2(cos(petal*TAU/5),sin(petal*TAU/5))*4,3,Color("dfbd8e") if x%2 else Color("b7c9d9"))
   draw_line(Vector2(555,583),Vector2(680,583),Color("a58b6e"),6)
  else:paint_piece(2,Vector2(620,592),Vector2(130,85),Color("b1c0bf"))
 else:draw_rect(M_SITE.grow(-8),Color("91a6a0"),false,2)
 paint_tag("작은 정원" if memory.answers[1]==0 else "작업 쉼터","정비 완료" if memory.built else "현장 복구 예정",Vector2(545,455),Color("c9d6b4"))
func _unhandled_input(event:InputEvent) -> void:
 if memory.dialog:
  if event is InputEventKey and event.pressed and not event.echo:
   if event.keycode==KEY_ESCAPE:cancel_dialogue()
   elif event.keycode in [KEY_ENTER,KEY_SPACE]:advance_dialogue()
   get_viewport().set_input_as_handled()
  return
 super._unhandled_input(event)
func iteration_fields() -> Array[String]:
 var fields:=super.iteration_fields()
 fields.append_array(["memory","memory_view"])
 return fields
func load_campaign(path:String="user://automation.dat") -> bool:
 var ok:=super.load_campaign(path)
 if ok:
  super.close_dialogue()
  if memory.dialog:
   event_key="memory"
   event_lines=memory_lines(memory.stage)
   event_index=memory.page
   manual_pause=true
   dialogue_layer.show()
   refresh_dialogue()
  else:
   memory_choices.hide()
   memory_save.hide()
  update_ui()
 return ok
func valid_campaign(state:Dictionary) -> bool:
 if not super.valid_campaign(state) or not state.has("memory") or not state.memory is Dictionary or not state.has("memory_view") or not state.memory_view is bool:return false
 var m:Dictionary=state.memory
 if not m.has_all(memory_defaults.keys()):return false
 for key in ["dialog","pause_before","build_requested","funded","built"]:
  if not m[key] is bool:return false
 if not m.stage is int or m.stage not in [0,1,2,3] or not m.page is int or m.page not in [0,1,2]:return false
 if not m.answers is Array or m.answers.size()!=3:return false
 for index in range(3):
  if not m.answers[index] is int or m.answers[index] not in [-1,0,1] or (m.answers[index]>=0)!=(index<m.stage):return false
 if not SaveData.number_between(m.build_time,0,12):return false
 for key in ["spent_ore","spent_parts"]:
  if not m[key] is int:return false
 if (m.stage>0 or m.dialog or state.memory_view) and not state.central.complete:return false
 if state.memory_view and not state.central_view:return false
 if m.stage<2 and (m.funded or m.build_requested or m.built):return false
 if m.stage==3 and not m.built or m.built and not m.funded or m.built and m.build_requested:return false
 if m.dialog and (m.stage==3 or m.stage==2 and not m.built):return false
 if m.spent_ore!=6*int(m.funded) or m.spent_parts!=3*int(m.funded):return false
 if m.spent_ore+state.central.spent_ore+state.network.spent_ore+state.industry.spent_ore+state.equipment.spent_ore+state.development.spent_ore>state.spent_scrap:return false
 if m.spent_parts+state.central.spent_parts+state.network.spent_parts+state.industry.spent_parts+state.equipment.spent_parts+state.development.spent_parts+state.frontier.base_parts>state.spent_parts:return false
 return true
func start_memory_test() -> void:
 if load_campaign("res://memory_start.dat"):
  continue_demo()
  open_memory_records()
 else:message="복원 기록 테스트 상태를 불러오지 못했습니다. 중앙 연구단지부터 진행하세요."
func import_previous_campaign(path:String="") -> bool:
 if path.is_empty():
  var candidates:Array[String]=[]
  for version in ["003","002","001"]:
   var folder:=OS.get_environment("APPDATA").path_join("TheLastHeir"+version)
   for name in ["automation_auto.dat","automation.dat","automation_auto.dat.bak","automation.dat.bak"]:
    var file:=folder.path_join(name)
    if FileAccess.file_exists(file):candidates.append(file)
  candidates.sort_custom(func(a:String,b:String):return FileAccess.get_modified_time(a)>FileAccess.get_modified_time(b))
  for file in candidates:
   if import_previous_campaign(file):return true
  message="이전 버전의 유효한 저장이 없습니다. 현재004 진행은 유지합니다."
  return false
 var state:=SaveData.read_file(path)
 if not state.has("industry") or state.has("memory"):return false
 if not state.has("network"):
  state.network=network_defaults.duplicate(true)
  state.network_view=false
 if not state.has("central"):
  state.central=central_defaults.duplicate(true)
  state.central_view=false
 state.memory=memory_defaults.duplicate(true)
 state.memory_view=false
 if not valid_campaign(state):return false
 if not save_campaign("user://before_import_previous.dat"):return false
 if SaveData.write_file("user://imported_previous.dat",state)!=OK:return false
 if not load_campaign("user://imported_previous.dat"):return false
 message="이전 진행 가져오기 완료. 원본 유지, 기존004는 before_import_previous.dat에 백업. P로 재개하세요."
 return true
