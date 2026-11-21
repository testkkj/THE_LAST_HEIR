extends "res://complete.gd"
var traces_layer:Control
var traces_progress:Label
var traces_cards:Array[PanelContainer]=[]
var traces_titles:Array[Label]=[]
var traces_details:Array[Label]=[]
var traces_actions:Array[Button]=[]
var traces_return:=false
func create_ui() -> void:
 super.create_ui()
 demo_tabs.set_tab_title(0,"로봇")
 demo_tabs.set_tab_title(1,"건설·제작")
 demo_tabs.set_tab_title(2,"진행 목표")
 demo_tabs.set_tab_title(3,"운영")
 # Transport and activation are operating commands, not manufacturing recipes.
 industrial_export.reparent(ops)
 ending_test_button.reparent(operating)
 ending_normal.reparent(operating)
 ending_true.reparent(operating)
 operating.move_child(ending_test_button,0)
 operating.move_child(ending_normal,1)
 operating.move_child(ending_true,2)
 traces_layer=modal_layer(230)
 var panel:=panel_at(traces_layer,Rect2(105,35,940,670))
 var column:=VBoxContainer.new()
 column.add_theme_constant_override("separation",8)
 panel.add_child(column)
 label(column,"남겨진 흔적",27,Color("e6d3a8"))
 traces_progress=label(column,"",14,Color("a9d4d5"))
 var scroll:=ScrollContainer.new()
 scroll.custom_minimum_size=Vector2(900,510)
 scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
 scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 column.add_child(scroll)
 var grid:=GridContainer.new()
 grid.columns=2
 grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 grid.add_theme_constant_override("h_separation",12)
 grid.add_theme_constant_override("v_separation",12)
 scroll.add_child(grid)
 for index in range(6):
  var card:=PanelContainer.new()
  card.custom_minimum_size=Vector2(428,160)
  card.add_theme_stylebox_override("panel",styled(Color("102a37"),Color("385b69"),6))
  grid.add_child(card)
  var box:=VBoxContainer.new()
  box.add_theme_constant_override("separation",7)
  card.add_child(box)
  traces_cards.append(card)
  traces_titles.append(label(box,"",18,Color("e3d1aa")))
  var detail:=label(box,"",14,Color("c3d5d2"))
  detail.custom_minimum_size=Vector2(395,65)
  detail.size_flags_vertical=Control.SIZE_EXPAND_FILL
  traces_details.append(detail)
  var action:=action_button(box,"",trace_action.bind(index))
  action.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  traces_actions.append(action)
 action_button(column,"수첩 닫기 (Esc) · 거점은 계속 운영됩니다",close_traces)
func open_traces() -> void:
 if not event_key.is_empty() or completion_dialog.visible or settings_dialog.visible:return
 close_storage()
 get_viewport().gui_release_focus()
 traces_layer.show()
 refresh_traces()
func close_traces() -> void:
 traces_layer.hide()
func open_memory_records() -> void:
 open_traces()
func open_journey() -> void:
 if traces_layer!=null:traces_layer.hide()
 traces_return=false
 super.open_journey()
func open_trace_construction(index:int) -> void:
 traces_layer.hide()
 traces_return=false
 if index==2:
  super.open_memory_records()
  demo_tabs.current_tab=1
  (plans.get_parent() as ScrollContainer).call_deferred("ensure_control_visible",memory_work)
 else:
  super.open_journey()
  demo_tabs.current_tab=1
  (plans.get_parent() as ScrollContainer).call_deferred("ensure_control_visible",journey_care)
 update_ui()
func trace_action(index:int) -> bool:
 if index not in range(6):return false
 if index<2 and robots.is_empty():return false
 if index==2 and not central.complete:return false
 if index>=3 and memory.stage<3:return false
 if index==2 and memory.stage==3:return false
 if index in [3,4] and journey.answers[index-3]>=0:return false
 if index==5 or index==2 and memory.stage==2 and not memory.built:
  open_trace_construction(index)
  return true
 traces_layer.hide()
 traces_return=true
 if index==0:give_name()
 elif index==1:care_flower()
 elif index==2:open_memory_dialogue()
 else:open_journey_dialogue(index-3)
 if event_key.is_empty():
  traces_return=false
  open_traces()
  return false
 return true
func open_memory_dialogue() -> bool:
 var shown:bool=traces_layer!=null and traces_layer.visible
 if shown:
  traces_layer.hide()
  traces_return=true
 var ok:=super.open_memory_dialogue()
 if shown and not ok:
  traces_return=false
  open_traces()
 return ok
func open_journey_dialogue(topic:int) -> bool:
 var shown:bool=traces_layer!=null and traces_layer.visible
 if shown:
  traces_layer.hide()
  traces_return=true
 var ok:=super.open_journey_dialogue(topic)
 if shown and not ok:
  traces_return=false
  open_traces()
 return ok
func close_dialogue() -> void:
 super.close_dialogue()
 if traces_layer!=null and traces_return and event_key.is_empty():
  traces_return=false
  open_traces()
func load_campaign(path:String="user://automation.dat") -> bool:
 var ok:=super.load_campaign(path)
 if ok and traces_layer!=null:
  traces_layer.hide()
  traces_return=memory.dialog or journey.dialog
 return ok
func refresh_traces() -> void:
 var flags:=humanity_flags()
 var titles:=["01 · 익숙한 호출","02 · 작은 화단","03 · 함께 정한 내일","04 · 한 사람의 일","05 · 명령과 부탁","06 · 돌아올 자리"]
 var unlocked:Array[bool]=[not robots.is_empty(),not robots.is_empty(),central.complete,memory.stage==3,memory.stage==3,memory.stage==3]
 var details:Array[String]=[]
 details.append("반복되던 호출에 작은 변화가 남았습니다.\n"+("이제 그 호출은 조금 다르게 들립니다." if flags[0] else "첫 로봇을 제작한 뒤 대화를 끝까지 읽으세요."))
 details.append("생산에 쓰이지 않아도 남겨둘 작은 화단.\n"+("초기 거점의 화단을 보존했습니다." if flags[1] else "첫 로봇을 제작한 뒤 화단에 관한 대화를 읽으세요."))
 var chapter:="중앙 제어실 재가동 후 세 대화와 생활 공간 정비."
 if central.complete:
  var space_state:="정비 완료" if memory.built else "정비 중" if memory.build_requested else "복구 지시 대기" if memory.answers[1]>=0 else "공간 미선택"
  chapter="대화 %d/3 · %s\n" % [memory.stage,space_state]
  chapter+="기록: "+(["이름과 일상","익명과 일상"][memory.answers[0]] if memory.answers[0]>=0 else "미선택")+" / 공간: "+(["정원","작업 쉼터"][memory.answers[1]] if memory.answers[1]>=0 else "미선택")
  chapter+="\n방침: "+(["생산·최소 비축","여유·비축 우선"][memory.answers[2]] if memory.answers[2]>=0 else "미선택")
  if memory.stage==2 and not memory.built:chapter+="\n건설·제작에서 정비를 진행하세요. 고철6·부품3."
 details.append(chapter)
 details.append("남자의 평범한 점검표를 어떻게 남길지 정합니다.\n"+(["선택: 원문 그대로 보존","선택: 현재의 주석을 추가"][journey.answers[0]] if flags[3] else "‘함께 정한 내일’ 완료 후 대화가 열립니다."))
 details.append("명령이 없는 시간의 제안과 기다림에 관한 기록.\n"+(["선택: 먼저 제안한다","선택: 먼저 묻고 기다린다"][journey.answers[1]] if flags[4] else "‘함께 정한 내일’ 완료 후 대화가 열립니다."))
 var care:="회복실·귀환 신호를 실제로 정비합니다.\n고철8·부품4 / 현장15초."
 if journey.care_done:care="회복실과 귀환 신호를 연결했습니다.\n돌아올 사람을 위한 자리가 남았습니다."
 elif journey.care_paid:care+="\n"+("진행 중 %.1f초" % journey.care_time if journey.care_requested else "중단됨 · 재료와 진행 보존")
 elif memory.stage<3:care+="\n‘함께 정한 내일’ 완료 후 정비할 수 있습니다."
 details.append(care)
 traces_progress.text="모은 흔적 %d/6 · 모두 남기면 귀환 응답을 확인할 준비가 됩니다.\n" % humanity_count()+ ("거점 일시정지 중 · P로 재개할 수 있습니다." if manual_pause else "거점은 계속 운영 중입니다. 대화에 들어가면 시간이 멈춥니다.")
 for index in range(6):
  var state:="완료" if flags[index] else "진행 가능" if unlocked[index] else "잠김"
  traces_titles[index].text=("✓ " if flags[index] else "→ " if unlocked[index] else "□ ")+titles[index]+" · "+state
  traces_details[index].text=details[index]
  var button:Button=traces_actions[index]
  button.disabled=not unlocked[index] or flags[index] and index in [2,3,4]
  button.text="기록 완료" if flags[index] else "대화 읽기"
  if flags[index] and index<2:button.text="기록 다시 읽기"
  if index==2 and memory.stage==2 and not memory.built:button.text="건설·제작에서 공간 정비 확인 →"
  if index==5:button.text="건설·제작에서 귀환 설비 확인 →" if flags[index] else "건설·제작에서 정비 지시 →"
  if not unlocked[index]:button.text="첫 로봇 제작 후" if index<2 else "중앙 제어실 복구 후" if index==2 else "함께 정한 내일 완료 후"
func guide_destination() -> Array:
 if map_view==1 and settlement.carrier and equipment.worker_ready and not settlement.assigned:return ["로봇 · 첫 회수지 배정",0]
 if memory.stage==3 and journey_view and finale.ready:return ["운영 · 결말 확인",3] if ending.test_done else ["운영 · 자율 가동시험",3]
 if memory.stage<3 and central.complete:
  if memory.stage==2 and not memory.built:return ["건설·제작 · 공간 정비",1]
  return ["남겨진 흔적 · 기록 수첩",2]
 if industry_view and not network_view and not central_view and industry.complete and not industry.export_enabled:return ["로봇 · 지원 운송",0]
 var destination:=super.guide_destination()
 destination[0]=str(destination[0]).replace("제작","건설·제작")
 return destination
func show_next_action() -> void:
 if map_view==1 and settlement.carrier and equipment.worker_ready and not settlement.assigned:
  demo_tabs.current_tab=0
  (ops.get_parent() as ScrollContainer).call_deferred("ensure_control_visible",field_work_buttons[0])
  return
 if memory.stage==3:
  open_journey()
  demo_tabs.current_tab=int(guide_destination()[1])
  if finale.ready:
   (operating.get_parent() as ScrollContainer).call_deferred("ensure_control_visible",ending_normal if ending.test_done else ending_test_button)
 elif central.complete:
  if memory.stage==2 and not memory.built:open_trace_construction(2)
  else:open_traces()
 else:super.show_next_action()
func update_ui() -> void:
 if ui_batch_active:return
 ui_batch_active=true
 refresh_interface()
 ui_publish()
func refresh_interface() -> void:
 super.update_ui()
 if traces_layer==null:return
 ui_set(memory_button,"visible",true)
 memory_button.text="남겨진 흔적 · %d/6" % humanity_count()
 journey_button.text="최종 재건"
 ui_set(record_heading,"visible",false)
 for node in record_buttons:ui_set(node,"visible",false)
 ui_set(name_event_button,"visible",false)
 ui_set(flower_event_button,"visible",false)
 ui_set(memory_talk,"visible",false)
 for node in journey_talks:ui_set(node,"visible",false)
 for column in [ops,plans,projects,operating]:
  for node in column.get_children():
   if node is Button and (node.text.begins_with("초기 거점 기록") or node.text=="대화 시작 / 이어서 읽기"):ui_set(node,"visible",false)
   if node is Label and node.text.begins_with("기록은 선택한 답의 선악"):ui_set(node,"visible",false)
 if memory_view:
  if not memory.built and not memory.build_requested and not memory.funded:memory_work.text="생활 공간 복구 지시 · 고철6 / 부품3"
  memory_record.text="생활 공간 복구 목표\n\n"+memory_next()+"\n\n대화와 선택 기록은 ‘남겨진 흔적’ 수첩에서 볼 수 있습니다. 실제 정비 중단·재개는 건설·제작에서 지시합니다."
 if journey_view:
  ui_set(ending_test_button,"visible",finale.ready)
  ui_set(ending_normal,"visible",ending.test_done)
  ui_set(ending_true,"visible",ending.test_done)
  journey_info.text="최종 재건 목표\n\n"+("✓ " if finale.started else "□ ")+"재건 착수\n"+("✓ " if finale.built[0] else "□ ")+"자율 전력망 복구\n"+("✓ " if finale.built[1] else "□ ")+"자율 제어망 복구\n"+("✓ " if ending.test_done else "□ ")+"자율 가동시험\n\n현재: "+journey_next()+"\n\n관련 기록과 귀환 준비는 ‘남겨진 흔적’ 수첩에서 확인하세요.\n가동시험과 결말 확인은 운영에서 진행합니다."
  ending_true.text="귀환 응답 확인" if humanity_count()==6 else "귀환 준비 · 남겨진 흔적 %d/6" % humanity_count()
 if traces_layer.visible:refresh_traces()
func _unhandled_input(event:InputEvent) -> void:
 if traces_layer!=null and traces_layer.visible:
  if event is InputEventKey and event.pressed and not event.echo:
   if event.keycode==KEY_ESCAPE:close_traces()
   elif event.keycode==KEY_P:
    manual_pause=not manual_pause
    refresh_traces()
   get_viewport().set_input_as_handled()
  return
 super._unhandled_input(event)

func memory_next() -> String:
 if memory.stage==2 and not memory.built and not memory.build_requested and not memory.funded:return "건설·제작 → 생활 공간 복구 지시"
 return super.memory_next().replace("기록 → 대화", "남겨진 흔적 → 대화")

func memory_options(index:int) -> Array[String]:
 if index==1:return ["작은 정원을 선택한다\n복구는 건설·제작에서 지시","작업 쉼터를 선택한다\n복구는 건설·제작에서 지시"]
 return super.memory_options(index)
func choose_memory(index:int) -> bool:
 var stage_before:int=memory.stage
 var ok:=super.choose_memory(index)
 if ok and stage_before==1:
  memory.build_requested=false
  message="생활 공간을 선택했습니다. 건설·제작에서 복구를 지시하면 자원을 사용합니다."
  update_ui()
 return ok

func demo_next_goal() -> String:
 if map_view==1 and settlement.carrier and equipment.worker_ready and not settlement.assigned:return "로봇 → 첫 회수지 배정 · 가까운 폐허 또는 먼 폐허"
 return super.demo_next_goal()
