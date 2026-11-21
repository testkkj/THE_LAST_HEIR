extends "res://grounding.gd"

const GENERATOR := Vector2(290, 220)
const TRANSMITTER := Vector2(450, 225)
var facility_sprites: Array[AtlasTexture] = []
var facility_status: Label
var facility_selected := ""
var facility_info_seconds := 0.0

func _ready() -> void:
	var image := Image.load_from_file("res://assets/power_signal.png")
	var atlas := ImageTexture.create_from_image(image)
	var width := image.get_width() / 2
	var split := int(image.get_height() * 0.445)
	for index in range(4):
		var origin := Vector2i((index % 2) * width, 0 if index < 2 else split)
		var tile := Vector2i(width, split if index < 2 else image.get_height() - split)
		var used := image.get_region(Rect2i(origin, tile)).get_used_rect()
		var texture := AtlasTexture.new()
		texture.atlas = atlas
		texture.region = Rect2(origin + used.position, used.size)
		texture.filter_clip = true
		facility_sprites.append(texture)
	super._ready()
	message = "발전기와 송신기가 별도 시설로 남아 있습니다. 시설을 클릭하거나 시설 편집에서 복구 상태를 확인하세요."
	update_ui()

func create_ui() -> void:
	super.create_ui()
	var heading := label(plans, "전력 · 통신 설비", 17, Color("ecd49d"))
	facility_status = label(plans, "", 13, Color("a0d2d9"))
	plans.move_child(heading, 0)
	plans.move_child(facility_status, 1)
	plans.move_child(power_button, 2)
	plans.move_child(transmitter_button, 3)

func update_ui() -> void:
	super.update_ui()
	if facility_status != null:
		if total_parts > 0 and total_parts < 12:
			demo_goal.text = "2/4 복구 준비 · 누적 %d/12개\n부품을 확보하고 시설 복구 목표를 확인하세요." % total_parts
		facility_status.text = "발전기: %s\n송신기: %s\n기초 생산은 잔존 예비 전력으로 유지됩니다." % ["가동 중" if power_restored else "정지 · 부품 8개로 복구", "첫 신호 송신 완료" if transmitter_restored else ("복구 가능 · 부품 12개 필요" if power_restored else "전력 연결 대기")]
		power_button.text = "발전기 가동 중" if power_restored else "발전기 복구 · 구역 정비 후 / 부품 8"
		transmitter_button.text = "송신기 · 첫 신호 송신 완료" if transmitter_restored else "송신기 복구 · 발전기 가동 후 / 부품 12"

func demo_next_goal() -> String:
	return super.demo_next_goal().replace("우회로를 정비하세요", "복구 부품을 확보하세요")

func solid_footprints(warehouse: Vector2, workshop: Vector2) -> Array[Rect2]:
	var footprints := super.solid_footprints(warehouse, workshop)
	footprints.append(Rect2(GENERATOR + Vector2(-58, -38), Vector2(116, 84)))
	footprints.append(Rect2(TRANSMITTER + Vector2(-43, -35), Vector2(86, 78)))
	return footprints

func extra_facility_entities() -> Array[Dictionary]:
	return [{"kind": "power", "depth": GENERATOR.y + 20}, {"kind": "transmitter", "depth": TRANSMITTER.y + 20}]

func facility_sprite_index(kind: String) -> int:
	return (1 if power_restored else 0) if kind == "power" else (3 if transmitter_restored else 2)

func paint_extra_facility(kind: String) -> void:
	if facility_sprites.size() != 4:
		return
	var point := GENERATOR if kind == "power" else TRANSMITTER
	var texture := facility_sprites[facility_sprite_index(kind)]
	var size := Vector2(126, 110) if kind == "power" else Vector2(112, 148)
	var scale_factor := minf(size.x / texture.get_width(), size.y / texture.get_height())
	var dimensions := texture.get_size() * scale_factor
	draw_texture_rect(texture, Rect2(point + Vector2(-dimensions.x / 2, 45 - dimensions.y), dimensions), false)
	var active := power_restored if kind == "power" else transmitter_restored
	var col := Color("e8bd66") if kind == "power" else Color("7bdbe4")
	var tag := point + Vector2(-58, -70 if kind == "power" else -133)
	draw_style_box(styled(Color(0.03, 0.07, 0.09, 0.9), col.darkened(0.45), 4), Rect2(tag, Vector2(116, 36)))
	text_at(tag + Vector2(8, 15), "발전기" if kind == "power" else "송신기", 13, col)
	text_at(tag + Vector2(8, 29), ("가동 중" if kind == "power" else "첫 신호 송신 중") if active else ("정지 · 복구 필요" if kind == "power" else "전력 대기" if not power_restored else "전력 연결 · 복구 대기"), 10, Color("c2cacc"))
	if active:
		if kind == "power":
			var fan := point + Vector2(-12, 5)
			for index in range(3):
				var angle := render_clock * 4 + index * TAU / 3
				draw_line(fan, fan + Vector2(cos(angle), sin(angle)) * 7, Color(1, 0.8, 0.4, 0.55), 2, true)
		else:
			for index in range(3):
				var phase := fmod(render_clock * 0.5 + index / 3.0, 1.0)
				draw_arc(point + Vector2(0, -75), 9 + phase * 30, -PI * 0.9, -PI * 0.1, 24, Color(0.35, 0.9, 1, 0.8 * (1 - phase)), 2, true)
	if facility_selected == kind and facility_info_seconds > 0:
		draw_arc(point + Vector2(0, 37), 44, 0, TAU, 40, col, 1.5, true)

func lab_emits_signal() -> bool:
	return false

func _process(delta: float) -> void:
	if event_key.is_empty() and not storage_layer.visible:
		facility_info_seconds = maxf(0, facility_info_seconds - delta)
	super._process(delta)

func select_facility(kind: String) -> void:
	facility_selected = kind
	facility_info_seconds = 6
	demo_tabs.current_tab = 1
	message = ("발전기: 가동 중입니다." if power_restored else "발전기: 구역 정비를 마치고 부품 8개로 복구하세요.") if kind == "power" else ("송신기: 첫 신호를 보냈습니다." if transmitter_restored else "송신기: 발전기 가동 후 부품 12개로 복구하세요.")
	update_ui()

func _unhandled_input(event: InputEvent) -> void:
	if event_key.is_empty() and not storage_layer.visible and not layout_mode and not completion_dialog.visible and not restart_dialog.visible and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var point := get_global_mouse_position()
		for kind in ["power", "transmitter"]:
			var center := GENERATOR if kind == "power" else TRANSMITTER
			if Rect2(center + Vector2(-60, -75), Vector2(120, 120)).has_point(point):
				select_facility(kind)
				get_viewport().set_input_as_handled()
				return
	super._unhandled_input(event)
