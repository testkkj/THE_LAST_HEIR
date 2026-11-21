extends RefCounted
## Small, versioned data format. Decoding never instantiates objects.
const HEADER := "THE_LAST_HEIR_SAVE_1"
const MAX_SIZE := 1048576

static func write_file(path: String, state: Dictionary) -> Error:
	var payload := var_to_bytes(state)
	var pending := path + ".tmp"
	var file := FileAccess.open(pending, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_line(HEADER)
	file.store_line(payload.hex_encode().sha256_text())
	file.store_buffer(payload)
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	if FileAccess.file_exists(path) and valid(read_file(path)):
		error = DirAccess.copy_absolute(path, path + ".bak")
		if error != OK:
			return error
	return DirAccess.rename_absolute(pending, path)

static func read_file(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	if file.get_length() > MAX_SIZE or file.get_length() < 90:
		return {}
	if file.get_line() != HEADER:
		return {}
	var expected := file.get_line()
	var payload := file.get_buffer(file.get_length() - file.get_position())
	if payload.hex_encode().sha256_text() != expected:
		return {}
	var result: Variant = bytes_to_var(payload)
	return result if result is Dictionary else {}

static func number_between(value: Variant, minimum: float, maximum: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= minimum and float(value) <= maximum

static func vector_valid(value: Variant) -> bool:
	return value is Vector2 and is_finite(value.x) and is_finite(value.y)

static func valid(state: Dictionary) -> bool:
	if not number_between(state.get("best_production_rate", 0.0), 0, 1000000000):
		return false
	var recorded_roles: Variant = state.get("baseline_assignment", [])
	if not recorded_roles is Array or recorded_roles.size() > 8:
		return false
	for recorded_role in recorded_roles:
		if not recorded_role is int or recorded_role not in [0, 1, 2]:
			return false
	if not state.get("haul_wait_seconds", 3) is int or state.get("haul_wait_seconds", 3) not in [1, 3, 6]:
		return false
	var badges: Variant = state.get("efficiency_badges", [false, false, false])
	if not badges is Array or badges.size() != 3:
		return false
	for badge in badges:
		if not badge is bool:
			return false
	if state.get("version") != 1 or not state.get("world") is Dictionary:
		return false
	var world: Dictionary = state["world"]
	if not world.get("haul_policy", 0) is int or world.get("haul_policy", 0) not in [0, 1, 2]:
		return false
	for field in ["haul_trip_count", "haul_item_count"]:
		if not world.get(field, 0) is int or not number_between(world.get(field, 0), 0, 1000000000000):
			return false
	if not world.get("restoration_stage", 0) is int or not number_between(world.get("restoration_stage", 0), 0, 3):
		return false
	for field in ["mine_stock", "stored_scrap", "stored_parts", "total_mined", "total_delivered", "total_parts", "measured_parts"]:
		if not world.get(field) is int or not number_between(world[field], 0, 1000000000000):
			return false
	for field in ["elapsed", "measurement_start", "travel_distance"]:
		if not number_between(world.get(field), 0, 1000000000000):
			return false
	if world["measurement_start"] > world["elapsed"] or not number_between(world.get("baseline_rate"), -1, 1000000000):
		return false
	for field in ["research_cargo", "research_mining", "research_workshop", "named_robot", "flower_saved", "route_visible"]:
		if not world.get(field) is bool:
			return false
	if not vector_valid(world.get("WAREHOUSE")) or not vector_valid(world.get("WORKSHOP")):
		return false
	if not world.get("play_speed") is int or not world.get("max_haul") is int or world.get("play_speed") not in [1, 2, 4] or world.get("max_haul") != (5 if world["research_cargo"] else 2):
		return false
	if not state.get("robots") is Array or state["robots"].size() < 3 or state["robots"].size() > 8:
		return false
	if world.get("restoration_stage", 0) > 0 and (world["total_parts"] < 30 or state["robots"].size() < 4 or not (world["research_cargo"] or world["research_mining"] or world["research_workshop"])):
		return false
	if not world.get("selected_index") is int or not number_between(world["selected_index"], 0, state["robots"].size() - 1):
		return false
	for index in range(state["robots"].size()):
		var r: Variant = state["robots"][index]
		if not r is Dictionary or not r.get("id") is int or not r.get("role") is int or r.get("id") != index + 1 or r.get("role") not in [0, 1, 2]:
			return false
		if not r.get("level") is int or not number_between(r["level"], 1, 10000) or not vector_valid(r.get("pos")):
			return false
		if not r.get("done") is int or not number_between(r["done"], 0, 1000000000000) or not number_between(r.get("timer"), -1, 10):
			return false
		if not r.get("carried") is int or not number_between(r["carried"], 0, 5):
			return false
		for field in ["mined_total", "hauled_total", "crafted_total"]:
			if not r.get(field, 0) is int or not number_between(r.get(field, 0), 0, 1000000000000):
				return false
		var permitted: Array = [["", "to_mine", "mining", "wait_mine"], ["", "to_mine", "wait_mine", "to_warehouse"], ["", "to_warehouse", "wait_scrap", "to_workshop", "assembling"]][r["role"]]
		if r.get("state") not in permitted:
			return false
		if r["role"] == 0 and r["carried"] != 0:
			return false
		if r["role"] == 1 and ((r["state"] == "to_warehouse") != (r["carried"] > 0)):
			return false
		if r["role"] == 2 and r["carried"] != (2 if r["state"] == "to_workshop" else 0):
			return false
	if not state.get("debris") is Array or state["debris"].size() > 252:
		return false
	var seen := {}
	for cell in state["debris"]:
		if not cell is Vector2i or not Rect2i(0, 3, 18, 14).has_point(cell) or seen.has(cell):
			return false
		seen[cell] = true
	if not state.get("roads", []) is Array or state.get("roads", []).size() > 252:
		return false
	var road_seen := {}
	for cell in state.get("roads", []):
		if not cell is Vector2i or not Rect2i(0, 3, 18, 14).has_point(cell) or road_seen.has(cell) or seen.has(cell):
			return false
		road_seen[cell] = true
	if not state.get("part_times") is Array or state["part_times"].size() > 100000:
		return false
	var previous := -1.0
	for timestamp in state["part_times"]:
		if not number_between(timestamp, world["measurement_start"], world["elapsed"]) or timestamp < previous:
			return false
		previous = timestamp
	return true
