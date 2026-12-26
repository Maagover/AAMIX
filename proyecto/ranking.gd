extends RefCounted

const RULES = [
	"Solo cuentan las partidas multijugador.",
	"Abandonar una partida cuenta como derrota.",
	"Las revanchas también cuentan.",
	"Cancelar antes de empezar no afecta al Elo.",
	"Apareces en el ranking tras tu primera partida."
]
var b
var rows=[]
var state=""
var owner=""
var ticket=0
var last_result=""
var animation_start=0
var departure={}

func _init(board):
	b=board

func active():
	return b.screen=="multiplayer" and b.online_ui.section=="ranking" and b.online.room.is_empty() and b.account.player_id()==owner

func open():
	ticket+=1
	var current=ticket
	owner=b.account.player_id()
	rows=[]
	state="Cargando ranking…"
	b.online_ui.section="ranking"
	b.render()
	if b.account.service_url.is_empty():
		state="Ranking disponible en el juego oficial."
		b.render()
		return
	var available=await b.online.acquire_control()
	if current!=ticket or not active():return
	if not available:
		state="No se pudo cargar el ranking."
		b.render()
		return
	var reply=await b.online.request("aamix_ranking",{})
	if current!=ticket or not active():return
	if reply.get("ok",false) and reply.data.get("players") is Array:
		rows=reply.data.players
		state=""
	else:state="No se pudo cargar el ranking."
	b.render()

func back():
	ticket+=1
	b.online_ui.section="private"
	b.render()

func draw():
	var mobile=b.mobile_layout
	var list
	var footer
	var header
	if mobile:
		list=b.mobile.page("Ranking",back,false)
		footer=b.mobile.page_root
		header=b.box(b.panel(footer),false,8)
		footer.move_child(header.get_parent(),1)
	else:
		var center=CenterContainer.new()
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		b.add_child(center)
		footer=b.box(b.panel(center),true,12)
		footer.custom_minimum_size=Vector2(700,730)
		footer.add_child(b.centered_label("Ranking",30,b.GOLD))
		header=b.box(footer,false,8)
		var scroll=ScrollContainer.new()
		scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		footer.add_child(scroll)
		list=b.fill(b.box(scroll,true,8))
	var names=b.fill(b.label("Puesto       Jugador",17))
	names.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	header.add_child(names)
	var help=b.button("?",rules)
	help.custom_minimum_size=Vector2(44,44)
	help.tooltip_text="Reglas del ranking"
	header.add_child(help)
	var points=b.centered_label("Elo",17,b.GOLD)
	points.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	points.custom_minimum_size.x=52
	header.add_child(points)
	var mine=null
	if state!="":
		list.add_child(b.centered_label(state,18))
		if state.begins_with("No se"):list.add_child(b.button("Reintentar",open))
	elif rows.is_empty():
		list.add_child(b.centered_label("Aún no hay jugadores clasificados.",17))
	else:
		for player in rows:
			if player.mine:mine=player
			row(list,player)
	if mine!=null:row(footer,mine,true)
	elif state=="":footer.add_child(b.centered_label("Sin clasificar   ·   1.000 Elo",18,b.GOLD))
	if not mobile:footer.add_child(b.button("Volver",back))

func row(parent,player,pinned=false):
	var tile=b.button("",profile.bind(player),false,player.mine)
	tile.custom_minimum_size.y=60
	tile.set_meta("rank_row",player.position)
	tile.set_meta("pinned",pinned)
	parent.add_child(tile)
	var line=b.box(tile,false,8)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left=8
	line.offset_right=-12
	line.alignment=BoxContainer.ALIGNMENT_CENTER
	var rank_label=b.centered_label("#%d"%player.position,17)
	rank_label.custom_minimum_size.x=48
	line.add_child(rank_label)
	var art=CenterContainer.new()
	art.add_child(b.profiles.avatar(str(player.avatar_code),40))
	line.add_child(art)
	var title=b.fill(b.label("Tú" if pinned else str(player.name),18))
	title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	title.clip_text=true
	line.add_child(title)
	line.add_child(b.centered_label("%d"%player.elo,20))
	for n in b.interface_nodes(line):
		if n is Control:n.mouse_filter=Control.MOUSE_FILTER_IGNORE
		if n is Label:
			n.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			if player.mine and not b.dark_theme:n.add_theme_color_override("font_color",Color("30200e"))

func dialog(title):
	var center=b.overlay("ranking_detail")
	var body=b.box(b.panel(center),true,14)
	body.custom_minimum_size.x=368 if b.mobile_layout else 520
	var heading=b.centered_label(title,23,b.GOLD)
	heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(heading)
	body.add_child(b.button("Volver",b.close_overlay.bind(center.get_parent())))
	return body

func rules():
	var body=dialog("Reglas del ranking")
	for i in range(RULES.size()):
		var line=b.label("%d.  %s"%[i+1,RULES[i]],17)
		line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		body.add_child(line)
	body.move_child(body.get_child(1),-1)

func profile(player):
	var body=dialog(str(player.name))
	var art=CenterContainer.new()
	art.add_child(b.profiles.avatar(str(player.avatar_code),86))
	body.add_child(art)
	body.add_child(b.centered_label("Puesto %d   ·   %d Elo"%[player.position,player.elo],21))
	var games=int(player.wins+player.losses)
	for item in [["Partidas",games],["Victorias",player.wins],["Derrotas",player.losses],["Porcentaje de victorias","%.1f %%"%(100.0*player.wins/maxi(games,1))]]:
		var line=b.box(body,false,10)
		line.add_child(b.fill(b.label(item[0],18)))
		line.add_child(b.label(str(int(item[1])) if not item[1] is String else item[1],18))
	body.move_child(body.get_child(1),-1)

func result(parent,room):
	if not room.get("elo") is Dictionary:return
	var initial=int(room.elo.before)
	var change=int(room.elo.delta)
	var id=str(room.room_id)+b.account.player_id()
	var line=b.box(parent,false,14)
	line.alignment=BoxContainer.ALIGNMENT_CENTER
	var counter=b.centered_label("",22,b.TEXT)
	counter.custom_minimum_size.x=122
	counter.set_meta("elo_result",true)
	line.add_child(counter)
	var positive=Color("86eac2") if b.dark_theme else Color("176644")
	var negative=Color("ff998e") if b.dark_theme else Color("ad3429")
	var gain=b.centered_label("%+d"%change,21,positive if change>=0 else negative)
	line.add_child(gain)
	var update=func(value):counter.text="%d Elo"%roundi(value)
	# Rendering can restart after a realtime update. Resume on the same timeline.
	if last_result!=id:
		last_result=id
		animation_start=Time.get_ticks_msec()
	var elapsed=(Time.get_ticks_msec()-animation_start)/1000.0
	if elapsed>=.88 or not b.animations_enabled:
		update.call(initial+change)
		return
	var frame=func(t):
		gain.modulate.a=smoothstep(.1,.34,t)
		var progress=clampf((t-.15)/.73,0,1)
		update.call(initial+change*(1.0-pow(1.0-progress,3)))
	frame.call(elapsed)
	line.create_tween().tween_method(frame,elapsed,.88,.88-elapsed)

func lobby_result(parent):
	if departure.get("owner","")==b.account.player_id() and not departure.is_empty():
		result(parent,departure)
