extends "res://finale.gd"
var ending:Dictionary={"started":false,"time":30.0,"test_done":false,"open":false,"pending":"","page":0,"pause_before":false,"human_before":false,"normal_seen":false,"true_seen":false,"last":""}
var ending_defaults:Dictionary=ending.duplicate(true)
var ending_layer:Control
var ending_title:Label
var ending_text:Label
var ending_pictures:Array[TextureRect]=[]
var ending_next:Button
var ending_controls:HBoxContainer
var ending_test_button:Button
var ending_normal:Button
var ending_true:Button
func _ready() -> void:
 super._ready()
 if "--finale" in OS.get_cmdline_user_args():call_deferred("start_finale_test")
 if "--ending" in OS.get_cmdline_user_args():call_deferred("start_ending_test")
func create_ui() -> void:
 super.create_ui()
 ending_test_button=action_button(plans,"자율 가동시험 시작 · 30초",start_autonomy)
 plans.move_child(ending_test_button,0)
 journey_nodes.append(ending_test_button)
 ending_normal=action_button(projects,"일반 엔딩 · 독립 운영",show_ending.bind("normal"))
 journey_nodes.append(ending_normal)
 ending_true=action_button(projects,"귀환 응답 확인 · 남겨진 흔적100%",show_ending.bind("true"))
 journey_nodes.append(ending_true)
 ending_layer=modal_layer(240)
 var panel:=panel_at(ending_layer,Rect2(130,65,890,610))
 var column:=VBoxContainer.new()
 column.add_theme_constant_override("separation",12)
 panel.add_child(column)
 ending_title=label(column,"",29,Color("e6d2a4"))
 ending_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 var picture_row:=HBoxContainer.new()
 picture_row.alignment=BoxContainer.ALIGNMENT_CENTER
 picture_row.add_theme_constant_override("separation",80)
 column.add_child(picture_row)
 for index in range(2):
  var portrait:=TextureRect.new()
  portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
  portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
  portrait.custom_minimum_size=Vector2(240,260)
  picture_row.add_child(portrait)
  ending_pictures.append(portrait)
 ending_text=label(column,"",19,Color("d7e4e1"))
 ending_text.custom_minimum_size=Vector2(840,150)
 ending_text.size_flags_vertical=Control.SIZE_EXPAND_FILL
 ending_controls=HBoxContainer.new()
 column.add_child(ending_controls)
 ending_next=action_button(ending_controls,"다음",advance_ending)
 ending_next.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 action_button(ending_controls,"잠시 돌아가기",close_ending)
func start_autonomy() -> bool:
 if not finale.ready or ending.started or not event_key.is_empty():return false
 ending.started=true
 ending.human_before=human_active
 human_active=false
 manual_pause=false
 message="연구자가 별관에서 휴식하는 동안30초 자율 가동을 점검합니다. 생산·운송은 계속됩니다."
 return true
func industry_step(step:float) -> void:
 super.industry_step(step)
 if ending.started and not ending.test_done:
  ending.time=maxf(0,ending.time-step)
  if ending.time<=0:
   ending.test_done=true
   message="자율 가동시험 완료. 운영에서 결말을 확인하세요. 놓친 기록도 계속 진행할 수 있습니다."
func show_ending(kind:String) -> bool:
 if kind not in ["normal","true"] or not ending.test_done or kind=="true" and humanity_count()<6 or not event_key.is_empty() or storage_layer.visible or settings_dialog.visible or completion_dialog.visible:return false
 if ending.pending!=kind:ending.page=0
 ending.pending=kind
 ending.pause_before=manual_pause
 ending.open=true
 manual_pause=true
 event_key="ending"
 ending_layer.show()
 refresh_ending()
 return true
func refresh_ending() -> void:
 var true_end:bool=ending.pending=="true"
 ending_title.text=("진엔딩 · 돌아온 자리" if true_end else "일반 엔딩 · 독립 운영")+" · %d/3" % [ending.page+1]
 for index in range(2):
  if resident_sprites.size()==2:ending_pictures[index].texture=resident_sprites[index]
  ending_pictures[index].visible=true_end or index==1
 var text:Array[String]
 if true_end:
  text=["별관의 귀환 신호가 연결됐다.\n남자는 회복실의 문을 열고, 자신이 남겨 둔 자리로 돌아왔다.\nAI는 생산 보고 대신 먼저 그의 이름을 불렀다.","남자: ‘나는 세상을 바꿀 만한 사람은 아니었어.’\nAI: ‘당신이 남긴 작은 일들 덕분에, 저는 돌아갈 곳을 기억했습니다.’\n두 존재는 다시 같은 공간에서 내일의 일을 정했다.","THE LAST HEIR\n남겨진 흔적 기록6/6 · 자율 거점 재건 완료\n\n위대한 업적 대신, 서로를 잊지 않은 기록이 남았다.\n거점은 계속 운영할 수 있습니다."]
 else:
  text=["연구자가 별관에서 쉬는 동안, 거점은 처음으로 지시 없이 한 주기를 마쳤다.\n회수품은 운반되고 부품은 만들어졌다.\nAI는 빈 작업실에 다음 보고를 남겼다.","AI: ‘운영은 안정적입니다. 다음 지시가 없어도 유지하겠습니다.’\n별관과의 귀환 연락에는 아직 확인하지 못한 기록이 남아 있었다.\nAI는 문을 닫지 않은 채 작업을 이어갔다.","THE LAST HEIR\n자율 거점 재건 완료 · 독립 운영\n\n놓친 남겨진 흔적 기록과 귀환 준비는 계속 진행할 수 있습니다.\n모두 마친 뒤 귀환 응답을 확인하면 다른 결말에 도달합니다."]
 ending_text.text=text[ending.page]
 ending_next.text="기록하고 계속 운영" if ending.page==2 else "다음"
func advance_ending() -> void:
 if not ending.open:return
 if ending.page<2:
  ending.page+=1
  refresh_ending()
  return
 if ending.pending=="true":
  ending.true_seen=true
  human_active=ending.human_before
 else:ending.normal_seen=true
 ending.last=ending.pending
 ending.pending=""
 ending.page=0
 close_ending()
 message="진엔딩을 기록했습니다. 함께 거점을 계속 운영할 수 있습니다." if ending.true_seen else "일반 엔딩을 기록했습니다. 남은 기록을 이어가거나 새로 시작할 수 있습니다."
 save_campaign("user://automation_auto.dat")
func close_ending() -> void:
 ending.open=false
 ending_layer.hide()
 if event_key=="ending":event_key=""
 manual_pause=ending.pause_before
 update_ui()
func simulation_step(delta:float) -> void:
 if ending.open:return
 super.simulation_step(delta)
func start_human() -> void:
 if ending.started and not ending.true_seen:
  message="연구자는 별관에서 쉬고 있습니다. 거점은 로봇이 운영합니다."
  return
 super.start_human()
func paint_people() -> void:
 if not ending.started or ending.true_seen:
  super.paint_people()
  return
 if resident_sprites.size()==2:draw_texture_rect(resident_sprites[1],resident_rect(1),false)
 text_at(AI_FEET+Vector2(-18,20),"AI · 자율 운영",12,Color("bbdfdf"))
 text_at(HUMAN_FEET+Vector2(-40,20),"연구자: 별관 휴식 중",11,Color("c8ccb9"))
func journey_next() -> String:
 if not finale.ready:return super.journey_next()
 if not ending.started:return "운영 → 자율 가동시험 시작"
 if not ending.test_done:return "자율 가동시험 %.1f초 · 연구자 별관 휴식" % ending.time
 if ending.true_seen:return "진엔딩 기록 완료 · 거점 계속 운영 / 새 게임"
 if ending.normal_seen:return "일반 엔딩 완료 · 기록6/6을 모아 귀환 응답 확인"
 return "운영 → 독립 운영 / 귀환 응답 확인"
func guide_destination() -> Array:
 if journey_view and finale.ready:return ["목표 · 결말 확인",2] if ending.test_done else ["제작 · 자율 가동시험",1]
 return super.guide_destination()
func update_ui() -> void:
 super.update_ui()
 if ending_test_button==null:return
 if not journey_view:return
 ui_set(ending_test_button,"disabled",not finale.ready or ending.started)
 ending_test_button.text="✓ 자율 가동시험 완료" if ending.test_done else "자율 가동시험 %.1f초" % ending.time if ending.started else "자율 가동시험 시작 · 30초"
 ui_set(ending_normal,"disabled",not ending.test_done)
 ui_set(ending_true,"disabled",not ending.test_done or humanity_count()<6)
 ending_true.text="귀환 응답 확인 · 진엔딩" if humanity_count()==6 else "귀환 준비 미완료 · 기록%d/6" % humanity_count()
 demo_goal.text=journey_next()
func _unhandled_input(event:InputEvent) -> void:
 if ending.open:
  if event is InputEventKey and event.pressed and not event.echo:
   if event.keycode==KEY_ESCAPE:close_ending()
   elif event.keycode in [KEY_ENTER,KEY_SPACE]:advance_ending()
   get_viewport().set_input_as_handled()
  return
 super._unhandled_input(event)
func iteration_fields() -> Array[String]:
 var fields:=super.iteration_fields()
 fields.append("ending")
 return fields
func upgrade_continuation_state(state:Dictionary) -> Dictionary:
 state=super.upgrade_continuation_state(state)
 if not state.has("ending"):state.ending=ending_defaults.duplicate(true)
 return state
func load_campaign(path:String="user://automation.dat") -> bool:
 var ok:=super.load_campaign(path)
 if ok:
  ending_layer.visible=ending.open
  if ending.open:
   event_key="ending"
   manual_pause=true
   refresh_ending()
  elif event_key=="ending":event_key=""
  update_ui()
 return ok
func valid_campaign(state:Dictionary) -> bool:
 if not super.valid_campaign(state) or not state.has("ending") or not state.ending is Dictionary:return false
 var e:Dictionary=state.ending
 if not e.has_all(ending_defaults.keys()):return false
 for key in ["started","test_done","open","pause_before","human_before","normal_seen","true_seen"]:
  if not e[key] is bool:return false
 if not e.page is int or e.page not in [0,1,2] or not e.pending is String or e.pending not in ["","normal","true"] or not e.last is String or e.last not in ["","normal","true"]:return false
 if not SaveData.number_between(e.time,0,30):return false
 if e.started and not state.finale.ready or e.test_done and not e.started:return false
 if e.test_done and e.time!=0 or (e.open or e.normal_seen or e.true_seen) and not e.test_done:return false
 var complete:bool=state.named_robot and state.flower_saved and state.memory.stage==3 and state.journey.answers[0]>=0 and state.journey.answers[1]>=0 and state.journey.care_done
 if (e.pending=="true" or e.true_seen) and not complete:return false
 if e.open and (e.pending.is_empty() or state.memory.dialog or state.journey.dialog):return false
 if e.last=="normal" and not e.normal_seen or e.last=="true" and not e.true_seen:return false
 return true
func start_finale_test() -> void:
 if load_campaign("res://finale_basic.dat"):
  continue_demo()
  manual_pause=false
  open_journey()
  demo_tabs.current_tab=1
func start_ending_test() -> void:
 if load_campaign("res://finale_ready_basic.dat"):
  continue_demo()
  manual_pause=false
  open_journey()
  demo_tabs.current_tab=1
