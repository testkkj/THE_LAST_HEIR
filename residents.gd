extends "res://route_patch.gd"

const LIVING_AREA := Rect2(40, 448, 355, 210)
const HUMAN_FEET := Vector2(128, 623)
const AI_FEET := Vector2(222, 623)
var resident_sprites: Array[AtlasTexture] = []
var resident_line := ""
var resident_line_time := 0.0
var conversation_index := 0

func _ready() -> void:
	var image := Image.load_from_file("res://assets/residents.png")
	if image != null and not image.is_empty():
		var texture := ImageTexture.create_from_image(image)
		var cell_size := Vector2i(image.get_width() / 2, image.get_height())
		for index in range(2):
			var origin := Vector2i(index * cell_size.x, 0)
			var used := image.get_region(Rect2i(origin, cell_size)).get_used_rect()
			var sprite := AtlasTexture.new()
			sprite.atlas = texture
			sprite.region = Rect2(origin + used.position, used.size)
			sprite.filter_clip = true
			resident_sprites.append(sprite)
	super._ready()
	message = "왼쪽 아래에는 남자와 AI가 머뭅니다. 두 캐릭터를 클릭하면 짧은 대화를 볼 수 있습니다."
	update_ui()

func _process(delta: float) -> void:
	if not manual_pause and not layout_mode:
		resident_line_time = maxf(0, resident_line_time - delta)
	super._process(delta)

func solid_footprints(warehouse: Vector2, workshop: Vector2) -> Array[Rect2]:
	var footprints := super.solid_footprints(warehouse, workshop)
	# Reserve the inhabited platform so working robots and roads cannot cross it.
	footprints.append(LIVING_AREA)
	return footprints

func paint_living_ground() -> void:
	draw_style_box(styled(Color("414945"), Color("7e8e80"), 4), LIVING_AREA)
	for x in range(50, 395, 40):
		draw_line(Vector2(x, 456), Vector2(x, 650), Color("505a52"), 1)
	for y in range(458, 658, 40):
		draw_line(Vector2(48, y), Vector2(387, y), Color("505a52"), 1)
	draw_rect(Rect2(48, 646, 339, 4), Color("9a8a63"))
	draw_rect(Rect2(48, 454, 4, 185), Color("9a8a63"))
	for p in [Vector2(53, 458), Vector2(382, 458), Vector2(53, 646), Vector2(382, 646)]:
		draw_circle(p, 2, Color("c8b98a"))
	text_at(Vector2(52, 439), "연구실과 작은 정원", 16, Color("eed7a1"))
	# Warm local lamps distinguish inhabited space from the colder production yard.
	for p in [Vector2(65, 590), Vector2(372, 535)]:
		draw_circle(p - Vector2(0, 18), 20, Color(1, 0.71, 0.3, 0.07))
		draw_line(p, p - Vector2(0, 18), Color("303a3c"), 4)
		draw_style_box(styled(Color("e6a955"), Color("f7d9a1"), 2), Rect2(p - Vector2(4, 26), Vector2(8, 12)))

func paint_lab() -> void:
	paint_piece(3, LAB + Vector2(0, 64), Vector2(153, 124), Color.WHITE if power_restored else Color("b9b7a8"))
	text_at(Vector2(246, 480), "연구실", 15, Color("e6d4b1"))
	text_at(Vector2(246, 499), "전력 연결됨" if power_restored else "예비 전력 가동", 11, Color("89d2d9"))
	draw_style_box(styled(Color("27393c"), Color("64787a"), 3), Rect2(263, 517, 64, 24))
	draw_rect(Rect2(270, 522, 22, 11), Color("5fabb4") if power_restored else Color("426066"))
	for i in range(3):
		draw_circle(Vector2(302 + i * 7, 527), 1.8, Color("c4ac75"))
	if power_restored:
		draw_circle(LAB + Vector2(13, 24), 13, Color(0.2, 0.85, 1, 0.16))
	if transmitter_restored:
		for i in range(3):
			var phase := fmod(render_clock * 0.4 + i / 3.0, 1.0)
			draw_arc(LAB + Vector2(30, -14), 8 + phase * 24, -PI * 0.92, -PI * 0.08, 24, Color(0.4, 0.92, 1, 0.9 * (1 - phase)), 2, true)

func resident_rect(index: int) -> Rect2:
	var size := Vector2(57, 76) if index == 0 else Vector2(58, 57)
	var feet := HUMAN_FEET if index == 0 else AI_FEET
	if resident_sprites.size() == 2:
		var dimensions := resident_sprites[index].get_size()
		size = dimensions * minf(size.x / dimensions.x, size.y / dimensions.y)
	return Rect2(feet - Vector2(size.x / 2, size.y), size)

func paint_people() -> void:
	for index in range(2):
		var feet := HUMAN_FEET if index == 0 else AI_FEET
		draw_set_transform(feet, 0, Vector2(1, 0.33))
		draw_circle(Vector2.ZERO, 24, Color(0, 0, 0, 0.35))
		draw_set_transform(Vector2.ZERO)
		var rect := resident_rect(index)
		var hover := rect.grow(6).has_point(get_global_mouse_position()) and not layout_mode
		if hover:
			draw_arc(feet, 26, 0, TAU, 30, Color("f4d49a") if index == 0 else Color("85e2ee"), 1.5, true)
		if resident_sprites.size() == 2:
			var breathe := sin(render_clock * 1.8 + index) * 0.4
			draw_texture_rect(resident_sprites[index], Rect2(rect.position + Vector2(0, breathe), rect.size), false)
		text_at(feet + Vector2(-21, 20), "남자" if index == 0 else "AI", 13, Color("f2dfb8") if index == 0 else Color("8fe9ef"))
	if resident_line_time > 0:
		draw_style_box(styled(Color("162b30"), Color("b8a47c"), 5), Rect2(44, 397, 350, 28))
		text_at(Vector2(53, 416), resident_line, 12, Color("f0e5cd"))

func paint_flower() -> void:
	var bed := Rect2(FLOWER - Vector2(43, 24), Vector2(86, 48))
	draw_style_box(styled(Color("70543c"), Color("b29b70"), 3), bed)
	draw_rect(bed.grow(-5), Color("3d3b2c"))
	for row in range(2):
		for index in range(4):
			var p := FLOWER + Vector2(-28 + index * 18, -9 + row * 18)
			draw_line(p + Vector2(0, 7), p - Vector2(0, 5), Color("7baf69"), 2)
			draw_line(p, p + Vector2(5, -3), Color("9dbf6f"), 2)
			draw_circle(p - Vector2(0, 5), 3.5, Color("e8b5ab") if flower_saved else Color("aaa06d"))
	text_at(FLOWER + Vector2(-28, 41), "작은 화단", 12, Color("e4dab5"))

func talk_to_resident(index: int) -> void:
	var lines := ["남자: 여긴 아직 쓸 만하네.", "AI: 작업 중입니다. 여기서 기다리겠습니다.", "남자: 저 화단에는 길을 놓지 말자.", "AI: 생산과 무관한 구역으로 기록했습니다."]
	resident_line = lines[(conversation_index % 2) * 2 + index]
	conversation_index += 1
	resident_line_time = 6.0
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not layout_mode and not completion_dialog.visible and not restart_dialog.visible:
		for index in range(2):
			if resident_rect(index).grow(6).has_point(get_global_mouse_position()):
				talk_to_resident(index)
				get_viewport().set_input_as_handled()
				return
	super._unhandled_input(event)
