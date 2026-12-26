extends Control
## Presentation only: ordered cards already granted atomically by the server.
const PackArt = preload("res://pack_art.gd")
const NormalPackArt = preload("res://normal_pack_art.gd")
const HalloweenPackArt=preload("res://halloween_pack_art.gd")
const PACK_ART_SIZE = Vector2(326, 478)
const SINGULARS = ["0105","0103","0115","0119"]
const SingularShader = preload("res://singular_shine.gdshader")
const Sparkles = preload("res://pack_sparkles.gd")
const NewBadge = preload("res://new_card_badge.gd")
signal progress_changed(index)
signal finished
signal packet_opened
signal torn
const TurnShader=preload("res://card_turn.gdshader")
const CUT=134.0
var preview_only=false
var waiting_for_cards=false
var arrival_start=-1
var start_point=Vector2.ZERO
var motion_samples=[]
var initial_pose=Vector2.ZERO
var rotating=false
var angles=Vector2.ZERO
var turn_material
var face
var face_material
var torn_once=false
signal opening_stage_changed(stage)
signal singular_arrived(opening_id)
var board
var cards = []
var revealed = 0
var sealed = true
var dragging = false
var travel = 0.0
var animating = false
var current
var layers
var packet
var packet_closed
var packet_opened_art
var hint
var caption
var origin = Vector2.ZERO
var packet_origin = Vector2.ZERO
var return_tween
var opening_stage = "sealed"
var opening_id = ""
var pack_kind = "tc"
var singular_shown = false
const SPIN_SECONDS=.68
var spinning=false
var spin_time=0.0
var float_time=0.0
var spin_material
var back_texture
var shine_material
var new_card_indices = []

static func normalize_new_indices(values):
	if not values is Array: return []
	return values.filter(func(value):return (value is int or value is float) and value>=0 and value<50000 and value==int(value)).map(func(value):return int(value))

static func is_singular(code):
	return preload("res://deck_rules.gd").canonical(code) in SINGULARS

# Only reorder the presentation. Keep the grant and its original badge indices intact.
func order_tc_cards():
	var badges={}
	for i in new_card_indices:badges[i]=true
	new_card_indices=[]
	var ordered=[]
	for start in range(0,cards.size(),5):
		var ordinary=[]
		var special=[]
		for i in range(start,mini(start+5,cards.size())):
			if is_singular(cards[i]):special.append(i)
			else:ordinary.append(i)
		for i in ordinary+special:
			if badges.has(i):new_card_indices.append(ordered.size())
			ordered.append(cards[i])
	cards=ordered

func configure(owner_board, codes, index = 0, already_open = false, id = "", already_shown = false, kind = "tc", new_indices = []):
	board = owner_board
	cards = codes.duplicate()
	revealed = index
	sealed = index == 0 and not already_open
	opening_id = str(id)
	pack_kind = str(kind)
	new_card_indices = normalize_new_indices(new_indices)
	if pack_kind=="tc":order_tc_cards()
	set_meta("pack_kind",pack_kind)
	set_meta("pack_card_count",cards.size())
	singular_shown = already_shown
	custom_minimum_size = Vector2(1080, 600)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	resized.connect(rebuild)
	return self

func _ready():
	rebuild()

func rebuild():
	if not is_inside_tree() or board == null or (animating and not spinning): return
	set_process(false)
	if is_instance_valid(return_tween):return_tween.kill()
	dragging=false
	rotating=false
	angles=Vector2.ZERO
	for child in get_children():
		child.hide()
		child.queue_free()
	current = null
	packet = null
	packet_closed = null
	packet_opened_art = null
	origin = Vector2(size.x / 2.0 - 148, 82)
	# Printed body center is x=450 in the base 896px artwork. The two Atlas
	# frames register that body at the same point, including the torn flap.
	packet_origin = Vector2(origin.x + 148.0 - (450.0 - PackArt.FRAME.position.x) / PackArt.FRAME.size.x * PACK_ART_SIZE.x, origin.y - 52.0)
	if pack_kind in ["normal_card","halloween"]: packet_origin = Vector2(origin.x + 148.0 - PACK_ART_SIZE.x * .5,origin.y - 52.0)
	if waiting_for_cards:
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		add_wrapper(board.mobile_layout)
		set_opening_stage("opened" if board.mobile_layout else "sealed")
		return
	opening_stage = "sealed" if sealed else "cards"
	set_meta("opening_stage", opening_stage)
	caption=board.label("Rasga el borde superior" if sealed else "Mueve para inclinar",19,board.MINT)
	if board.mobile_layout:caption.add_theme_color_override("font_color",Color("fff3d9"))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.position = Vector2(0, 10)
	caption.size = Vector2(size.x, 38)
	add_child(caption)
	if not preview_only and revealed >= cards.size(): return
	layers = Control.new()
	layers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layers)
	for i in range(mini(cards.size()-1,revealed+7), revealed - 1, -1):
		var image = board.catalog_image(cards[i], 296, 402)
		var depth=i-revealed
		image.position = stack_position(depth,Vector2.ZERO)
		image.set_meta("rest_material",image.material)
		image.modulate=Color.WHITE.darkened(depth*.055)
		image.size = Vector2(296, 402)
		image.pivot_offset = image.size * .5
		image.rotation = 0.0
		image.stretch_mode = TextureRect.STRETCH_SCALE
		image.visible = not sealed
		image.set_meta("pack_index",i)
		if i in new_card_indices:
			var badge=NewBadge.new()
			badge.position=Vector2(270,2)
			badge.size=Vector2(24,24)
			image.add_child(badge)
		layers.add_child(image)
		if i == revealed:
			current=image
			face=image.texture
			face_material=image.material
	if sealed:
		packet = Control.new()
		packet.position = packet_origin
		packet.size = PACK_ART_SIZE
		packet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		packet.set_meta("pack_wrapper",true)
		add_child(packet)
		packet_closed = HalloweenPackArt.view(PACK_ART_SIZE) if pack_kind=="halloween" else (NormalPackArt.view(PACK_ART_SIZE) if pack_kind == "normal_card" else PackArt.view(PACK_ART_SIZE))
		packet_closed.set_meta("pack_closed_layer",true)
		packet.add_child(packet_closed)
		packet_opened_art = HalloweenPackArt.view(PACK_ART_SIZE,true) if pack_kind=="halloween" else (NormalPackArt.view(PACK_ART_SIZE,true) if pack_kind == "normal_card" else PackArt.view(PACK_ART_SIZE,true))
		packet_opened_art.modulate.a = 0.0
		packet_opened_art.set_meta("pack_open_layer",true)
		packet.add_child(packet_opened_art)
	hint=board.label("" if sealed else "%d / %d   ·   Desliza para avanzar"%[revealed+1,cards.size()],17,Color("fff3d9"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.position = Vector2(0,524)
	hint.size = Vector2(size.x,38)
	add_child(hint)
	if board.mobile_layout:hint.add_theme_color_override("font_color",Color("fff3d9"))
	set_meta("pack_reveal",true)
	show_singular_if_needed()
	if arrival_start>=0 and revealed==0:arrive()

func show_singular_if_needed():
	if sealed or not is_singular(cards[revealed]):return
	current.set_meta("singular_highlight",cards[revealed])
	if not singular_shown:
		singular_shown=true
		singular_arrived.emit(opening_id+":"+str(revealed))
		board.sound.play_effect("singular")
		spinning=board.animations_enabled
		spin_time=0.0
		float_time=0.0
	if not board.animations_enabled:
		spinning=false
		animating=false
		return
	set_process(true)
	if not spinning:return
	# Rebuild at the current angle when the container assigns its final width.
	animating=true
	caption.hide()
	current.set_meta("singular_spin",true)
	spin_material=ShaderMaterial.new()
	spin_material.shader=TurnShader
	back_texture=board.asset_texture("dorso.jpg")
	shine_material=ShaderMaterial.new()
	shine_material.shader=SingularShader
	var sparkles=Sparkles.new()
	sparkles.elapsed=spin_time
	sparkles.position=origin
	sparkles.size=Vector2(296,402)
	add_child(sparkles)
	update_singular_pose(spin_time/SPIN_SECONDS)

func update_singular_pose(progress):
	# Both faces project around the same vertical axis. Switch textures edge-on.
	var angle=TAU*smoothstep(0.0,1.0,progress)
	var back=cos(angle)<0.0
	var yaw=wrapf(angle+PI*.5,0.0,PI)-PI*.5
	spin_material.set_shader_parameter("angles",Vector2(clampf(yaw,-1.558,1.558),0))
	current.material=spin_material
	current.texture=back_texture if back else face
	current.scale=Vector2.ONE*(1.0+.055*sin(PI*progress))
	for child in current.get_children():
		if child is CanvasItem:child.hide()
	current.set_meta("singular_spin_progress",progress)

func _process(delta):
	if not is_instance_valid(current) or sealed:return
	if spinning:
		spin_time+=delta
		update_singular_pose(minf(1.0,spin_time/SPIN_SECONDS))
		if spin_time<SPIN_SECONDS:return
		spinning=false
		animating=false
		current.texture=face
		current.scale=Vector2.ONE
		current.material=shine_material
		for child in current.get_children():
			if child is CanvasItem:child.show()
		caption.show()
		var sweep=current.create_tween()
		var shine=shine_material
		sweep.tween_method(func(value):shine.set_shader_parameter("shine_progress",value),-.3,1.4,.36)
	if animating or dragging or rotating or (is_instance_valid(return_tween) and return_tween.is_running()):return
	float_time+=delta
	current.position=origin+Vector2(0,3.0*(cos(float_time*TAU/2.6)-1.0))

func trace_tear():
	var amount=clampf(absf(travel)/CUT,0,1)
	var brightness=1.0+.08*amount
	packet_closed.modulate=Color(brightness,brightness,brightness)
	hint.text="Suelta para romper" if amount>=1 else ""

func stack_position(depth,pose):
	var edge=Vector2(1.5+sin(pose.x)*11.0,-2.6-sin(pose.y)*18.0)
	return origin+Vector2(-pose.x*18.0,pose.y*16.0)+edge*depth

func turn(pose):
	if not is_instance_valid(current):return
	angles=pose
	turn_material.set_shader_parameter("angles",pose)
	for image in layers.get_children():
		image.position=stack_position(image.get_meta("pack_index")-revealed,pose)

func reset_pose():
	if not is_instance_valid(current):return
	current.rotation=0
	current.texture=face
	current.scale=Vector2.ONE
	for image in layers.get_children():
		image.position=stack_position(image.get_meta("pack_index")-revealed,Vector2.ZERO)
		image.material=image.get_meta("rest_material",null) if image.has_meta("rest_material") else null
		for child in image.get_children():child.show()
	rotating=false
	angles=Vector2.ZERO

func begin_turn():
	float_time=0.0
	rotating=true
	if turn_material==null:
		turn_material=ShaderMaterial.new()
		turn_material.shader=TurnShader
	for image in layers.get_children():
		image.material=turn_material
		for child in image.get_children():child.hide()
	current.rotation=0

func relax():
	float_time=0.0
	return_tween=current.create_tween()
	if rotating:
		var target=Vector2.ZERO
		return_tween.tween_method(turn,angles,target,.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		return_tween.tween_property(current,"position",origin,.18)
		return_tween.parallel().tween_property(current,"rotation",0.0,.18)
	return_tween.tween_callback(reset_pose)

# Only the last part of the gesture counts, so looking around can end in a flick.
func sample_motion(point):
	var now=Time.get_ticks_msec()
	while not motion_samples.is_empty() and now-motion_samples[0].time>130:
		motion_samples.pop_front()
	motion_samples.append({"point":point,"time":now})

func swipe_at_release(point):
	sample_motion(point)
	var delta=point-motion_samples[0].point
	var elapsed=motion_samples.back().time-motion_samples[0].time
	if delta.length()<60 or delta.length()<elapsed*.65:return Vector2.ZERO
	return delta.normalized()

func _gui_input(event):
	if animating or (not preview_only and revealed>=cards.size()):return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			var hit=Rect2(packet_origin+Vector2(0,9),Vector2(326,132)) if sealed else Rect2(origin,Vector2(296,402))
			if not hit.has_point(event.position):return
			if is_instance_valid(return_tween):return_tween.kill()
			initial_pose=angles
			dragging=true
			travel=0
			start_point=event.position
			motion_samples.clear()
			sample_motion(start_point)
			accept_event()
		elif dragging:
			dragging=false
			if sealed:
				if absf(travel)>=CUT:open_packet()
				else:
					travel=0
					trace_tear()
			else:
				var swipe=Vector2.ZERO if event.canceled else swipe_at_release(event.position)
				if swipe!=Vector2.ZERO:slide_card(swipe)
				else:relax()
			accept_event()
	elif event is InputEventMouseMotion and dragging:
		var delta=event.position-start_point
		travel=delta.x
		if sealed:
			if absf(delta.y)>104 and absf(delta.y)>absf(delta.x):
				dragging=false
				travel=0
			trace_tear()
		elif is_instance_valid(current):
			sample_motion(event.position)
			if not rotating:begin_turn()
			var pose=Vector2(-.82*tanh(delta.x/128.0),.56*tanh(delta.y/125.0))
			turn(pose+initial_pose*(1.0-clampf(delta.length()/80.0,0,1)))
		accept_event()

func _notification(what):
	if what in [NOTIFICATION_SCROLL_BEGIN,NOTIFICATION_APPLICATION_FOCUS_OUT] and dragging:
		dragging=false
		travel=0
		if sealed:trace_tear()
		else:reset_pose()

func add_wrapper(opened):
	var art=HalloweenPackArt if pack_kind=="halloween" else (NormalPackArt if pack_kind=="normal_card" else PackArt)
	var wrapper=art.view(PACK_ART_SIZE,opened)
	wrapper.position=packet_origin
	add_child(wrapper)
	return wrapper

func arrive():
	if not is_inside_tree() or sealed or not board.animations_enabled:return
	if not is_instance_valid(layers):return
	if board.mobile_layout:
		# Layout and inventory updates can rebuild the view during the handoff.
		# Keep the wrapper fixed and resume the same fade on the replacement view.
		if arrival_start<0:return
		var elapsed=(Time.get_ticks_msec()-arrival_start)/1000.0
		if elapsed>=.32:return
		var wrapper=add_wrapper(true)
		var pile=layers
		var blend=func(t):
			var progress=smoothstep(0.0,.32,t)
			wrapper.modulate.a=1.0-progress
			pile.modulate.a=smoothstep(0.0,.19,t)
			pile.position.y=36.0*(1.0-progress)
		blend.call(elapsed)
		var fade=wrapper.create_tween()
		fade.tween_method(blend,elapsed,.32,.32-elapsed)
		fade.tween_callback(wrapper.queue_free)
		return
	if animating:return
	var arrival=layers.create_tween().set_parallel(true)
	layers.position.y=96
	layers.modulate.a=0
	arrival.tween_property(layers,"position:y",0.0,.42).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	arrival.tween_property(layers,"modulate:a",1.0,.21)

func set_opening_stage(value):
	opening_stage = value
	set_meta("opening_stage",value)
	opening_stage_changed.emit(value)

func open_packet():
	if animating or not sealed or torn_once or absf(travel)<CUT or not is_instance_valid(packet):return
	torn_once=true
	animating=true
	dragging=false
	await board.sound.wait_for_pack_silence()
	if not is_inside_tree() or is_queued_for_deletion():return
	sealed=false
	if not preview_only:packet_opened.emit()
	set_opening_stage("transition")
	caption.text=""
	hint.text=""
	board.sound.play_effect("sobre_abrir")
	var direction=signf(travel)
	var strip=Control.new()
	strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	strip.size=Vector2(PACK_ART_SIZE.x,71)
	strip.pivot_offset=Vector2(163,55)
	strip.clip_contents=true
	packet.add_child(strip)
	var foil=TextureRect.new()
	foil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	foil.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	foil.stretch_mode=packet_closed.stretch_mode
	foil.texture=packet_closed.texture
	foil.size=PACK_ART_SIZE
	strip.add_child(foil)
	packet_closed.hide()
	packet_opened_art.modulate.a=1
	if board.animations_enabled:
		var rip=create_tween().set_parallel(true)
		rip.tween_property(strip,"position",Vector2(direction*170,-104),.37).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		rip.tween_property(strip,"rotation",direction*.58,.34)
		rip.tween_property(strip,"modulate:a",0.0,.18).set_delay(.17)
		await rip.finished
	strip.hide()
	set_opening_stage("opened")
	if preview_only:
		torn.emit()
		return
	if board.animations_enabled:
		var fall=create_tween().set_parallel(true)
		fall.tween_property(packet,"modulate:a",0.0,.3)
		await fall.finished
	animating=false
	set_opening_stage("cards")
	rebuild()
	arrive()

func slide_card(direction=Vector2.RIGHT):
	if animating or sealed or dragging or not is_instance_valid(current): return
	if is_instance_valid(return_tween):return_tween.kill()
	animating = true
	current.rotation = 0.0
	board.sound.play_effect("sobre_carta")
	var tween = create_tween().set_parallel(true)
	if rotating:
		tween.tween_property(turn_material,"shader_parameter/angles",Vector2.ZERO,.18)
	for image in layers.get_children():
		if image==current:continue
		var depth=image.get_meta("pack_index")-revealed-1
		tween.tween_property(image,"position",stack_position(depth,Vector2.ZERO),.20).set_trans(Tween.TRANS_SINE)
		tween.tween_property(image,"modulate",Color.WHITE.darkened(depth*.055),.20)
	tween.tween_property(current,"position",origin+direction*520,.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(current,"rotation",direction.x*.3,.2)
	tween.tween_property(current,"modulate:a",0.0,.20)
	await tween.finished
	revealed += 1
	singular_shown=false
	set_process(false)
	animating = false
	progress_changed.emit(revealed)
	if revealed >= cards.size():
		finished.emit()
	else:
		rebuild()
