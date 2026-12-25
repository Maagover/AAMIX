extends RefCounted
## Touch is emulated as a mouse on Web. Defer clicks inside scrolling lists
## until release, so card buttons never intercept a vertical pan.
const SLOP=9.0
const PAGE_DISTANCE=54.0
var view
var pointer
var axis=""
var start_y=0.0
var last_pos=Vector2.ZERO
var last_time=0
var speed=0.0
var captured_touches={}
var replaying=false
var paging=false

func reset():
	captured_touches.clear()
	cancel()

func cancel():
	view=null
	pointer=null
	speed=0.0
	axis=""

func active_root(b):
	if not b.overlay_shades.is_empty():return b.overlay_shades.back()
	if b.screen=="table":return null
	return b.mobile.page_root

func find_view(b,at):
	var root=active_root(b)
	if not is_instance_valid(root):return null
	var chosen
	for node in root.find_children("*","ScrollContainer",true,false):
		if not node.is_visible_in_tree() or not node.get_global_rect().has_point(at):continue
		var bar=node.get_v_scroll_bar()
		if bar.is_visible_in_tree() and bar.get_global_rect().has_point(at):return null
		if bar.max_value>bar.page+1 or paging:chosen=node
	if chosen==null:return null
	for node in b.interface_nodes(chosen):
		if node is LineEdit or node is TextEdit or node is Slider or node.has_meta("pack_reveal"):
			if node.is_visible_in_tree() and node.get_global_rect().has_point(at):return null
	return chosen

func valid(b):
	var root=active_root(b)
	return is_instance_valid(root) and is_instance_valid(view) and view.is_visible_in_tree() and root.is_ancestor_of(view)

func input(b,event):
	if replaying:return
	# Godot also passes the original touch to GUI buttons. In a list let
	# only the emulated pointer decide whether a tap should be dispatched.
	if Input.emulate_mouse_from_touch and (event is InputEventScreenTouch or event is InputEventScreenDrag):
		if event is InputEventScreenTouch and event.pressed:
			paging=b.screen=="challenges" and b.overlay_shades.is_empty()
			if find_view(b,event.position)!=null:captured_touches[event.index]=true
		if captured_touches.has(event.index):
			b.get_viewport().set_input_as_handled()
			if event is InputEventScreenTouch and not event.pressed:captured_touches.erase(event.index)
		return
	if event is InputEventMouseButton and event.pressed:
		cancel()
		if event.button_index!=MOUSE_BUTTON_LEFT:return
		paging=b.screen=="challenges" and b.overlay_shades.is_empty()
		view=find_view(b,event.position)
		if view==null:return
		pointer=event.duplicate()
		last_pos=event.position
		last_time=Time.get_ticks_msec()
		start_y=view.scroll_vertical
		b.get_viewport().set_input_as_handled()
		return
	if pointer==null:return
	if not valid(b):
		cancel()
		return
	var release=event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed
	if not release and not event is InputEventMouseMotion:return
	b.get_viewport().set_input_as_handled()
	var travel=event.position-pointer.position
	var now=Time.get_ticks_msec()
	if axis=="" and travel.length()>=SLOP:
		axis="page" if paging and absf(travel.x)>1.25*absf(travel.y) else "list"
	if axis=="list":
		view.scroll_vertical=roundi(start_y-travel.y)
		if not release:
			var dt=maxf((now-last_time)*.001,.012)
			var instant=clampf((last_pos.y-event.position.y)/dt,-2400,2400)
			speed=lerpf(speed,instant,.6)
			last_pos=event.position
			last_time=now
	if not release:return
	var press=pointer
	pointer=null
	if event.canceled:
		cancel()
	elif axis=="":
		replay.call_deferred(b,view,press,event.duplicate())
	elif axis=="page":
		if absf(travel.x)>=PAGE_DISTANCE and absf(travel.x)>absf(travel.y):
			b.mobile.challenge_page(-1 if travel.x>0 else 1)
		cancel()
	elif now-last_time>90 or absf(speed)<65:
		cancel()
	else:
		start_y=view.scroll_vertical

func replay(b,original,press,release):
	if not is_instance_valid(original) or view!=original or not valid(b):return
	cancel()
	replaying=true
	# Emulated devices are ignored by native buttons after a touch.
	var viewport=b.get_viewport()
	press.device=0
	release.device=0
	var move=InputEventMouseMotion.new()
	move.position=press.position
	viewport.push_input(move,true)
	viewport.push_input(press,true)
	release.position=press.position
	viewport.push_input(release,true)
	replaying=false

func tick(b,dt):
	if pointer!=null or speed==0:return
	if not valid(b):
		cancel()
		return
	start_y+=speed*minf(dt,.05)
	view.scroll_vertical=roundi(start_y)
	speed*=exp(-7.2*dt)
	if absf(speed)<26 or absf(view.scroll_vertical-start_y)>1:cancel()
