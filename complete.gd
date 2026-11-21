extends "res://ending.gd"
var title_layer:Control
var title_continue:Button
var title_status:Label
var fresh_state:Dictionary={}
func _ready() -> void:
 super._ready()
 fresh_state=campaign_snapshot().duplicate(true)
 if not get_tree().root.has_meta("test_no_auto_save"):
  get_tree().auto_accept_quit=false
  get_tree().root.close_requested.connect(quit_complete)
 var direct:=false
 for arg in OS.get_cmdline_user_args():
  if arg in ["--region02","--region03","--network","--central","--memory","--journey","--finale","--ending"]:direct=true
 if not get_tree().root.has_meta("test_no_auto_save") and not direct:call_deferred("show_title")
func create_ui() -> void:
 super.create_ui()
 action_button(journal,"저장하고 타이틀로",return_to_title)
 for action in [["03 산업 생산 조정으로 →",open_central_production],["공급망 충전팩 운송으로 →",open_central_power]]:
  var button:=action_button(operating,action[0],action[1])
  journey_nodes.append(button)
 title_layer=modal_layer(300)
 var panel:=panel_at(title_layer,Rect2(290,90,570,560))
 var column:=VBoxContainer.new()
 column.add_theme_constant_override("separation",15)
 panel.add_child(column)
 var title:=label(column,"THE LAST HEIR",42,Color("e6d4aa"))
 title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 var sub:=label(column,"마지막 연구자와 불완전한 AI\n폐허에서 다시 시작하는 작은 문명",19,Color("a6d7d8"))
 sub.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 spacing(column,18)
 action_button(column,"처음부터",start_from_beginning)
 title_continue=action_button(column,"이어하기",resume_latest)
 action_button(column,"이전 본편 진행 가져오기",import_from_title)
 action_button(column,"게임 종료",quit_complete)
 title_status=label(column,"",14,Color("b7d3cd"))
 var ending_title_button:=action_button(ending_controls,"타이틀로",ending_to_title)
 ending_title_button.tooltip_text="마지막 장면에서는 결말을 기록하고 타이틀로 돌아갑니다."
func save_candidates() -> Array[String]:
 var files:Array[String]=[]
 for path in ["user://automation_auto.dat","user://automation.dat","user://automation_auto.dat.bak","user://automation.dat.bak"]:
  if FileAccess.file_exists(path):files.append(path)
 files.sort_custom(func(a:String,b:String):return resume_stamp(a)>resume_stamp(b))
 return files
func show_title() -> void:
 if not event_key.is_empty():return
 manual_pause=true
 title_layer.show()
 var available:=false
 for path in save_candidates():
  if valid_campaign(SaveData.read_file(path)):
   available=true
   break
 title_continue.disabled=not available
 title_status.text="저장된 진행을 이어가거나 새로 시작할 수 있습니다." if available else "남자를 클릭해 첫 회수 작업을 시작하고, 거점을 재건하세요."
func start_from_beginning() -> bool:
 if fresh_state.is_empty():return false
 if elapsed>0:
  var backup:="user://before_new_game_%d_%d.dat" % [Time.get_unix_time_from_system(),Time.get_ticks_usec()]
  if not save_campaign(backup):
   title_status.text="진행을 백업하지 못해 새 시작을 중단했습니다."
   return false
 if not load_campaign("res://new_game.dat"):
  title_status.text="새 게임 자료를 읽지 못했습니다. 현재 진행을 유지합니다."
  return false
 title_layer.hide()
 manual_pause=false
 completion_dialog.hide()
 storage_layer.hide()
 settings_dialog.hide()
 event_key=""
 get_viewport().gui_release_focus()
 message="남자를 클릭해 첫 회수 작업을 시작하세요."
 return true
func resume_latest() -> bool:
 for path in save_candidates():
  if load_campaign(path):
   title_layer.hide()
   manual_pause=memory.dialog or journey.dialog or ending.open
   return true
 title_status.text="읽을 수 있는 저장이 없습니다. 현재 진행은 유지됩니다."
 return false
func import_from_title() -> bool:
 if not import_previous_campaign():
  title_status.text="이전 본편에서 가져올 유효한 저장을 찾지 못했습니다."
  return false
 title_layer.hide()
 manual_pause=memory.dialog or journey.dialog or ending.open
 return true
func return_to_title() -> void:
 if not save_campaign("user://automation_auto.dat"):return
 close_storage()
 show_title()
func ending_to_title() -> void:
 if ending.open and ending.page==2:advance_ending()
 elif ending.open:close_ending()
 return_to_title()
func quit_complete() -> void:
 if elapsed>0:save_campaign("user://automation_auto.dat")
 get_tree().quit()
func continue_demo() -> void:
 super.continue_demo()
 manual_pause=false
func restart_demo() -> Node2D:
 start_from_beginning()
 return self
func simulation_step(delta:float) -> void:
 if title_layer!=null and title_layer.visible:return
 var supply_before:bool=supply_complete
 var network_before:bool=network.complete
 var central_before:bool=central.complete
 super.simulation_step(delta)
 if central.complete and not central_before:
  completion_dialog.title="중앙 연구단지 재가동 · 남겨둘 기록"
  completion_dialog.dialog_text="중앙 제어실을 재가동했습니다.\n\n다음: ‘남겨진 흔적’ 수첩에서 대화를 시작하세요.\n함께 남길 기록과 공간, 앞으로의 운영을 정한 뒤 최종 재건으로 이어집니다."
 elif network.complete and not network_before:
  completion_dialog.title="왕복 공급망 가동 · 중앙 연구단지 진입"
  completion_dialog.dialog_text="충전팩과 가공품이 오가는 공급망이 가동됩니다.\n\n다음:04 중앙에서 진입 거점을 설치하고 물류동·전력동의 복구 순서를 선택하세요."
 elif supply_complete and not supply_before:
  completion_dialog.title="연구소 운영 기반 확보 · 외곽 기록소로"
  completion_dialog.dialog_text="첫 거점의 운영 기반과 보급 물자를 확보했습니다.\n\n다음: 목표에서 외곽 파견을 지시하고02 외곽의 기록보관소를 복구하세요."
func show_next_action() -> void:
 if memory.stage==3:
  open_journey()
  demo_tabs.current_tab=int(guide_destination()[1])
  if ending.test_done:
   (projects.get_parent() as ScrollContainer).call_deferred("ensure_control_visible",ending_normal)
 else:super.show_next_action()
func journey_next() -> String:
 if journey.care_requested and not journey.care_done and finale.started and finale.order<0 and not finale.ready:return "11 귀환 설비 정비 중 · 완료 후 최종 복구 지시"
 return super.journey_next()
func update_ui() -> void:
 super.update_ui()
 if title_layer==null:return
 if memory.stage==3:
  demo_goal.text=journey_next()
  next_action_button.text="안내 → "+guide_destination()[0]
 elif central.complete:
  demo_goal.text=memory_next()
  next_action_button.text="안내 → "+guide_destination()[0]
 if journey_view:
  demo_info.text="최종 재건 · 남겨진 흔적 기록 %d/6" % humanity_count()
  demo_progress.max_value=4
  demo_progress.value=int(finale.started)+int(finale.built[0])+int(finale.built[1])+int(ending.test_done)
  ending_normal.text="일반 엔딩 다시 보기" if ending.normal_seen else "일반 엔딩 · 독립 운영"
  if ending.true_seen:ending_true.text="진엔딩 다시 보기 · 돌아온 자리"
func _unhandled_input(event:InputEvent) -> void:
 if title_layer!=null and title_layer.visible:return
 super._unhandled_input(event)

func resume_stamp(path:String) -> float:
 var file:=FileAccess.open(path+".resume",FileAccess.READ)
 if file!=null:
  var stamp:=file.get_double()
  if is_finite(stamp) and stamp>0:return stamp
 return float(FileAccess.get_modified_time(path))
func save_campaign(path:String="user://automation.dat") -> bool:
 var previous:=resume_stamp(path) if FileAccess.file_exists(path) else 0.0
 var previous_valid:bool=previous>0 and valid_campaign(SaveData.read_file(path))
 var ok:=super.save_campaign(path)
 if ok and path.begins_with("user://"):
  var meta:=FileAccess.open(path+".resume",FileAccess.WRITE)
  if meta!=null:meta.store_double(Time.get_unix_time_from_system())
  if previous_valid and FileAccess.file_exists(path+".bak"):
   var backup_meta:=FileAccess.open(path+".bak.resume",FileAccess.WRITE)
   if backup_meta!=null:backup_meta.store_double(previous)
 return ok

func demo_next_goal() -> String:
 if memory.stage==3:return journey_next()
 if central.complete:return memory_next()
 if network.complete:return "04 중앙 → 연구단지 복구"
 return super.demo_next_goal()
