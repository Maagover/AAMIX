extends ScrollContainer

# Resolve horizontal pans before Godot starts a card drag. Vertical movement
# and stationary presses stay with the card that received the original press.
var board
var key
var tracking=false
var panning=false
var origin=Vector2.ZERO
var offset=0.0
var touch=-1

func setup(b,owner,zone,count):
	board=b
	key="%s:%s"%[owner,zone]
	if count<=4:
		board.lane_offsets.erase(key)
		set_process_input(false)
		return
	set_meta("ally_lane",key)
	var saved=board.lane_offsets.get(key,0)
	restore.call_deferred(saved)

func restore(saved):
	if not is_inside_tree():return
	scroll_horizontal=saved
	get_h_scroll_bar().value_changed.connect(remember)
	remember(scroll_horizontal)

func remember(value):
	if is_inside_tree():board.lane_offsets[key]=roundi(value)

func inside(at):
	var bar=get_h_scroll_bar()
	return is_visible_in_tree() and bar.max_value>bar.page+1 and get_global_rect().has_point(at) and not (bar.is_visible_in_tree() and bar.get_global_rect().has_point(at))

func cancel():
	tracking=false
	panning=false
	touch=-1

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_EXIT_TREE]:cancel()

func _input(event):
	if board==null or board.screen!="table" or not board.overlay_shades.is_empty():
		cancel()
		return
	if Input.emulate_mouse_from_touch and (event is InputEventScreenTouch or event is InputEventScreenDrag):
		if event is InputEventScreenTouch and event.pressed and inside(event.position):touch=event.index
		if event.index==touch:
			get_viewport().set_input_as_handled()
			if event is InputEventScreenTouch and not event.pressed:touch=-1
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			tracking=inside(event.position)
			panning=false
			if tracking:
				origin=event.position
				offset=scroll_horizontal
		else:
			# Let the GUI release mouse capture, with the original tap cancelled.
			tracking=false
			panning=false
		return
	if not tracking or not event is InputEventMouseMotion:return
	if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT) or get_viewport().gui_is_dragging():
		cancel()
		return
	var travel=event.position-origin
	if not panning:
		if travel.length()<7.0:return
		if absf(travel.x)<absf(travel.y)*1.2:
			tracking=false
			return
		panning=true
		propagate_notification(NOTIFICATION_SCROLL_BEGIN)
	get_viewport().set_input_as_handled()
	scroll_horizontal=roundi(offset-travel.x/get_global_transform().get_scale().x)
