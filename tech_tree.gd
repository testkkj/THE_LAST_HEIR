extends Control
var game: Node
signal selected(index: int)
const POINTS := [Vector2(4,8),Vector2(116,8),Vector2(228,8),Vector2(228,82),Vector2(116,82),Vector2(116,156),Vector2(228,156),Vector2(4,156)]
const TITLES := ["회수", "운반", "제작", "철거", "발전기", "제작 II", "송신기", "확장 시설"]
func _ready():
	custom_minimum_size=Vector2(328,230)
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
func _draw():
	if game==null: return
	var edges := [[0,1],[1,2],[2,3],[3,4],[4,5],[5,6]]
	for edge in edges:
		var a:Vector2=POINTS[edge[0]]+Vector2(48,24)
		var b:Vector2=POINTS[edge[1]]+Vector2(48,24)
		draw_line(a,b,Color("496570"),2)
	draw_polyline(PackedVector2Array([Vector2(164,57),Vector2(164,67),Vector2(52,67),Vector2(52,156)]),Color("638c79"),2)
	draw_polyline(PackedVector2Array([Vector2(52,205),Vector2(52,222),Vector2(276,222),Vector2(276,205)]),Color("638c79"),2)
	for index in range(8):
		var done:bool=not game.built_sites.is_empty() if index==7 else game.recipe_done(index)
		var ready:bool=game.robots.size()>=2 if index==7 else game.recipe_unlocked(index)
		var color:=Color("86c7a2") if done else Color("e2c789") if ready else Color("526772")
		var rect:=Rect2(POINTS[index],Vector2(96,49))
		draw_rect(rect,Color("122b35"))
		draw_rect(rect,color,false,1)
		draw_string(game.font,rect.position+Vector2(8,20),TITLES[index],HORIZONTAL_ALIGNMENT_LEFT,-1,13,color)
		var state: String="완료" if done else "선택 가능" if index==7 and ready else "예약됨" if index<7 and game.has_job(index) else "가능" if ready else "잠김"
		draw_string(game.font,rect.position+Vector2(8,39),state,HORIZONTAL_ALIGNMENT_LEFT,-1,11,color)
func _gui_input(event):
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		for index in range(8):
			if Rect2(POINTS[index],Vector2(96,49)).has_point(event.position):
				selected.emit(index)
				accept_event()
				return
