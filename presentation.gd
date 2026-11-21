extends "res://residents.gd"

var living_texture: Texture2D
var road_tiles: Array[AtlasTexture] = []
var dialogue_layer: Control
var storage_layer: Control
var dialogue_badge: Label
var dialogue_speaker: Label
var dialogue_text: Label
var dialogue_next: Button
var portraits: Array[TextureRect] = []
var name_event_button: Button
var flower_event_button: Button
var event_key := ""
var event_lines: Array[Dictionary] = []
var event_index := 0

func _ready() -> void:
	living_texture = ImageTexture.create_from_image(Image.load_from_file("res://assets/living_floor.png"))
	var atlas_image := Image.load_from_file("res://assets/road_tiles.png")
	var atlas_texture := ImageTexture.create_from_image(atlas_image)
	var tile := Vector2i(atlas_image.get_width() / 2, atlas_image.get_height() / 2)
	for index in range(4):
		var texture := AtlasTexture.new()
		texture.atlas = atlas_texture
		texture.region = Rect2(Vector2i(index % 2, index / 2) * tile, tile)
		texture.filter_clip = true
		road_tiles.append(texture)
	super._ready()
	for index in range(portraits.size()):
		portraits[index].texture = resident_sprites[index]
	message = "목표 탭에서 거점 복구와 남겨진 흔적 이벤트를 확인하세요. 남겨진 흔적 이벤트는 별도의 대화 모드로 진행됩니다."
	update_ui()

func create_ui() -> void:
	super.create_ui()
	demo_tabs.set_tab_title(0, "로봇 관리")
	demo_tabs.set_tab_title(1, "시설 편집")
	demo_tabs.set_tab_title(2, "목표")
	# Keep just three work tabs; the existing save journal moves into its own modal.
	var journal_scroll := journal.get_parent()
	storage_layer = modal_layer(150)
	var storage_panel := panel_at(storage_layer, Rect2(335, 45, 480, 650))
	var storage_box := VBoxContainer.new()
	storage_panel.add_child(storage_box)
	label(storage_box, "저장 · 기록", 22, Color("8ddde7"))
	journal_scroll.reparent(storage_box)
	journal_scroll.show()
	journal_scroll.custom_minimum_size = Vector2(445, 530)
	journal_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	action_button(storage_box, "닫기 (Esc)", close_storage)
	var toolbar := HBoxContainer.new()
	demo_tabs.get_parent().add_child(toolbar)
	demo_tabs.get_parent().move_child(toolbar, demo_tabs.get_index())
	for child in demo_tabs.get_parent().get_children():
		if child is Button and child.text.contains("정지 / 재개"):
			child.reparent(toolbar)
			child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var save_button := action_button(toolbar, "저장 · 기록", open_storage)
	save_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label(plans, "남아 있는 시설 복구", 17, Color("ecd49f"))
	for child in projects.get_children():
		if child == clearance_button or child == power_button or child == transmitter_button or child is Button and child.text.contains("잔해 클릭"):
			child.reparent(plans)
		elif child is Button and child.text.contains("이름 붙이기"):
			name_event_button = child
		elif child is Button and child.text.contains("화단 돌보기"):
			flower_event_button = child
		elif child is Label and child.text.contains("설비를 차례로"):
			child.text = "주요 목표 · 거점 001에서 첫 신호 보내기"
		elif child is Label and child.text.contains("남겨진 흔적의 첫걸음"):
			child.text = "남겨진 흔적 이벤트 · 함께 남기는 기록"
	label(projects, "남겨진 흔적 이벤트를 누르면 작업이 멈추고\n두 인물의 대화 모드로 전환됩니다.\n마지막 대사에서 기록해야 완료됩니다.", 13, Color("a5c4c9"))
	var facility_link := action_button(projects, "시설 편집에서 복구하기 →", open_facilities)
	projects.move_child(facility_link, milestone_label.get_index() + 1)
	for column in [ops, plans, projects, journal]:
		for child in column.get_children():
			if child is Label:
				child.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			elif child is Button:
				child.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	create_dialogue_ui()

func modal_layer(order: int) -> Control:
	var layer := Control.new()
	layer.theme = ui_theme
	layer.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	layer.size = Vector2(FIELD_W + SIDE_W, FIELD_H)
	layer.z_index = order
	add_child(layer)
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.025, 0.04, 0.85)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(shade)
	layer.hide()
	return layer

func panel_at(parent: Control, rect: Rect2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.add_theme_stylebox_override("panel", styled(Color("122632"), Color("71959f"), 9))
	parent.add_child(panel)
	return panel

func create_dialogue_ui() -> void:
	dialogue_layer = modal_layer(200)
	var heading := Label.new()
	heading.text = "남겨진 흔적 · 대화"
	heading.position = Vector2(310, 38)
	heading.size = Vector2(530, 48)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 27)
	heading.add_theme_color_override("font_color", Color("efd9a8"))
	dialogue_layer.add_child(heading)
	for index in range(2):
		var panel := panel_at(dialogue_layer, Rect2(125 + index * 620, 115, 280, 310))
		var portrait := TextureRect.new()
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.custom_minimum_size = Vector2(250, 280)
		panel.add_child(portrait)
		portraits.append(portrait)
	var body := panel_at(dialogue_layer, Rect2(125, 450, 900, 245))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	body.add_child(column)
	dialogue_badge = label(column, "", 14, Color("e5bd78"))
	dialogue_speaker = label(column, "", 23, Color("a7e5ed"))
	dialogue_text = label(column, "", 20)
	dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_text.custom_minimum_size = Vector2(850, 65)
	dialogue_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var controls := HBoxContainer.new()
	column.add_child(controls)
	dialogue_next = action_button(controls, "다음 (Enter)", advance_dialogue)
	dialogue_next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialogue_next.focus_mode = Control.FOCUS_NONE
	var cancel := action_button(controls, "돌아가기 (Esc)", cancel_dialogue)
	cancel.focus_mode = Control.FOCUS_NONE

func update_ui() -> void:
	super.update_ui()
	if demo_goal == null:
		return
	demo_layout.text = "시설 편집 완료 / 작업 재개" if layout_mode else "시설 편집 / 작업 일시정지"
	next_action_button.text = "목표 확인 → 첫 신호 송신" if not demo_finished else "목표 확인 → 거점 복구 완료"
	demo_goal.text = demo_goal.text.replace("도로 탭", "시설 편집 탭").replace("복구 탭", "시설 편집 탭")
	if name_event_button != null:
		milestone_label.text = milestone_label.text.replace("거점 복구 순서\n", "")
		milestone_label.add_theme_font_size_override("font_size", 13)
		name_event_button.text = ("[기록 완료 · 다시 보기]\n" if named_robot else "[남겨진 흔적 이벤트]\n") + "익숙한 호출"
		flower_event_button.text = ("[기록 완료 · 다시 보기]\n" if flower_saved else "[남겨진 흔적 이벤트]\n") + "쓸모없는 작은 정원"
		humanity_demo_label.text = "기록 %d/2 · 선택 목표\n생산 보상과 첫 신호 완료 조건에는 포함되지 않습니다." % (int(named_robot) + int(flower_saved))

func show_next_action() -> void:
	demo_tabs.current_tab = 2

func open_facilities() -> void:
	demo_tabs.current_tab = 1

func open_storage() -> void:
	if event_key.is_empty():
		storage_layer.show()

func close_storage() -> void:
	storage_layer.hide()

func _process(delta: float) -> void:
	if not event_key.is_empty() or storage_layer != null and storage_layer.visible:
		queue_redraw()
		return
	super._process(delta)

func simulation_step(delta: float) -> void:
	if event_key.is_empty():
		super.simulation_step(delta)

func give_name() -> void:
	begin_dialogue("name", [
		{"speaker": 0, "text": "1호 말고… 두리라고 부르면 어떨까."},
		{"speaker": 1, "text": "식별 번호가 이미 있습니다. 이름을 추가하면 작업 효율이 올라갑니까?"},
		{"speaker": 0, "text": "아니. 그냥, 부를 이름이 있으면 좋겠어서."},
		{"speaker": 1, "text": "두리. 작업 기록과 함께 기억하겠습니다."}])

func care_flower() -> void:
	begin_dialogue("flower", [
		{"speaker": 1, "text": "이 화단을 치우면 자재를 더 보관할 수 있습니다."},
		{"speaker": 0, "text": "그냥 두자. 물은 내가 줄게."},
		{"speaker": 1, "text": "생산에 기여하지 않는 구역을 유지하는 이유를 찾지 못했습니다."},
		{"speaker": 0, "text": "일하다가 한 번씩 보게 되더라."}])

func begin_dialogue(key: String, lines: Array[Dictionary]) -> void:
	if not event_key.is_empty() or storage_layer.visible:
		return
	event_key = key
	event_lines = lines
	event_index = 0
	resident_line_time = 0
	get_viewport().gui_release_focus()
	dialogue_layer.show()
	refresh_dialogue()

func refresh_dialogue() -> void:
	var current: Dictionary = event_lines[event_index]
	var title := "익숙한 호출" if event_key == "name" else "쓸모없는 작은 정원"
	dialogue_badge.text = "%s · %d/%d · 작업 일시정지" % [title, event_index + 1, event_lines.size()]
	dialogue_speaker.text = "남자" if current.speaker == 0 else "AI"
	dialogue_text.text = current.text
	dialogue_next.text = "기록하기 · 대화 마치기 (Enter)" if event_index == event_lines.size() - 1 else "다음 (Enter)"
	for index in range(portraits.size()):
		portraits[index].modulate = Color.WHITE if index == current.speaker else Color("657780")

func advance_dialogue() -> void:
	if event_key.is_empty():
		return
	if event_index < event_lines.size() - 1:
		event_index += 1
		refresh_dialogue()
		return
	var completed := event_key
	close_dialogue()
	if completed == "name":
		super.give_name()
	else:
		super.care_flower()
	message = "남겨진 흔적 기록 완료 · " + ("익숙한 호출" if completed == "name" else "쓸모없는 작은 정원")
	demo_tabs.current_tab = 2
	update_ui()

func close_dialogue() -> void:
	event_key = ""
	event_lines.clear()
	dialogue_layer.hide()
	queue_redraw()

func cancel_dialogue() -> void:
	close_dialogue()
	message = "대화를 나왔습니다. 목표 탭에서 다시 시작할 수 있습니다."
	update_ui()

func _unhandled_input(event: InputEvent) -> void:
	if not event_key.is_empty():
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
				advance_dialogue()
			elif event.keycode == KEY_ESCAPE:
				cancel_dialogue()
		get_viewport().set_input_as_handled()
		return
	if storage_layer.visible:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			close_storage()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_4:
		open_storage()
		return
	super._unhandled_input(event)

func paint_living_ground() -> void:
	if living_texture != null:
		draw_texture_rect(living_texture, LIVING_AREA, false)
	text_at(Vector2(52, 439), "연구실과 작은 정원", 16, Color("eed7a1"))

func paint_lab() -> void:
	super.paint_lab()
	draw_style_box(styled(Color(0.03, 0.07, 0.09, 0.88), Color("6b8286"), 3), Rect2(236, 464, 140, 44))
	text_at(Vector2(246, 481), "연구실", 14, Color("e6d4b1"))
	text_at(Vector2(246, 499), "전력 연결됨" if power_restored else "예비 전력 가동", 11, Color("89d2d9"))

func road_art(cell: Vector2i) -> Vector2i:
	var mask := 0
	var neighbours := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
	for index in range(4):
		if roads.has(cell + neighbours[index]):
			mask |= 1 << index
	var canonical := [5, 3, 7, 15]
	for index in range(4):
		var pattern: int = canonical[index]
		for rotation in range(4):
			if pattern == mask:
				return Vector2i(index, rotation)
			pattern = ((pattern << 1) & 15) | ((pattern >> 3) & 1)
	# End points continue straight to the port; isolated tiles use the straight tile.
	return Vector2i(0, 1 if mask == 2 or mask == 8 else 0)

func paint_road(cell: Vector2i) -> void:
	if road_tiles.size() != 4:
		return
	var art := road_art(cell)
	draw_set_transform(cell_center(cell), art.y * PI / 2)
	draw_texture_rect(road_tiles[art.x], Rect2(-20, -20, 40, 40), false)
	draw_set_transform(Vector2.ZERO)
