extends "res://memory.gd"
const CARE_SITE:=Rect2(300,180,160,100)
const CARE_POINT:=Vector2(380,340)
var journey:Dictionary={"answers":[-1,-1],"dialog":false,"topic":0,"page":0,"pause_before":false,"care_requested":false,"care_paid":false,"care_time":15.0,"care_done":false,"spent_ore":0,"spent_parts":0}
var journey_defaults:Dictionary=journey.duplicate(true)
var journey_view:=false
var journey_button:Button
var journey_nodes:Array[Node]=[]
var journey_talks:Array[Button]=[]
var journey_care:Button
var journey_info:Label
var journey_status:Label
var journey_choices:HBoxContainer
var journey_choice_buttons:Array[Button]=[]
func _ready() -> void:
 super._ready()
 if "--journey" in OS.get_cmdline_user_args():call_deferred("start_journey_test")
func create_ui() -> void:
 super.create_ui()
 for node in journal.get_children():
  if node is Button and node.text.contains("진행 가져오기") and not node.text.contains("실험"):node.text="이전 본편 진행 가져오기 · 현재 진행 별도 백업"
 journey_button=action_button(demo_tabs.get_parent(),"재건 계획 · 남겨진 기록",open_journey)
 demo_tabs.get_parent().move_child(journey_button,demo_tabs.get_index())
 journey_info=label(projects,"",15,Color("e2d2b0"))
 journey_nodes.append(journey_info)
 for index in range(2):
  var button:=action_button(projects,"",open_journey_dialogue.bind(index))
  journey_talks.append(button)
  journey_nodes.append(button)
 var name_record:=action_button(projects,"초기 거점 기록 · 익숙한 호출",give_name)
 journey_nodes.append(name_record)
 var flower_record:=action_button(projects,"초기 거점 기록 · 작은 화단",care_flower)
 journey_nodes.append(flower_record)
 journey_care=action_button(plans,"회복실·귀환 신호 정비 예약 · 고철8 / 부품4",toggle_journey_care)
 journey_nodes.append(journey_care)
 var care_info:=label(plans,"연구자의 휴식과 귀환 연락을 위한 설비입니다.\n11 복구 로봇이 현장에 도착한 뒤15초간 정비합니다.\n중단하면 자재와 진행을 보존합니다.",15,Color("c3d8d5"))
 journey_nodes.append(care_info)
 journey_status=label(ops,"",15,Color("c5dcd7"))
 journey_nodes.append(journey_status)
 var summary:=label(operating,"기록은 선택한 답의 선악을 채점하지 않습니다.\n초기 두 기록·복원 기록1장·후속 두 대화·귀환 준비, 여섯 가지를 모두 마치면 남겨진 흔적 기록100%입니다.\n\n진행 중에 놓친 기록은 이 화면에서 다시 찾을 수 있습니다.",15,Color("c4d8d6"))
 journey_nodes.append(summary)
 var column:=dialogue_text.get_parent()
 journey_choices=HBoxContainer.new()
 journey_choices.add_theme_constant_override("separation",12)
 column.add_child(journey_choices)
 for index in range(2):
  var choice:=action_button(journey_choices,"",choose_journey.bind(index))
  choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  choice.custom_minimum_size=Vector2(0,58)
  choice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  journey_choice_buttons.append(choice)
 journey_choices.hide()
func open_journey() -> void:
 if memory.stage<3:return
 super.switch_central()
 journey_view=true
 demo_tabs.current_tab=2
 update_ui()
 queue_redraw()
func open_memory_records() -> void:
 journey_view=false
 super.open_memory_records()
func switch_central() -> void:
 journey_view=false
 super.switch_central()
func switch_network() -> void:
 journey_view=false
 super.switch_network()
func switch_industry() -> void:
 journey_view=false
 super.switch_industry()
func switch_map(index:int) -> void:
 journey_view=false
 super.switch_map(index)
func humanity_flags() -> Array[bool]:
 return [named_robot,flower_saved,memory.stage==3,journey.answers[0]>=0,journey.answers[1]>=0,journey.care_done]
func humanity_count() -> int:
 var count:=0
 for flag in humanity_flags():count+=int(flag)
 return count
func journey_lines(topic:int) -> Array[Dictionary]:
 if topic==0:return [
  {"speaker":0,"text":"기록을 정리하다 보니, 내가 고쳐 쓴 점검표도 남아 있네. 논문 한 편 쓴 적 없는데 이런 건 남았구나."},
  {"speaker":1,"text":"누군가 다음 근무를 시작할 수 있도록 남긴 기록입니다. 새로 만든 설계도와 같은 곳에 보관해도 될까요?"},
  {"speaker":0,"text":"대단한 업적처럼 꾸미지는 말자. 그렇다고 없었던 일로 만들 필요도 없겠지."}]
 return [
  {"speaker":1,"text":"복구 로봇의 대기 시간이 늘었습니다. 생산이 필요하지 않을 때에는 무엇을 하도록 할까요?"},
  {"speaker":0,"text":("정원에도 손이 가는 일이 있겠지." if memory.answers[1]==0 else "쉼터의 공구도 누군가는 돌봐야겠지.")+" 명령이 없다고 아무것도 남지 않는 건 아니야."},
  {"speaker":1,"text":"작업을 스스로 제안하도록 할지, 먼저 묻고 기다리도록 할지 함께 정하겠습니다."}]
func open_journey_dialogue(topic:int) -> bool:
 if memory.stage<3 or topic not in [0,1] or journey.answers[topic]>=0 or journey.dialog or memory.dialog or not event_key.is_empty() or completion_dialog.visible or storage_layer.visible or settings_dialog.visible:return false
 if journey.topic!=topic:journey.page=0
 journey.topic=topic
 journey.pause_before=manual_pause
 journey.dialog=true
 manual_pause=true
 event_key="journey"
 event_lines=journey_lines(topic)
 event_index=journey.page
 get_viewport().gui_release_focus()
 dialogue_layer.show()
 refresh_dialogue()
 return true
func refresh_dialogue() -> void:
 if not journey.dialog:
  if journey_choices!=null:journey_choices.hide()
  super.refresh_dialogue()
  return
 memory_choices.hide()
 var line:Dictionary=journey_lines(journey.topic)[journey.page]
 dialogue_badge.text="후속 기록 · %s · %d/3 · 작업 일시정지" % ["한 사람의 일" if journey.topic==0 else "명령과 부탁",journey.page+1]
 dialogue_speaker.text="남자" if line.speaker==0 else "AI"
 dialogue_text.text=line.text
 dialogue_next.visible=journey.page<2
 journey_choices.visible=journey.page==2
 memory_save.show()
 var options:Array=["점검표를 당시 모습 그대로 남긴다","지금의 주석을 붙여 함께 남긴다"] if journey.topic==0 else ["안전한 범위의 작업을 먼저 제안하게 한다","새로운 작업은 먼저 묻고 기다리게 한다"]
 for index in range(2):
  journey_choice_buttons[index].text=options[index]
  portraits[index].modulate=Color.WHITE if index==line.speaker else Color("657780")
func advance_dialogue() -> void:
 if not journey.dialog:
  super.advance_dialogue()
  return
 journey.page=mini(2,journey.page+1)
 event_index=journey.page
 refresh_dialogue()
func choose_journey(index:int) -> bool:
 if index not in [0,1] or not journey.dialog or journey.page!=2 or journey.answers[journey.topic]>=0:return false
 journey.answers[journey.topic]=index
 close_dialogue()
 journey.page=0
 message="후속 기록을 남겼습니다. 남겨진 흔적 수첩에서 남은 기록과 귀환 준비를 확인하세요."
 update_ui()
 return true
func close_dialogue() -> void:
 if not journey.dialog:
  super.close_dialogue()
  return
 journey.dialog=false
 event_key=""
 event_lines.clear()
 dialogue_layer.hide()
 journey_choices.hide()
 memory_save.hide()
 dialogue_next.show()
 manual_pause=journey.pause_before
 update_ui()
func cancel_dialogue() -> void:
 if journey.dialog:
  close_dialogue()
  message="읽던 위치를 기억합니다. 후속 기록에서 이어갈 수 있습니다."
 else:super.cancel_dialogue()
func save_memory_dialogue() -> bool:
 return save_campaign("user://automation.dat") if journey.dialog else super.save_memory_dialogue()
func simulation_step(delta:float) -> void:
 if journey.dialog:return
 super.simulation_step(delta)
func toggle_journey_care() -> bool:
 if memory.stage<3 or journey.care_done:return false
 journey.care_requested=not journey.care_requested
 rebuild_central_grid()
 return true
func industry_step(step:float) -> void:
 super.industry_step(step)
 if not journey.care_requested or journey.care_done:return
 if not journey.care_paid:
  if stored_scrap<8 or stored_parts<4:return
  stored_scrap-=8
  stored_parts-=4
  spent_scrap+=8
  spent_parts+=4
  journey.spent_ore=8
  journey.spent_parts=4
  journey.care_paid=true
 if not move_central(CARE_POINT,step):return
 journey.care_time=maxf(0,journey.care_time-step)
 if journey.care_time<=0:
  journey.care_done=true
  journey.care_requested=false
  message="회복실과 귀환 연락 설비를 정비했습니다. 돌아올 사람을 위한 자리가 남았습니다."
func parts_target() -> int:
 return maxi(super.parts_target(),6) if journey.care_requested and not journey.care_paid else super.parts_target()
func warehouse_target() -> int:
 return maxi(super.warehouse_target(),12) if journey.care_requested and not journey.care_paid else super.warehouse_target()
func scrap_reserve() -> int:
 return maxi(super.scrap_reserve(),8) if journey.care_requested and not journey.care_paid else super.scrap_reserve()
func rebuild_central_grid() -> void:
 super.rebuild_central_grid()
 if not (journey.care_requested or journey.care_paid):return
 for x in range(18):
  for y in range(3,17):
   if CARE_SITE.has_point(cell_center(Vector2i(x,y))):central_grid.set_point_solid(Vector2i(x,y),true)
func journey_next() -> String:
 if humanity_count()==6:return "남겨진 흔적 기록100% · 귀환을 위한 준비 완료"
 return "후속 기록과 귀환 준비 · 남겨진 흔적 기록 %d/6" % humanity_count()
func guide_destination() -> Array:
 if journey_view:return ["목표 · 후속 기록",2]
 if memory.stage==3:return ["재건 계획 · 남겨진 기록",2]
 return super.guide_destination()
func show_next_action() -> void:
 if memory.stage==3:open_journey()
 else:super.show_next_action()
func update_ui() -> void:
 super.update_ui()
 if journey_button==null:return
 ui_set(journey_button,"visible",memory.stage==3)
 for node in journey_nodes:ui_set(node,"visible",journey_view)
 if not journey_view:return
 for column in [ops,plans,projects,operating]:
  for node in column.get_children():ui_set(node,"visible",false)
 for node in journey_nodes:ui_set(node,"visible",true)
 var flags:=humanity_flags()
 var names:=["익숙한 호출","작은 화단","복원 기록1장","한 사람의 일","명령과 부탁","회복실·귀환 신호"]
 journey_info.text="남겨진 기록 · 남겨진 흔적 %d/6 (%d%%)\n\n" % [humanity_count(),humanity_count()*100/6]
 for index in range(6):journey_info.text+=("✓ " if flags[index] else "□ ")+names[index]+"\n"
 journey_info.text+="\n점검표: "+(["원문 보존","현재의 주석 추가"][journey.answers[0]] if journey.answers[0]>=0 else "미기록")+"\n작업 제안: "+(["먼저 제안","먼저 질문"][journey.answers[1]] if journey.answers[1]>=0 else "미기록")+"\n\n기록을 남기는 답은 어느 쪽이든 인정됩니다.\n놓친 초기 기록도 아래에서 이어갈 수 있습니다."
 for index in range(2):
  journey_talks[index].text=("✓ " if journey.answers[index]>=0 else "대화 → ")+["한 사람의 일","명령과 부탁"][index]
  ui_set(journey_talks[index],"disabled",journey.answers[index]>=0)
 journey_care.text="✓ 회복실·귀환 신호 정비 완료" if journey.care_done else "귀환 설비 정비 중단" if journey.care_requested else "귀환 설비 정비 재개" if journey.care_paid else "회복실·귀환 신호 정비 예약 · 고철8 / 부품4"
 ui_set(journey_care,"disabled",journey.care_done)
 journey_status.text="11 귀환 설비 정비\n물자 고철%d / 부품%d\n현장 작업 %.1f초 남음\n\n후속 대화와 귀환 준비는 재건 후에도 이어갈 수 있습니다." % [journey.spent_ore,journey.spent_parts,journey.care_time]
 demo_goal.text=journey_next()
 demo_info.text="최종 재건 준비 · 남겨진 기록"
 demo_progress.max_value=6
 demo_progress.value=humanity_count()
 next_action_button.text="안내 → "+guide_destination()[0]
func paint_central_environment() -> void:
 super.paint_central_environment()
 if not (journey.care_requested or journey.care_paid):return
 paint_piece(3,Vector2(380,300),Vector2(130,110),Color.WHITE if journey.care_done else Color("819495"))
 paint_tag("회복실·귀환 신호","연결 완료" if journey.care_done else "정비 중 / 물자 대기",Vector2(315,150),Color("a8d6d7"))
func _unhandled_input(event:InputEvent) -> void:
 if journey.dialog:
  if event is InputEventKey and event.pressed and not event.echo:
   if event.keycode==KEY_ESCAPE:cancel_dialogue()
   elif event.keycode in [KEY_ENTER,KEY_SPACE]:advance_dialogue()
   get_viewport().set_input_as_handled()
  return
 super._unhandled_input(event)
func iteration_fields() -> Array[String]:
 var fields:=super.iteration_fields()
 fields.append_array(["journey","journey_view"])
 return fields
func load_campaign(path:String="user://automation.dat") -> bool:
 var ok:=super.load_campaign(path)
 if ok:
  if journey.dialog:
   event_key="journey"
   event_lines=journey_lines(journey.topic)
   event_index=journey.page
   manual_pause=true
   dialogue_layer.show()
   refresh_dialogue()
  elif journey_choices!=null:journey_choices.hide()
  update_ui()
 return ok
func valid_campaign(state:Dictionary) -> bool:
 if not super.valid_campaign(state) or not state.has("journey") or not state.journey is Dictionary or not state.has("journey_view") or not state.journey_view is bool:return false
 var j:Dictionary=state.journey
 if not j.has_all(journey_defaults.keys()):return false
 for key in ["dialog","pause_before","care_requested","care_paid","care_done"]:
  if not j[key] is bool:return false
 if not j.topic is int or j.topic not in [0,1] or not j.page is int or j.page not in [0,1,2]:return false
 if not j.answers is Array or j.answers.size()!=2:return false
 for answer in j.answers:
  if not answer is int or answer not in [-1,0,1]:return false
 if (j.answers!=[-1,-1] or j.dialog or j.care_requested or j.care_paid or state.journey_view) and state.memory.stage<3:return false
 if state.journey_view and (not state.central_view or state.memory_view):return false
 if j.dialog and (state.memory.dialog or j.answers[j.topic]>=0):return false
 if j.care_done and not j.care_paid or j.care_done and j.care_requested:return false
 if not SaveData.number_between(j.care_time,0,15):return false
 if not j.spent_ore is int or not j.spent_parts is int or j.spent_ore!=8*int(j.care_paid) or j.spent_parts!=4*int(j.care_paid):return false
 if j.spent_ore+state.memory.spent_ore+state.central.spent_ore+state.network.spent_ore+state.industry.spent_ore+state.equipment.spent_ore+state.development.spent_ore>state.spent_scrap:return false
 if j.spent_parts+state.memory.spent_parts+state.central.spent_parts+state.network.spent_parts+state.industry.spent_parts+state.equipment.spent_parts+state.development.spent_parts+state.frontier.base_parts>state.spent_parts:return false
 return true
func start_journey_test() -> void:
 if load_campaign("res://journey_start.dat"):
  continue_demo()
  open_journey()
 else:message="후속 기록 테스트 자료가 없습니다. 복원 기록부터 진행하세요."
func upgrade_continuation_state(state:Dictionary) -> Dictionary:
 if not state.has("network"):
  state.network=network_defaults.duplicate(true)
  state.network_view=false
 if not state.has("central"):
  state.central=central_defaults.duplicate(true)
  state.central_view=false
 if not state.has("memory"):
  state.memory=memory_defaults.duplicate(true)
  state.memory_view=false
 if not state.has("journey"):
  state.journey=journey_defaults.duplicate(true)
  state.journey_view=false
 return state
func import_previous_campaign(path:String="") -> bool:
 if path.is_empty():
  var candidates:Array[String]=[]
  var version:int=int(str(ProjectSettings.get_setting("application/config/custom_user_dir_name")).right(3))
  for number in range(version-1,0,-1):
   var folder:=OS.get_environment("APPDATA").path_join("TheLastHeir%03d" % number)
   for name in ["automation_auto.dat","automation.dat","automation_auto.dat.bak","automation.dat.bak"]:
    var file:=folder.path_join(name)
    if FileAccess.file_exists(file):candidates.append(file)
  candidates.sort_custom(func(a:String,b:String):return FileAccess.get_modified_time(a)>FileAccess.get_modified_time(b))
  for file in candidates:
   if import_previous_campaign(file):return true
  message="이전 본편의 유효한 저장이 없습니다. 현재 진행은 유지합니다."
  return false
 var state:=SaveData.read_file(path)
 if not state.has("industry"):return false
 state=upgrade_continuation_state(state)
 if not valid_campaign(state):return false
 if not save_campaign("user://before_import_previous.dat"):return false
 if SaveData.write_file("user://imported_previous.dat",state)!=OK:return false
 if not load_campaign("user://imported_previous.dat"):return false
 message="이전 진행 가져오기 완료. 원본 유지, 현재 진행 별도 백업. P로 재개하세요."
 return true
