extends "res://demo.gd"

var ground_texture: Texture2D
var object_atlas: Texture2D
var pieces: Array[AtlasTexture] = []
var render_clock := 0.0
var visual_theme_ready := false
var visual_robot_cards: Array[Button] = []

func _ready() -> void:
	var ground_image := Image.load_from_file("res://assets/courtyard.png")
	var atlas_image := Image.load_from_file("res://assets/outpost_atlas.png")
	ground_texture = ImageTexture.create_from_image(ground_image)
	object_atlas = ImageTexture.create_from_image(atlas_image)
	var tile_size := Vector2i(atlas_image.get_width() / 4, atlas_image.get_height() / 2)
	for index in range(8):
		var origin := Vector2i(index % 4, index / 4) * tile_size
		var used := atlas_image.get_region(Rect2i(origin, tile_size)).get_used_rect()
		var sprite := AtlasTexture.new()
		sprite.atlas = object_atlas
		sprite.region = Rect2(origin + used.position, used.size)
		sprite.filter_clip = true
		pieces.append(sprite)
	super._ready()
	apply_visual_theme()

func create_ui() -> void:
	super.create_ui()
	label(ops, "작업 로봇 · 클릭해서 선택", 14, Color("8ed6df"))
	for index in range(4):
		var card := Button.new()
		card.custom_minimum_size = Vector2(0, 49)
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.expand_icon = true
		card.add_theme_constant_override("icon_max_width", 38)
		card.add_theme_font_size_override("font_size", 12)
		card.pressed.connect(select_demo_robot.bind(index))
		ops.add_child(card)
		visual_robot_cards.append(card)
	# The separate namespace deliberately keeps ordinary v0.60 saves untouched.
	demo_import_select.hide()
	for child in journal.get_children():
		if child is Button and child.text.contains("이전 데모"):
			child.hide()
		elif child is Label and child.text.contains("v0.40"):
			child.text = "번외 그래픽판 · 저장 위치는 본편과 분리됩니다.\n규칙과 진행은 v0.60을 기반으로 합니다."
	for child in demo_tabs.get_parent().get_children():
		if child is Label and child.text.begins_with("THE LAST HEIR"):
			child.text = "거점 제어실"
			child.add_theme_font_size_override("font_size", 22)

func update_ui() -> void:
	super.update_ui()
	if demo_goal == null:
		return
	demo_robot_info.text = demo_robot_info.text.replace("채굴", "회수")
	for index in range(visual_robot_cards.size()):
		var card: Button = visual_robot_cards[index]
		ui_set(card,"visible",index < robots.size())
		if ui_get(card,"visible"):
			var robot: Dictionary = robots[index]
			card.text = "%02d %s · %s\n적재 %d" % [robot.id, ["회수", "운반", "제작"][int(robot.role)], status_name(robot.state).replace("채굴", "회수"), robot.carried]
			card.icon = pieces[4 + int(robot.role)] if pieces.size() == 8 else null
	if demo_finished:
		demo_goal.text = "거점 001 가동 완료\n첫 신호를 보냈습니다."
	elif total_parts == 0:
		demo_goal.text = "1/4 첫 부품 만들기\n회수·운반·제작의 흐름을 관찰하세요."
	elif total_parts < 12:
		demo_goal.text = "2/4 철거 준비 · 누적 %d/12개\n도로와 창고 위치로 우회를 줄이세요." % total_parts
	elif remaining_initial_debris() > 0:
		demo_goal.text = "3/4 초기 잔해 철거 · 남은 %d칸\n복구 탭에서 기술을 확보하세요." % remaining_initial_debris()
	else:
		demo_goal.text = "4/4 전력과 통신기 복구\n복구 탭에서 첫 신호를 준비하세요."

func apply_visual_theme() -> void:
	var panel := styled(Color("0b1721"), Color("31546a"), 9)
	var normal := styled(Color("122c3d"), Color("345e76"), 6)
	var hover := styled(Color("1d4258"), Color("72cde1"), 6)
	var pressed := styled(Color("155775"), Color("8ae7f4"), 6)
	var disabled := styled(Color("101f2b"), Color("263b49"), 6)
	ui_theme.default_font_size = 14
	ui_theme.set_stylebox("panel", "PanelContainer", panel)
	ui_theme.set_stylebox("panel", "TabContainer", styled(Color("09141c"), Color("294858"), 6))
	for type in ["Button", "OptionButton"]:
		ui_theme.set_stylebox("normal", type, normal)
		ui_theme.set_stylebox("hover", type, hover)
		ui_theme.set_stylebox("pressed", type, pressed)
		ui_theme.set_stylebox("disabled", type, disabled)
		ui_theme.set_stylebox("focus", type, styled(Color(0, 0, 0, 0), Color("74d2de"), 6))
		ui_theme.set_color("font_color", type, Color("e4eef4"))
		ui_theme.set_color("font_disabled_color", type, Color("788b99"))
	for type in ["TabBar", "TabContainer"]:
		ui_theme.set_stylebox("tab_selected", type, pressed)
		ui_theme.set_stylebox("tab_unselected", type, normal)
		ui_theme.set_stylebox("tab_hovered", type, hover)
	ui_theme.set_stylebox("background", "ProgressBar", styled(Color("172b37"), Color("294654"), 4))
	ui_theme.set_stylebox("fill", "ProgressBar", styled(Color("48b8bc"), Color("77dcdf"), 4))
	ui_theme.set_color("font_color", "Label", Color("d9e7ed"))
	visual_theme_ready = true
	queue_redraw()

func styled(color: Color, border: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 9
	box.content_margin_right = 9
	box.content_margin_top = 5
	box.content_margin_bottom = 5
	return box

func _process(delta: float) -> void:
	render_clock += minf(delta, 0.1)
	super._process(delta)
	queue_redraw()

func _draw() -> void:
	if ground_texture == null or pieces.size() != 8 or font == null:
		return
	draw_texture_rect(ground_texture, Rect2(0, 0, FIELD_W, FIELD_H), false)
	draw_rect(Rect2(0, 0, FIELD_W, FIELD_H), Color(0.03, 0.08, 0.10, 0.12))
	paint_living_ground()
	for cell in roads:
		paint_road(cell)
	if layout_mode:
		for x in range(WALK_REGION.position.x, WALK_REGION.end.x + 1):
			draw_line(Vector2(x * CELL, 120), Vector2(x * CELL, 680), Color(0.65, 0.9, 0.9, 0.16), 1)
		for y in range(WALK_REGION.position.y, WALK_REGION.end.y + 1):
			draw_line(Vector2(0, y * CELL), Vector2(720, y * CELL), Color(0.65, 0.9, 0.9, 0.16), 1)
	if should_draw_routes():
		paint_path(salvage_port(), warehouse_supply_port(), Color("f3bf62"))
		paint_path(warehouse_supply_port(), workshop_port({}), Color("66d9ed"))
	paint_flower()
	var entities: Array[Dictionary] = [
		{"kind": "scrap", "depth": MINE.y},
		{"kind": "warehouse", "depth": WAREHOUSE.y},
		{"kind": "workshop", "depth": WORKSHOP.y},
		{"kind": "lab", "depth": LAB.y}]
	entities.append_array(extra_facility_entities())
	for cell in debris:
		entities.append({"kind": "debris", "depth": cell_center(cell).y, "cell": cell})
	for robot in robots:
		entities.append({"kind": "robot", "depth": robot.pos.y + 0.1, "robot": robot})
	entities.sort_custom(func(a, b): return float(a.depth) < float(b.depth))
	for entity in entities:
		match entity.kind:
			"scrap": paint_piece(0, MINE + Vector2(0, 40), Vector2(177, 140))
			"warehouse": paint_piece(1, WAREHOUSE + Vector2(0, 38), Vector2(172, 149))
			"workshop":
				paint_piece(2, WORKSHOP + Vector2(0, 37), Vector2(175, 143))
				paint_workshop_effect()
			"lab": paint_lab()
			"power", "transmitter", "extension_depot", "extension_workshop", "site_label_a", "site_label_b", "ship_dock": paint_extra_facility(entity.kind)
			"debris":
				var point := cell_center(entity.cell)
				paint_piece(7, point + Vector2(0, 20), Vector2(51, 49))
				draw_rect(Rect2(point - Vector2(19, 19), Vector2(38, 38)), Color(0.95, 0.44, 0.22, 0.25), false, 1)
			"robot": paint_robot(entity.robot)
	paint_people()
	paint_tag("폐설비 회수장", "고철 %d / 목표 %d" % [mine_stock, mine_display_limit()], MINE + Vector2(-69, -106), Color("f2be65"))
	paint_tag("자원 창고", "고철 %d" % stored_scrap, WAREHOUSE + Vector2(-69, -112), Color("77d9ef"))
	var work_tag: Vector2 = Vector2(540, 455)
	work_tag.x = clampf(work_tag.x, 16, 582)
	paint_tag("부품제작소", "부품 %d" % stored_parts, work_tag, Color("a0da7c"))
	paint_effects()
	paint_placement()
	paint_hud()

func paint_living_ground() -> void:
	pass

func should_draw_routes() -> bool:
	return route_visible

func mine_display_limit() -> int:
	return MINE_LIMIT

func extra_facility_entities() -> Array[Dictionary]:
	return []

func paint_extra_facility(_kind: String) -> void:
	pass

func paint_piece(index: int, contact: Vector2, size: Vector2, tint := Color.WHITE) -> void:
	var texture: AtlasTexture = pieces[index]
	var ratio := minf(size.x / texture.get_width(), size.y / texture.get_height())
	var dimensions := texture.get_size() * ratio
	draw_texture_rect(texture, Rect2(contact - Vector2(dimensions.x / 2, dimensions.y), dimensions), false, tint)

func paint_road(cell: Vector2i) -> void:
	var p := cell_center(cell)
	draw_style_box(styled(Color("655f50"), Color("9b927c"), 3), Rect2(p - Vector2(18, 18), Vector2(36, 36)))
	draw_line(p + Vector2(-12, -3), p + Vector2(12, -3), Color("898471"), 2)
	draw_line(p + Vector2(-12, 6), p + Vector2(12, 6), Color("3c4039"), 2)
	for offset in [Vector2(-13, -13), Vector2(13, -13), Vector2(-13, 13), Vector2(13, 13)]:
		draw_circle(p + offset, 1.4, Color("c0ac78"))

func paint_path(start: Vector2, target: Vector2, color: Color) -> void:
	var previous := start
	for point in route_between(start, target):
		var length := previous.distance_to(point)
		if length > 0.1:
			draw_line(previous, point, Color(color, 0.24), 3, true)
			var count := maxi(1, int(length / 17))
			for i in range(count):
				var progress := (float(i) + fmod(render_clock * 0.8, 1.0)) / count
				draw_circle(previous.lerp(point, progress), 1.7, Color(color, 0.7))
		previous = point

func paint_robot(robot: Dictionary) -> void:
	var p: Vector2 = robot.pos
	var role := int(robot.role)
	var colors := [Color("ffc15c"), Color("63d5f4"), Color("a0df72")]
	var col: Color = colors[role]
	var bob := sin(render_clock * 10 + int(robot.id)) * (1.2 if str(robot.state).begins_with("to_") else 0.25)
	draw_set_transform(p + Vector2(0, 3), 0, Vector2(1, 0.4))
	draw_circle(Vector2.ZERO, 24, Color(0, 0, 0, 0.4))
	if int(robot.id) - 1 == selected_index:
		draw_arc(Vector2.ZERO, 29, 0, TAU, 32, Color("95f1ff"), 2.5, true)
	draw_set_transform(Vector2.ZERO)
	paint_piece(4 + role, p + Vector2(0, 13 + bob), Vector2(57, 57))
	if int(robot.carried) > 0:
		var cargo := p + Vector2(13, -10 + bob)
		draw_style_box(styled(Color("946e39"), Color("e2bf7a"), 2), Rect2(cargo, Vector2(17, 15)))
		draw_line(cargo + Vector2(5, 0), cargo + Vector2(5, 15), Color("3f3726"), 2)
		text_at(cargo + Vector2(20, 12), str(robot.carried), 12, Color("ffe1a1"))
	var progress := robot_work_progress(robot)
	if progress >= 0:
		draw_rect(Rect2(p + Vector2(-22, 18), Vector2(44, 4)), Color("13232d"))
		draw_rect(Rect2(p + Vector2(-22, 18), Vector2(44 * progress, 4)), col)
	if robot.state in ["mining", "assembling"]:
		paint_sparks(p + Vector2(-22, -6), 4)
	text_at(p + Vector2(-19, 36), "%02d %s" % [robot.id, ["회수", "운반", "제작"][role]], 11, Color("f3f0dc"))

func paint_sparks(point: Vector2, amount: int) -> void:
	for i in range(amount):
		var phase := fmod(render_clock * 2.6 + i * 0.23, 1.0)
		var angle := i * 1.7 + 0.2
		var a := point + Vector2(cos(angle) * 22, -sin(angle) * 13 - 10) * phase
		draw_line(a, a + Vector2(2, -3), Color(1.0, 0.74, 0.25, 1.0 - phase), 1.5)

func paint_workshop_effect() -> void:
	for r in robots:
		if r.role == ROLE_CRAFT and r.state == "assembling":
			draw_circle(WORKSHOP + Vector2(-14, 3), 10, Color(1.0, 0.68, 0.2, 0.12 + sin(render_clock * 10) * 0.04))
			paint_sparks(WORKSHOP + Vector2(-14, 3), 7)

func paint_lab() -> void:
	paint_piece(3, LAB + Vector2(0, 64), Vector2(148, 120), Color.WHITE if power_restored else Color("a3adb0"))
	if power_restored:
		draw_circle(LAB + Vector2(13, 24), 11, Color(0.2, 0.85, 1, 0.14))
		draw_line(LAB + Vector2(-30, 49), LAB + Vector2(30, 49), Color("79e5ee"), 2)
	if transmitter_restored:
		for i in range(3):
			var phase := fmod(render_clock * 0.4 + i / 3.0, 1.0)
			draw_arc(LAB + Vector2(30, -14), 8 + phase * 28, -PI * 0.92, -PI * 0.08, 24, Color(0.4, 0.92, 1, 0.9 * (1 - phase)), 2, true)
	text_at(LAB + Vector2(-135, 35), "전력 ON" if power_restored else "전력 복구 대기", 11, Color("94dddf"))

func paint_people() -> void:
	var p := LAB + Vector2(-94, 57)
	draw_circle(p + Vector2(0, 18), 9, Color(0, 0, 0, 0.25))
	draw_line(p + Vector2(-3, 6), p + Vector2(-5, 17), Color("233242"), 4)
	draw_line(p + Vector2(3, 6), p + Vector2(5, 17), Color("233242"), 4)
	draw_style_box(styled(Color("899b9d"), Color("36434d"), 3), Rect2(p + Vector2(-7, -12), Vector2(14, 20)))
	draw_circle(p + Vector2(0, -18), 6, Color("cbb194"))
	draw_arc(p + Vector2(0, -19), 6, PI, TAU, 12, Color("606467"), 3)
	text_at(p + Vector2(-11, 32), "남자", 10)
	var ai := LAB + Vector2(96, 62)
	draw_circle(ai, 17, Color(0.2, 0.7, 0.95, 0.09))
	draw_arc(ai, 11, render_clock, render_clock + TAU * 0.8, 24, Color("69dbee"), 1.5)
	draw_circle(ai, 4, Color("9ceefa"))
	text_at(ai + Vector2(-6, 29), "AI", 10, Color("b1f4ff"))

func paint_flower() -> void:
	var p := FLOWER
	draw_style_box(styled(Color("4e5941"), Color("8c8b62"), 3), Rect2(p - Vector2(35, 17), Vector2(70, 34)))
	for i in range(5):
		var q := p + Vector2(-24 + i * 12, sin(i * 2.0) * 5)
		draw_line(q + Vector2(0, 7), q - Vector2(0, 7), Color("73975b"), 2)
		draw_circle(q - Vector2(0, 7), 4, Color("e9b0b8") if flower_saved else Color("8e8665"))
	text_at(p + Vector2(-26, 34), "작은 화단", 11, Color("e3e0be"))

func paint_tag(title: String, detail: String, point: Vector2, color: Color) -> void:
	draw_style_box(styled(Color(0.025, 0.07, 0.10, 0.92), Color(color, 0.6), 5), Rect2(point, Vector2(138, 39)))
	draw_rect(Rect2(point + Vector2(0, 7), Vector2(2, 25)), color)
	text_at(point + Vector2(10, 16), title, 13)
	text_at(point + Vector2(10, 32), detail, 11, color)

func paint_effects() -> void:
	for effect in production_effects:
		var color: Color = effect.color
		color.a = minf(1, float(effect.life) / 0.4)
		text_at(effect.pos + Vector2(0, -(1.4 - float(effect.life)) * 25), str(effect.text), 15, color)

func paint_placement() -> void:
	if not layout_mode or moving_building == 0:
		return
	var point := get_global_mouse_position()
	if point.x >= FIELD_W:
		return
	if moving_building in [1, 2]:
		point = point.snapped(Vector2(40, 40))
		var ok := valid_placement(moving_building, point)
		paint_piece(moving_building, point + Vector2(0, 36), Vector2(172, 145), Color(0.5, 1, 0.7, 0.6) if ok else Color(1, 0.3, 0.25, 0.6))
		draw_rect(Rect2(point - Vector2(70, 60), Vector2(140, 120)), Color(0.3, 1, 0.5, 0.7) if ok else Color(1, 0.25, 0.2, 0.7), false, 2)
	else:
		var cell := world_cell(point)
		var ok := debris.has(cell) and clearance_unlocked and stored_parts >= 2 if moving_building == 4 else terrain_preview_allowed(cell)
		draw_rect(Rect2(cell_center(cell) - Vector2(19, 19), Vector2(38, 38)), Color(0.2, 1, 0.6, 0.4) if ok else Color(1, 0.2, 0.2, 0.4))

func clipped(value: String, width: float, size: int) -> String:
	if font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= width:
		return value
	var output := value
	while output.length() > 0 and font.get_string_size(output + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		output = output.left(output.length() - 1)
	return output + "…"

func paint_hud() -> void:
	draw_rect(Rect2(0, 0, FIELD_W, 62), Color("07131d"))
	draw_line(Vector2(0, 61), Vector2(FIELD_W, 61), Color("365e71"), 1)
	text_at(Vector2(18, 29), "THE LAST HEIR", 24)
	text_at(Vector2(20, 49), "THE LAST HEIR 011 · 첫 완주판", 10, Color("80b8c9"))
	for entry in [["고철", str(stored_scrap), 267], ["부품", str(stored_parts), 418], ["로봇", "%d / 4" % robots.size(), 569]]:
		var x := float(entry[2])
		draw_style_box(styled(Color("102a39"), Color("30586d"), 5), Rect2(x, 12, 140, 39))
		text_at(Vector2(x + 10, 37), "%s   %s" % [entry[0], entry[1]], 17, Color("e3eef1"))
	draw_style_box(styled(Color(0.025, 0.07, 0.10, 0.92), Color("496779"), 6), Rect2(16, 77, 364, 66))
	text_at(Vector2(27, 96), "거점 001 · 현재 목표", 12, Color("85cfe3"))
	text_at(Vector2(27, 119), clipped(demo_next_goal(), 342, 14), 14, Color("f4d49b"))
	draw_style_box(styled(Color(0.025, 0.06, 0.09, 0.95), Color("365265"), 6), Rect2(16, 679, 708, 49))
	text_at(Vector2(28, 698), "사람 작업 → 회수 → 운반 → 건설·제작 → 부지 확보 → 첫 신호", 12, Color("8ed4db"))
	text_at(Vector2(28, 718), clipped(message, 680, 12), 12)
	if layout_mode or manual_pause:
		var title := "도로 편집 중 · 완료 버튼으로 작업 재개" if layout_mode else "일시정지 · P로 재개"
		draw_style_box(styled(Color("102a3b"), Color("78d5e5"), 6), Rect2(220, 630, 310, 33))
		text_at(Vector2(232, 652), title, 14, Color("aeedf2"))








