extends "res://iteration.gd"

var sound_enabled := true
var tutorial_seen := false
var sound_player: AudioStreamPlayer
var sound_bank: Array[AudioStreamWAV] = []
var settings_dialog: AcceptDialog
var settings_sound: CheckButton
var toast := ""
var toast_time := 0.0
var polish_sprites: Array[AtlasTexture] = []

func _ready() -> void:
	if FileAccess.file_exists("res://assets/special_robots.png"):
		var image := Image.load_from_file("res://assets/special_robots.png")
		var texture := ImageTexture.create_from_image(image)
		var cell := Vector2i(image.get_width() / 2, image.get_height())
		for index in range(2):
			var origin := Vector2i(index * cell.x, 0)
			var used := image.get_region(Rect2i(origin, cell)).get_used_rect()
			var sprite := AtlasTexture.new()
			sprite.atlas = texture
			sprite.region = Rect2(origin + used.position, used.size)
			polish_sprites.append(sprite)
	super._ready()
	sound_player = AudioStreamPlayer.new()
	sound_player.volume_db = -19
	sound_player.max_polyphony = 4
	add_child(sound_player)
	for index in range(3):
		sound_bank.append(make_sound(index))
	connect_clicks(self)
	message = "처음에는 로봇 관리의 ‘사람 작업 예약하기’를 누르세요. 다음 행동 버튼이 진행에 맞춰 안내합니다."
	update_ui()
	print("THE_LAST_HEIR_DEMO_READY")

func create_ui() -> void:
	super.create_ui()
	for child in demo_tabs.get_parent().get_children():
		if child is HBoxContainer:
			for button in child.get_children():
				if button is Button and button.text.contains("저장"):
					action_button(child, "도움말", show_help).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_dialog = AcceptDialog.new()
	settings_dialog.title = "조작 안내 · 소리"
	settings_dialog.ok_button_text = "게임으로 돌아가기"
	settings_dialog.theme = ui_theme
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(560, 0)
	settings_dialog.add_child(column)
	label(column, "처음 3단계", 22, Color("eddbac"))
	label(column, "① 로봇 관리 → 사람 작업 예약하기\n② 부품제작소 → 회수 로봇 예약 (부품 2)\n③ 후속 로봇을 예약하면 재료가 모일 때 자동으로 조립", 17)
	label(column, "철거 로봇이 첫 부지를 정리하면 지도에서 자재/정비 폐허를 선택하세요. 확보한 부지의 시설은 부품제작소에서 설치합니다. 첫 송신 뒤에는 다음 거점 준비품 목표가 이어집니다.", 15)
	label(column, "상단 1·2·4·8배: 테스트 속도 / P: 정지·재개\n숫자 1~3: 메뉴 / 4: 저장·기록\n대기 예약은 무료, 조립 시작 시 재료 사용. 취소 시 재료 반환.\n재고가 충분하면 쉬는 로봇은 정상입니다.", 14, Color("aacbd0"))
	for item in column.get_children():
		if item is Label:
			item.custom_minimum_size.x = 560
	settings_sound = CheckButton.new()
	settings_sound.text = "효과음 사용"
	settings_sound.button_pressed = sound_enabled
	settings_sound.toggled.connect(set_sound)
	column.add_child(settings_sound)
	add_child(settings_dialog)
	action_button(journal, "이전 자동화 실험 2 저장 가져오기", import_previous)

func update_ui() -> void:
	super.update_ui()
	if next_action_button == null:
		return
	if not human_active and robots.is_empty():
		next_action_button.text = "처음 할 일 → 사람 작업 예약하기"
	elif robots.is_empty() and not has_job(0):
		next_action_button.text = "다음 행동 → 부품제작소에서 첫 로봇 예약"
	elif site_cleared and completed_sites.is_empty() and expansion_job < 0:
		next_action_button.text = "다음 행동 → 지도에서 폐허 선택"
	elif not completed_sites.is_empty() and built_sites.is_empty():
		next_action_button.text = "다음 행동 → 확보한 부지에 시설 설치"
	elif transmitter_restored and not supply_complete:
		next_action_button.text = "다음 행동 → 목표에서 준비품 조립"
	else:
		next_action_button.text = "다음 행동 → 제작 예약과 목표 확인"
	if settings_sound != null:
		settings_sound.set_pressed_no_signal(sound_enabled)

func show_next_action() -> void:
	if robots.is_empty() and not human_active:
		demo_tabs.current_tab = 0
		message = "로봇 관리의 ‘사람 작업 예약하기’를 한 번 누르세요. 반복 클릭은 필요하지 않습니다."
	elif site_cleared and completed_sites.is_empty() and expansion_job < 0:
		demo_tabs.current_tab = 0
		message = "지도 중앙의 자재 폐허 또는 정비 폐허를 클릭해 철거 장소를 선택하세요."
	elif transmitter_restored:
		demo_tabs.current_tab = 2
	else:
		demo_tabs.current_tab = 1
	update_ui()

func show_help() -> void:
	tutorial_seen = true
	settings_dialog.popup_centered(Vector2i(610, 440))

func set_sound(enabled: bool) -> void:
	sound_enabled = enabled
	if enabled:
		play_cue(0)

func connect_clicks(node: Node) -> void:
	if node is Button and not node.has_meta("sound_connected"):
		node.set_meta("sound_connected", true)
		node.pressed.connect(play_cue.bind(0))
	for child in node.get_children():
		connect_clicks(child)

func play_cue(index: int) -> void:
	if sound_enabled and sound_player != null and sound_bank.size() == 3:
		sound_player.stream = sound_bank[index]
		sound_player.play()

func make_sound(kind: int) -> AudioStreamWAV:
	var rate := 22050
	var duration := 0.075 if kind == 0 else 0.24 if kind == 1 else 0.65
	var count := int(rate * duration)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for index in range(count):
		var time := float(index) / rate
		var phase := time / duration
		var frequency: float = 700.0 if kind == 0 else (440.0 if phase < 0.5 else 660.0) if kind == 1 else [523.25, 659.25, 783.99][mini(2, int(phase * 3))]
		var envelope := minf(1, time / 0.008) * (1 - phase) * 0.3
		bytes.encode_s16(index * 2, int(sin(TAU * frequency * time) * envelope * 32767))
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = rate
	sound.data = bytes
	return sound

func simulation_step(delta: float) -> void:
	if settings_dialog != null and settings_dialog.visible:
		return
	var previous := milestones.size()
	var was_complete := supply_complete
	super.simulation_step(delta)
	if milestones.size() > previous:
		toast = str(milestones.keys().back()) + " 완료"
		toast_time = 3
		play_cue(2 if supply_complete and not was_complete else 1)

func _process(delta: float) -> void:
	toast_time = maxf(0, toast_time - delta)
	if settings_dialog != null and settings_dialog.visible:
		queue_redraw()
		return
	super._process(delta)

func paint_hud() -> void:
	super.paint_hud()
	if toast_time > 0 and not manual_pause:
		draw_style_box(styled(Color("173d45"), Color("80c8c8"), 5), Rect2(230, 643, 330, 28))
		text_at(Vector2(242, 662), toast, 14, Color("eee4b8"))

func paint_robot(robot: Dictionary) -> void:
	if polish_sprites.size() != 2 or not (robot.role == 3 or robot.role == 2 and tier_two):
		super.paint_robot(robot)
		return
	var texture := polish_sprites[0 if robot.role == 3 else 1]
	var dimensions := texture.get_size()
	dimensions *= minf(62 / dimensions.x, 62 / dimensions.y)
	draw_texture_rect(texture, Rect2(robot.pos + Vector2(-dimensions.x / 2, 13 - dimensions.y), dimensions), false)
	text_at(robot.pos + Vector2(-24, 36), "04 철거" if robot.role == 3 else "03 제작 II", 11, Color("dae8dc"))
	if robot.carried > 0:
		text_at(robot.pos + Vector2(20, -5), str(robot.carried), 12, Color("f1d696"))
	if robot.state == "demolishing":
		paint_sparks(robot.pos + Vector2(-18, -8), 4)
	elif robot.state == "assembling":
		var progress := robot_work_progress(robot)
		draw_rect(Rect2(robot.pos + Vector2(-21, 18), Vector2(42, 4)), Color("183039"))
		draw_rect(Rect2(robot.pos + Vector2(-21, 18), Vector2(42 * maxf(0, progress), 4)), Color("8cdeb8"))

func finish_demo() -> void:
	super.finish_demo()
	completion_dialog.title = "첫 신호 송신 성공"
	completion_dialog.dialog_text = "사람의 수작업에서 로봇 자동화까지, 거점 001의 첫 신호를 보냈습니다.\n\n진행 시간 %02d:%02d · 로봇 %d대\n\n계속 운영하면 확장 시설을 활용해 다음 거점 준비품을 만들 수 있습니다.\n목표 탭에서 추가 목표를 확인하세요.%s" % [int(elapsed) / 60, int(elapsed) % 60, robots.size(), "\n\n테스트 배속을 사용한 진행입니다." if used_test_speed else ""]
	play_cue(2)

func iteration_fields() -> Array[String]:
	var fields := super.iteration_fields()
	fields.append_array(["sound_enabled", "tutorial_seen"])
	return fields

func import_previous() -> bool:
	var previous := OS.get_user_data_dir().get_base_dir().path_join("TheLastHeirAutomationV2/automation.dat")
	var state := SaveData.read_file(previous)
	state["sound_enabled"] = true
	state["tutorial_seen"] = false
	if not valid_campaign(state):
		message = "이전 실험 2의 수동 저장이 없거나 유효하지 않습니다. 현재 진행은 유지합니다."
		update_ui()
		return false
	var temporary := "user://import_previous.dat"
	if SaveData.write_file(temporary, state) != OK:
		return false
	var ok := load_campaign(temporary)
	DirAccess.remove_absolute(temporary)
	return ok

func _unhandled_input(event: InputEvent) -> void:
	if settings_dialog.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		show_help()
		get_viewport().set_input_as_handled()
		return
	super._unhandled_input(event)


