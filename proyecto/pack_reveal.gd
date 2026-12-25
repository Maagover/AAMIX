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
var start_point=Vector2.ZERO
var started_at=0
var rotating=false
var angles=Vector2.ZERO
var turn_material
var face
var face_material
var seam
var cut_line
var grip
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
var singular_started_at = -1
var new_card_indices = []

static func normalize_new_indices(values):
	if not values is Array: return []
	return values.filter(func(value):return (value is int or value is float) and value>=0 and value<50000 and value==int(value)).map(func(value):return int(value))

func configure(owner_board, codes, index = 0, already_open = false, id = "", already_shown = false, kind = "tc", new_indices = []):
	board = owner_board
	cards = codes.duplicate()
	revealed = index
	sealed = index == 0 and not already_open
	opening_id = str(id)
	pack_kind = str(kind)
	new_card_indices = normalize_new_indices(new_indices)
	set_meta("pack_kind",pack_kind)
	set_meta("pack_card_count",cards.size())
	singular_shown = already_shown
	custom_minimum_size = Vector2(1080, 600)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	resized.connect(rebuild)
	return self

func _ready():
	board.hover_feedback(self,1.015)
	rebuild()

func rebuild():
	if not is_inside_tree() or board == null or animating: return
	if is_instance_valid(return_tween):return_tween.kill()
	dragging=false
	rotating=false
	for child in get_children(): child.queue_free()
	current = null
	packet = null
	packet_closed = null
	packet_opened_art = null
	origin = Vector2(size.x / 2.0 - 148, 82)
	# Printed body center is x=450 in the base 896px artwork. The two Atlas
	# frames register that body at the same point, including the torn flap.
	packet_origin = Vector2(origin.x + 148.0 - (450.0 - PackArt.FRAME.position.x) / PackArt.FRAME.size.x * PACK_ART_SIZE.x, origin.y - 52.0)
	if pack_kind in ["normal_card","halloween"]: packet_origin = Vector2(origin.x + 148.0 - PACK_ART_SIZE.x * .5,origin.y - 52.0)
	opening_stage = "sealed" if sealed else "cards"
	set_meta("opening_stage", opening_stage)
	caption=board.label("Rasga el borde superior" if sealed else "Mantén y arrastra para girar",19,board.MINT)
	if board.mobile_layout:caption.add_theme_color_override("font_color",Color("fff3d9"))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.position = Vector2(0, 10)
	caption.size = Vector2(size.x, 38)
	add_child(caption)
	if not preview_only and revealed >= cards.size(): return
	layers = Control.new()
	layers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layers)
	for i in range(mini(cards.size()-1,revealed+1), revealed - 1, -1):
		var image = board.catalog_image(cards[i], 296, 402)
		image.position = origin
		image.size = Vector2(296, 402)
		image.pivot_offset = image.size * .5
		image.rotation = 0.0
		# Identical bounds and no offsets: the next card is already behind this
		# one, without a rotated edge revealing its rarity before the gesture.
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
		make_seam()
	hint=board.label("Desliza de lado a lado" if sealed else "%d / %d   ·   Desliza para avanzar"%[revealed+1,cards.size()],17,board.GOLD)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.position = Vector2(0,524)
	hint.size = Vector2(size.x,38)
	add_child(hint)
	if board.mobile_layout:hint.add_theme_color_override("font_color",Color("fff3d9"))
	set_meta("pack_reveal",true)
	show_singular_if_needed()

func show_singular_if_needed():
	if sealed or not preload("res://deck_rules.gd").canonical(cards[revealed]) in SINGULARS or not is_instance_valid(current):return
	if singular_shown:
		# Container layout may resize this instance just after _ready. Continue the
		# existing sweep on its new card node without replaying sound or arrival.
		if singular_started_at >= 0:
			var elapsed = float(Time.get_ticks_msec() - singular_started_at) / 1000.0
			if elapsed < 1.25: apply_singular_visual(elapsed)
		return
	singular_shown = true
	singular_started_at = Time.get_ticks_msec()
	singular_arrived.emit(opening_id+":"+str(revealed))
	apply_singular_visual(0.0)
	board.sound.play_effect("singular")

func apply_singular_visual(elapsed):
	current.set_meta("singular_highlight",cards[revealed])
	var front_texture=current.texture
	for child in layers.get_children():
		if child!=current:child.hide()
	current.pivot_offset=Vector2(148,201)
	current.set_meta("singular_spin",true)
	caption.hide()
	animating=true
	var spin=current.create_tween()
	spin.tween_method(update_singular_pose.bind(front_texture),elapsed,1.25,maxf(1.25-elapsed,.01))
	spin.tween_callback(func():
		if is_instance_valid(current):current.texture=front_texture;current.scale=Vector2.ONE
		if is_instance_valid(layers):
			for child in layers.get_children():child.show()
		if is_instance_valid(caption):caption.show()
		animating=false
	)
	var shine = ShaderMaterial.new()
	shine.shader = SingularShader
	var initial = lerpf(-0.3,1.4,clampf(elapsed / .8,0.0,1.0))
	shine.set_shader_parameter("shine_progress",initial)
	current.material = shine
	var sparkles = Sparkles.new()
	sparkles.elapsed = elapsed
	sparkles.position = origin
	sparkles.size = Vector2(296,402)
	add_child(sparkles)
	var sweep = current.create_tween()
	sweep.tween_method(func(value): shine.set_shader_parameter("shine_progress",value),initial,1.4,maxf(.8-elapsed,.01))

func update_singular_pose(elapsed,front_texture):
	if not is_instance_valid(current):return
	var progress=clampf(elapsed/1.25,0.0,1.0)
	var angle=clampf((elapsed-.15)/.95,0.0,1.0)*TAU
	var face=cos(angle)
	var zoom=1.26
	if elapsed<.15:zoom=lerpf(1.0,1.26,1.0-pow(1.0-clampf(elapsed/.15,0.0,1.0),2))
	elif elapsed>1.10:zoom=lerpf(1.26,1.0,clampf((elapsed-1.10)/.15,0.0,1.0))
	current.scale=Vector2(maxf(absf(face),.025)*zoom,zoom)
	current.texture=front_texture if face>=0 else board.asset_texture("dorso.jpg")
	for child in current.get_children():
		if child is CanvasItem:child.visible=face>=0
	current.set_meta("singular_spin_progress",progress)

func make_seam():
	seam=Line2D.new()
	seam.width=2.5
	seam.default_color=Color("ffedb9")
	seam.points=PackedVector2Array([Vector2(29,70),Vector2(297,70)])
	packet.add_child(seam)
	cut_line=Line2D.new()
	cut_line.width=5
	cut_line.default_color=Color("ffcb57")
	packet.add_child(cut_line)
	grip=Polygon2D.new()
	grip.polygon=PackedVector2Array([Vector2(-12,-10),Vector2(0,-10),Vector2(12,0),Vector2(0,10),Vector2(-12,10),Vector2(0,0)])
	grip.color=Color("ffda7a")
	grip.position=Vector2(35,70)
	packet.add_child(grip)
	if board.animations_enabled:
		var pulse=grip.create_tween().set_loops()
		pulse.tween_property(grip,"position:x",62.0,.62).set_trans(Tween.TRANS_SINE)
		pulse.tween_property(grip,"position:x",35.0,.62).set_trans(Tween.TRANS_SINE)

func trace_tear():
	var direction=signf(travel)
	var amount=clampf(absf(travel)/CUT,0,1)
	cut_line.clear_points()
	grip.visible=amount<0.02
	for i in range(1+int(32*amount)):
		var x=29+i*268.0/32
		cut_line.add_point(Vector2(x if direction>0 else 326-x,70+sin(i*4.8)*2.2))
	packet.rotation=direction*amount*.014
	hint.text="Suelta para romper" if amount>=1 else "Desliza de lado a lado"

func turn(pose):
	if not is_instance_valid(current):return
	angles=pose
	turn_material.set_shader_parameter("angles",pose)
	current.texture=face if cos(pose.x)>=0 else board.asset_texture("dorso.jpg")
	for child in current.get_children():child.visible=false

func reset_pose():
	if not is_instance_valid(current):return
	current.position=origin
	current.rotation=0
	current.texture=face
	current.material=face_material
	current.scale=Vector2.ONE
	for child in current.get_children():child.show()
	for child in layers.get_children():child.show()
	rotating=false
	angles=Vector2.ZERO

func begin_turn():
	rotating=true
	turn_material=ShaderMaterial.new()
	turn_material.shader=TurnShader
	current.material=turn_material
	for child in layers.get_children():
		if child!=current:child.hide()
	current.position=origin
	current.rotation=0

func relax():
	return_tween=current.create_tween()
	if rotating:
		var target=Vector2(roundf(angles.x/TAU)*TAU,0)
		return_tween.tween_method(turn,angles,target,.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		return_tween.tween_property(current,"position",origin,.18)
		return_tween.parallel().tween_property(current,"rotation",0.0,.18)
	return_tween.tween_callback(reset_pose)

func _gui_input(event):
	if animating or (not preview_only and revealed>=cards.size()):return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			var hit=Rect2(packet_origin+Vector2(0,9),Vector2(326,132)) if sealed else Rect2(origin,Vector2(296,402))
			if not hit.has_point(event.position):return
			if is_instance_valid(return_tween):return_tween.kill()
			if not sealed:reset_pose()
			dragging=true
			travel=0
			start_point=event.position
			started_at=Time.get_ticks_msec()
			accept_event()
		elif dragging:
			dragging=false
			if sealed:
				if absf(travel)>=CUT:open_packet()
				else:
					travel=0
					trace_tear()
			elif not rotating and absf(travel)>=102:slide_card()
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
			if not rotating and (Time.get_ticks_msec()-started_at>=220 or absf(delta.y)>absf(delta.x)+14):
				begin_turn()
			if rotating:turn(Vector2(clampf(delta.x*PI/132.0,-TAU,TAU),clampf(-delta.y*.006,-.5,.5)))
			else:
				current.position=origin+Vector2(travel,delta.y*.23)
				current.rotation=clampf(travel*.0012,-.23,.23)
		accept_event()

func _notification(what):
	if what in [NOTIFICATION_SCROLL_BEGIN,NOTIFICATION_APPLICATION_FOCUS_OUT] and dragging:
		dragging=false
		travel=0
		if sealed:trace_tear()
		else:reset_pose()

func arrive():
	if not is_inside_tree() or animating or sealed or not board.animations_enabled:return
	if not is_instance_valid(layers):return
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
	seam.hide()
	grip.hide()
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
		rip.tween_property(cut_line,"modulate:a",0.0,.14)
		rip.tween_property(packet,"position:y",packet_origin.y+14,.16)
		await rip.finished
	set_opening_stage("opened")
	if board.animations_enabled:
		var fall=create_tween().set_parallel(true)
		fall.tween_property(packet,"position:y",packet_origin.y+220,.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall.tween_property(packet,"modulate:a",0.0,.3)
		await fall.finished
	if preview_only:
		torn.emit()
		return
	animating=false
	set_opening_stage("cards")
	rebuild()
	arrive()

func slide_card():
	if animating or sealed or dragging or not is_instance_valid(current): return
	if is_instance_valid(return_tween):return_tween.kill()
	if rotating:reset_pose()
	animating = true
	current.rotation = 0.0
	board.sound.play_effect("sobre_carta")
	var direction = 1.0 if travel >= 0 else -1.0
	var tween = create_tween().set_parallel(true)
	tween.tween_property(current,"position",origin+Vector2(direction*520,0),.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(current,"rotation",direction*.3,.2)
	tween.tween_property(current,"modulate:a",0.0,.20)
	await tween.finished
	revealed += 1
	singular_shown=false;singular_started_at=-1
	animating = false
	progress_changed.emit(revealed)
	if revealed >= cards.size():
		finished.emit()
	else:
		rebuild()
