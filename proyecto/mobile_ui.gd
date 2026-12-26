extends RefCounted
## Portrait presentation of the existing client. Rules and service calls stay shared.
var b
var page_root
var page_margin
var builder_tab = "library"
var bold = FontVariation.new()
var builder_grid
var builder_empty
var builder_counts
var last_screen = ""
var pack_selection = {}
var gestures = preload("res://mobile_gestures.gd").new()
const INK = Color("493720")
const RESTOS = preload("res://restos_art.gd")

const WIDTH = 480.0
const FRIENDS_PATH = "M11 8a3.5 3.5 0 1 1-7 0a3.5 3.5 0 1 1 7 0M2 20v-1a5.5 5.5 0 0 1 11 0v1H2M15 5a3.5 3.5 0 1 1 0 7M16 14q6 0 6 6h-6"

func _init(board):
	b = board
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.65

func emphasize(node):
	node.add_theme_font_override("font",bold)
	return node

func space(parent, height=0, expand=false):
	var pad=Control.new()
	pad.mouse_filter=Control.MOUSE_FILTER_IGNORE
	pad.custom_minimum_size.y=height
	if expand:pad.size_flags_vertical=Control.SIZE_EXPAND_FILL
	parent.add_child(pad)
	return pad

func sheet(parent, padding=12, selected=false):
	var panel=b.panel(parent)
	var style=b.panel_style("gold" if selected else "white")
	if not b.dark_theme:
		style.bg_color=Color("ffedbc") if selected else Color("fcf8f1")
		style.border_color=Color("d7a342") if selected else Color("dcc69f")
	style.set_corner_radius_all(12)
	style.set_content_margin_all(padding)
	panel.add_theme_stylebox_override("panel",style)
	return panel

func center_art(parent,art):
	var center=CenterContainer.new()
	parent.add_child(center)
	center.add_child(art)
	return center

func compact(node, height=42, font_size=15):
	node.custom_minimum_size.y=height
	node.add_theme_font_size_override("font_size",font_size)
	for state in ["normal","hover","pressed","disabled"]:
		var skin=node.get_theme_stylebox(state).duplicate()
		skin.content_margin_left=5
		skin.content_margin_right=5
		node.add_theme_stylebox_override(state,skin)
	return node

func refresh():
	if b.screen in ["friends","trades"]:b.social_ui.reload()
	elif b.screen=="multiplayer":b.online.discover()
	elif b.account.signed_in() and not b.collection.busy:b.collection.load_inventory()
	else:b.render()

func sync_message():
	if b.collection.busy: return "Sincronizando…"
	if not b.collection.status.is_empty(): return b.collection.status
	return "Cuenta sin sincronizar"

func wait_for_inventory():
	if b.collection.busy:
		b.show_notice("Tu cuenta",sync_message())
		return
	var center=b.overlay("notice")
	var shade=center.get_parent()
	var body=b.box(sheet(center,16),true,14)
	body.custom_minimum_size.x=364
	text(body,sync_message(),18,true)
	button(body,"Reintentar carga",func():b.close_overlay(shade);refresh(),false,true)
	button(body,"Volver",b.close_overlay.bind(shade))

func inventory_status(parent):
	var box=b.box(sheet(parent,12),true,8)
	text(box,sync_message(),17,true)
	if not b.collection.busy:button(box,"Reintentar carga",refresh,false,true)

func outline(parent):
	var frame=Panel.new()
	frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel",b.visual_theme.flat(Color.TRANSPARENT,Color("bc9743"),13))
	parent.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.offset_left=8
	frame.offset_top=8
	frame.offset_right=-8
	frame.offset_bottom=-8


func text(parent, value, size = 18, centered = false, color = null):
	var label = b.label(str(value),size,b.TEXT if color == null else color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if centered: label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if size>=20:emphasize(label)
	parent.add_child(label)
	return label

func button(parent, caption, action, disabled = false, primary = false):
	var node = b.button(caption,action,disabled,primary)
	node.custom_minimum_size.y = 50
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.add_theme_font_size_override("font_size",18)
	if primary:emphasize(node)
	parent.add_child(node)
	return node

func line_icon(path, side=24):
	var svg=Image.new()
	var markup='<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 24 24"><path d="%s" fill="none" stroke="#%s" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>'
	svg.load_svg_from_string(markup%[side,side,path,b.TEXT.to_html(false)])
	return ImageTexture.create_from_image(svg)

func icon(parent, caption, action):
	var node=compact(button(parent,"",action),44,23)
	node.custom_minimum_size=Vector2(44,44)
	node.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	node.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	node.tooltip_text=caption
	var art
	match caption:
		"Amigos":
			art=TextureRect.new()
			art.texture=line_icon(FRIENDS_PATH)
		"Tienda":art=preload("res://cart_icon.gd").new().configure(24)
		"Regalo":art=b.UIIcons.view("gift",26)
		"Ajustes":art=b.asset_image("estetica_v150/configuracion.png",24,24)
		"Recargar":art=b.UIIcons.view("reload",25)
		"Inicio","Volver":
			var path="M3 11L12 3L21 11M6 9V21H10V14H14V21H18V9" if caption=="Inicio" else "M20 12H4M11 5L4 12L11 19"
			art=TextureRect.new()
			art.texture=line_icon(path)
	if art!=null:
		var center=center_art(node,art)
		center.mouse_filter=Control.MOUSE_FILTER_IGNORE
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	else:node.text=caption
	return node

func page(title, back = Callable(), paper = true):
	# A fixed navigation strip and independent scroll area keep actions reachable.
	var center=CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(center)
	var margin=MarginContainer.new()
	margin.custom_minimum_size=Vector2(minf(WIDTH,b.size.x),b.size.y)
	page_margin=margin
	var pad=20 if b.screen in ["home","intro","single","multiplayer","challenges"] else 14
	for edge in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+edge,pad)
	center.add_child(margin)
	if b.screen in ["home","intro","gift_code"]:outline(b)
	var outer=b.box(margin,true,12)
	outer.set_meta("mobile_screen",b.screen)
	page_root=outer
	if title!="":
		var floating=b.screen in ["challenges","deck_builder"] or (b.screen=="cards" and b.cards_tab=="collection") or (b.screen=="packs" and b.collection.pending_opening is Dictionary)
		var compact_head=b.screen in ["shop","missions","event","deck_builder","friends","trades","packs","cards","challenges"]
		if not floating and not (b.screen=="account" and b.account.signed_in()) and b.screen not in ["fiesta","gift_code","multiplayer","friends","trades"]:
			center_art(outer,b.asset_image("logo_color.png",156 if compact_head else 224,39 if compact_head else 68,true))
		var head=b.box(outer if floating else sheet(outer,7),false,7)
		icon(head,"Volver",b.go_home if not back.is_valid() else back)
		var middle=b.box(head,true,1)
		b.fill(middle)
		middle.alignment=BoxContainer.ALIGNMENT_CENTER
		if floating:center_art(middle,b.asset_image("logo_color.png",150,37,true))
		if b.screen=="shop":
			var wallet=b.box(middle,false,6)
			text(wallet,title,20)
			wallet.add_child(RESTOS.view(22))
			text(wallet,"%d Restos"%b.collection.restos,15,true)
		else:text(middle,title,21,true)
		if b.screen in ["shop","cards","missions","event","challenges","decks","friends","trades","packs"] and b.account.signed_in():
			var reload=icon(head,"Recargar",refresh)
			reload.disabled=b.collection.busy or b.social.busy
		icon(head,"Inicio",b.deck_builder.leave.bind("home") if b.screen=="deck_builder" else b.go_home)
	var scroll=ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.set_meta("mobile_scroll",true)
	scroll.follow_focus=false
	outer.add_child(scroll)
	var shell=sheet(scroll,12) if paper else VBoxContainer.new()
	b.fill(shell)
	shell.size_flags_vertical=Control.SIZE_EXPAND_FILL
	if not paper:scroll.add_child(shell)
	var body=b.box(shell,true,12)
	b.fill(body)
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	return body

func resize_page():
	if b.screen=="table":refit_table()
	elif is_instance_valid(page_margin) and page_margin.is_inside_tree():
		page_margin.custom_minimum_size=Vector2(minf(WIDTH,b.size.x),b.size.y)

func route(parent,caption,action,glyph="",primary=false,disabled=false):
	var item=emphasize(button(parent,caption,action,disabled,primary))
	item.custom_minimum_size.y=68
	item.add_theme_font_size_override("font_size",20)
	if glyph in ["swords","dice","reload"]:
		item.icon=b.UIIcons.texture(glyph)
		item.expand_icon=true
		item.add_theme_constant_override("icon_max_width",40)
	elif glyph in ["friends","trade"]:
		item.icon=line_icon(FRIENDS_PATH if glyph=="friends" else "M3 7h17m-4-4 4 4-4 4M21 17H4m4 4-4-4 4-4",32)
	elif glyph!="":
		var symbol=b.centered_label(glyph,28,b.TEXT)
		symbol.position=Vector2(16,12)
		item.add_child(symbol)
	var arrow=b.centered_label("›",30,b.TEXT)
	item.add_child(arrow)
	arrow.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	arrow.offset_left=-38
	arrow.offset_right=-10
	arrow.offset_top=-22
	arrow.offset_bottom=22
	return item

func render_screen():
	if last_screen!="deck_builder":builder_tab="library"
	if b.screen!="packs":pack_selection.clear()
	last_screen=b.screen
	match b.screen:
		"intro": intro()
		"fiesta": b.festival_page()
		"home": home()
		"single": single()
		"tutorial": tutorial_intro()
		"decks", "gift": decks()
		"versus": versus()
		"account": account()
		"cards": cards()
		"shop": shop()
		"missions", "event", "gift_code", "packs": rewards()
		"challenges": challenges()
		"multiplayer": multiplayer()
		"friends", "trades": social()
		"deck_builder": builder()
		"table": table()
		_: return false
	if b.screen!="table":
		var edge=page_margin.get_theme_constant("margin_left")
		fit_tree(page_root,minf(WIDTH,b.get_viewport_rect().size.x)-2*edge)
	return true

func intro():
	var body = page("",Callable(),false)
	space(body,18,true)
	hero(body,252)
	space(body,16)
	var actions=b.box(body,true,16)
	actions.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	actions.custom_minimum_size.x=364
	compact(button(actions,"Iniciar sesión",b.open_account,false,true),62,22)
	compact(emphasize(button(actions,"Jugar como invitado",b.play_guest)),62,21)
	space(body,18,true)

func home():
	var body=page("",Callable(),false)
	space(body,6)
	var head=b.box(body,false,9)
	var profile=b.button("",b.open_account)
	profile.flat=true
	profile.tooltip_text="Mi cuenta"
	profile.custom_minimum_size=Vector2(52,52)
	center_art(profile,b.profiles.avatar(b.profiles.current_code(),48)).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for part in b.interface_nodes(profile):
		if part!=profile:part.mouse_filter=Control.MOUSE_FILTER_IGNORE
	head.add_child(profile)
	var identity=b.box(head,true,2)
	identity.alignment=BoxContainer.ALIGNMENT_CENTER
	b.fill(identity)
	var player=emphasize(text(identity,"Invitado" if b.guest else b.account.display_name(),17))
	player.max_lines_visible=1
	player.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	if not b.guest:
		var wallet=b.box(identity,false,4)
		wallet.add_child(RESTOS.view(18))
		text(wallet,("%d Restos"%b.collection.restos) if b.collection.loaded else "Sin sincronizar",14,false,Color("ffdb7b")).set_meta("reference_text",true)
	icon(head,"Amigos",b.social_ui.open_friends)
	icon(head,"Tienda",b.go_shop)
	icon(head,"Regalo",b.open_account_feature.bind("gift_code"))
	icon(head,"Ajustes",b.show_configuration)
	if not b.guest and not b.collection.loaded:inventory_status(body)
	space(body,22,true).size_flags_stretch_ratio=0.3
	hero(body,222 if b.festival_active() else 196)
	space(body,20)
	var actions=b.box(body,true,18)
	actions.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	actions.custom_minimum_size.x=364
	for option in [["Partida individual",b.open_single],["Multijugador",b.show_multiplayer],["Mi Colección",b.open_collection],["Misiones",b.open_account_feature.bind("missions")]]:
		var entry=emphasize(button(actions,option[0],option[1],false,option[0]=="Partida individual"))
		entry.custom_minimum_size.y=64
		entry.add_theme_font_size_override("font_size",22)
	if not b.festival_active() and not b.collection.active_events().is_empty():button(actions,"Evento activo",b.rewards.open_screen.bind("event"))
	space(body,16,true)

func hero(parent,height):
	var frame=Control.new();frame.custom_minimum_size.y=height;frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL;parent.add_child(frame)
	var art=b.HomeCards.new();art.size=Vector2(520,360)
	art.featured_texture=b.texture_code("0119");art.resource_texture=b.texture_code("0100")
	art.logo_texture=b.asset_texture("logo_color.png",true);art.animated=b.animations_enabled;frame.add_child(art)
	if b.screen=="home" and b.festival_active():
		b.festival_access(frame,art)
		return
	frame.resized.connect(fit_hero.bind(frame,art))
	fit_hero.call_deferred(frame,art)

func fit_hero(frame,art):
	if not is_instance_valid(frame) or not is_instance_valid(art):return
	var ratio=minf(frame.size.x/540.0,frame.size.y/400.0)
	art.scale=Vector2.ONE*ratio;art.position=Vector2((frame.size.x-520*ratio)/2.0,40*ratio)
	art.logo.set_meta("rest_position",Vector2(15,186))
	art.logo.position.y=186

func single():
	var body = page("Partida individual")
	if not b.guest and b.account.signed_in():
		if not b.collection.loaded: inventory_status(body)
		elif b.collection.gift==null and b.play_decks().is_empty():
			text(body,"Entra a Desafío AAMIX para elegir tu primer mazo.",17,true)
	route(body,"Partida aleatoria",b.open_random,"dice",true)
	route(body,"Desafío AAMIX",b.open_challenges,"swords",true)
	route(body,"Tutorial con Sam",b.tutorial.start)
	if b.started and b.game.winner == -1: button(body,"Continuar partida",func():b.screen="table";b.render())
	if b.event_battle_available(): button(body,"Partida de evento",b.open_event_battle)

	space(body,20,true)
	button(body,"Volver",b.go_home)

func tutorial_intro():
	var body=page("Tutorial con Sam",b.tutorial.leave)
	var center=CenterContainer.new();body.add_child(center)
	center.add_child(b.asset_image("actualizacion_v111/sam.png",190,190))
	text(body,"Hola, soy Sam. Vamos a practicar las reglas de AAMIX en el tablero.",23,true)
	button(body,"Comenzar",b.tutorial.begin,false,true)
	button(body,"Saltar tutorial",b.tutorial.leave)

func deck_row(parent, deck, action, caption = "Elegir", selected = false):
	var row=b.box(sheet(parent,10,selected),false,13)
	row.set_meta("mobile_deck",str(deck.get("id","")))
	var cover=b.button("",b.preview_deck.bind(deck))
	cover.flat=true
	cover.tooltip_text="Ver mazo"
	var room_picker=b.screen=="multiplayer"
	var cover_size=Vector2(74,96) if room_picker else (Vector2(106,142) if b.screen=="decks" else Vector2(88,116))
	cover.custom_minimum_size=cover_size
	row.add_child(cover)
	var art=b.deck_cover(deck,cover_size.x,cover_size.y)
	cover.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var info=b.box(row,true,6)
	b.fill(info)
	info.alignment=BoxContainer.ALIGNMENT_CENTER
	text(info,str(deck.nombre),20)
	var count=0
	var resources=0
	for entry in deck.cartas:
		count+=int(entry.cantidad)
		if b.game.catalog.get(entry.codigo,{}).get("clase","")=="Recurso":resources+=int(entry.cantidad)
	var summary="%d cartas"%count
	if b.screen=="cards":
		summary=("Borrador" if deck.get("draft",false) else ("Personalizado" if deck.get("custom",false) else "Obtenido"))+" · "+summary
	elif b.screen=="decks":summary+=" · %d Recursos"%resources
	text(info,summary,15)
	if room_picker:
		var select=compact(button(row,"",action,b.collection.busy or b.online.busy,selected),54,24)
		select.icon=line_icon("M4 12L10 18L20 6" if selected else "M12 3a9 9 0 1 1 0 18a9 9 0 1 1 0-18",22)
		select.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		select.custom_minimum_size.x=54
		select.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		select.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		select.tooltip_text=("Seleccionado: " if selected else "Elegir ")+str(deck.nombre)
		select.set_meta("room_deck",str(deck.id))
		return select
	var actions=b.box(info,false,5)
	compact(button(actions,caption,action,b.collection.busy,caption=="Elegir"),44,16)
	return actions

func decks():
	var gift=b.screen=="gift"
	var back=b.open_challenges if not gift and b.selected_challenge_stage>0 else b.open_single
	var body=page("Tu primer mazo" if gift else "Elige tu mazo",back)
	if gift:text(body,"Un mazo de regalo por cuenta.",18)
	else:text(body,"Desafío AAMIX" if b.selected_challenge_stage>0 else "Partida individual",18,true)
	var available=b.game.decklists if gift else b.play_decks()
	for i in range(available.size()):
		var deck=available[i]
		deck_row(body,deck,b.confirm_gift.bind(deck) if gift else b.start_match.bind(i))
	space(body,8,true)
	button(body,"Volver",back)

func versus():
	if b.pending_match.is_empty(): single();return
	var body = page("Fin de Año" if b.pending_match.has("festival") else "Preparar partida",b.festival_home if b.pending_match.has("festival") else return_to_decks)
	text(body,str(b.pending_match.opponent.nombre),26,true)
	var center = CenterContainer.new();body.add_child(center)
	center.add_child(b.deck_cover(b.pending_match.opponent,220,290))
	text(body,"Tu mazo: "+b.owned_or_guest_deck_name(b.pending_match.deck_id),20,true)
	if b.rewards.match_status != "": text(body,b.rewards.match_status,17)
	button(body,"Preparando…" if b.rewards.preparing else "Comenzar",b.begin_prepared_match,b.rewards.preparing or b.collection.busy or b.account.busy,true)

func return_to_decks():
	b.pending_match={}
	b.screen="decks"
	b.render()

func account():
	var body = social_panel("Mi cuenta",b.account_back) if b.account.signed_in() else page("Iniciar sesión",b.account_back)
	if b.account.password_recovery:
		password_form(body);return
	if b.account.signed_in():
		var row = b.box(body,false,12)
		row.add_child(b.profiles.avatar(b.profiles.current_code(),72))
		button(row,"Elegir foto de perfil",b.profiles.show_picker,not b.collection.loaded or b.collection.busy or b.account.busy)
		if not b.collection.loaded:inventory_status(body)
		elif b.collection.available_avatar_codes.is_empty():
			text(body,"Sin fotos disponibles",16,true)
			button(body,"Recargar perfil",refresh,b.collection.busy)
		text(body,b.account.display_name(),26,true)
		text(body,str(b.account.user.get("email","")),16,true)
		text(body,"Tu ID de jugador",16,true)
		b.account_field(body,"",b.account.player_id(),"","unused_identity",true)
		button(body,"Copiar ID",b.copy_player_id)
		remember_option(body)
		button(body,"Cerrar sesión",b.account.sign_out,b.account.busy or b.collection.busy)
		button(body,"Volver al inicio",b.go_home,false,true)
		return
	var tabs = b.box(body,false,8)
	button(tabs,"Ingresar",b.account_mode.bind(false),b.account.busy,not b.account_register)
	button(tabs,"Crear cuenta",b.account_mode.bind(true),b.account.busy,b.account_register)
	password_form(body)

func signed_body(title):
	if not b.account.signed_in(): b.screen="account";account();return null
	return page(title)

func remember_option(parent):
	if not b.mobile_layout and not b.account.remember_available():return
	var option=CheckBox.new()
	option.text="Recuérdame en este dispositivo"
	option.custom_minimum_size.y=46
	option.disabled=b.account.busy
	option.button_pressed=b.account.remember_me
	option.toggled.connect(func(enabled):
		if not b.account.set_remember_me(enabled,b.account_email,b.account_nickname):
			if is_instance_valid(option):option.set_pressed_no_signal(false))
	parent.add_child(option)
	if not b.account.storage_error.is_empty():text(parent,b.account.storage_error,15,true)

func password_form(parent):
	var recovering=b.account.password_recovery
	if recovering:text(parent,"Elige tu nueva contraseña.",18)
	if b.account_register and not recovering:b.account_field(parent,"Nombre visible",b.account_nickname,"Cómo te verán tus amigos","account_nickname",b.account.busy)
	if not recovering:b.account_field(parent,"Correo",b.account_email,"tu@correo.com","account_email",b.account.busy)
	var field=b.account_field(parent,"Nueva contraseña" if recovering else "Contraseña",b.account_password,"Mínimo 8 caracteres","account_password",b.account.busy)
	if b.account_register or recovering:b.account_field(parent,"Repetir contraseña",b.account_password_confirm,"Repite tu contraseña","account_password_confirm",b.account.busy)
	field.text_submitted.connect(func(_value):b.submit_password_account())
	if not recovering and not b.account_register:remember_option(parent)
	button(parent,"Guardar contraseña" if recovering else ("Crear cuenta" if b.account_register else "Ingresar"),b.submit_password_account,b.account.busy or not b.account.configured,true)
	if not recovering:
		button(parent,"Olvidé mi contraseña",func():b.account.request_password_reset(b.account_email),b.account.busy)
		text(parent,"Confirma tu cuenta con el enlace que recibirás por correo.",15)
	text(parent,b.account.status,16)
	if not recovering:button(parent,"Jugar como invitado",b.play_guest,b.account.busy)

func collection_tab(tab):
	b.screen="cards"
	b.select_cards_tab(tab)

func collection_tabs(parent):
	var tabs=b.box(parent,false,7)
	for item in [["Colección","collection"],["Mis Mazos","decks"],["Mis sobres","packs"]]:
		var packs=item[1]=="packs"
		var action=b.rewards.open_screen.bind("packs") if packs else collection_tab.bind(item[1])
		var active=b.screen=="packs" if packs else b.screen=="cards" and item[1]==b.cards_tab
		compact(button(tabs,item[0],action,false,active),44,16)

func tiles(parent,columns,gap=8):
	var grid=GridContainer.new()
	grid.columns=columns
	grid.set_meta("reference_grid",true)
	grid.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation",gap)
	grid.add_theme_constant_override("v_separation",12)
	parent.add_child(grid)
	return grid

func card_tile(parent,code,amount,width=76,show_name=false):
	var slot=b.box(parent,true,3)
	slot.custom_minimum_size.x=width
	var picture=b.button("",b.catalog_detail.bind(code))
	picture.custom_minimum_size=Vector2(width,width*1.37)
	picture.set_meta("mobile_catalog_card",code)
	slot.add_child(picture)
	if amount>0:
		var art=b.catalog_image(code,width,width*1.37)
		picture.add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		var empty=b.visual_theme.flat(Color("19392fc4"),Color("d2b578"),6)
		empty.set_content_margin_all(0)
		picture.add_theme_stylebox_override("normal",empty)
		picture.tooltip_text=str(code)
	var strip=b.box(sheet(slot,3) if show_name else slot,true,2)
	var ink=Color("fff8e7") if b.dark_theme else Color("251b11")
	var count=text(strip,str(code)+(" · ×%d"%amount if amount>0 else ""),13,true,ink)
	if show_name:count.set_meta("reference_text",true)
	if amount>0 and (show_name or b.screen=="cards"):
		var name_label=emphasize(text(strip,b.game.catalog[code].nombre,14,true,ink))
		if show_name:name_label.set_meta("reference_text",true)
	return slot

func cards():
	if not b.account.signed_in():b.screen="account";account();return
	var decks_view=b.cards_tab=="decks"
	var body=page("Mi Colección",b.go_home,decks_view)
	collection_tabs(body)
	if not b.collection.loaded:inventory_status(body);return
	if decks_view:
		for deck in b.collection.decks:
			var actions=deck_row(body,deck,b.preview_deck.bind(deck),"Ver")
			if deck.get("custom",false) or deck.get("editable",false):
				compact(button(actions,"Editar",b.deck_builder.open.bind(deck),b.collection.busy))
			if deck.get("custom",false):
				compact(button(actions,"Eliminar",b.confirm_delete_deck.bind(deck),b.collection.busy),42,14)
		button(page_root,"+ Crear mazo",b.deck_builder.open,b.collection.busy,true)
		return
	var codes=b.game.catalog.keys().filter(b.collection_card_visible)
	codes.sort()
	var total=0
	var collected=0
	for code in codes:
		total+=int(b.collection.cards.get(code,0))
		if int(b.collection.cards.get(code,0))>0:collected+=1
	text(body,"%d cartas · %d de %d coleccionadas"%[total,collected,codes.size()],16,true)
	var specials
	for family in ["normal","promocionales","exclusive"]:
		var selected=codes.filter(func(code):
			var d=b.game.catalog[code]
			if d.get("event_exclusive",false):return family=="exclusive"
			return (d.get("subcoleccion","")=="promocionales")==(family=="promocionales") and family!="exclusive")
		if selected.is_empty():continue
		if family!="normal":
			if specials==null:
				specials=b.box(sheet(body,8),true,12)
			text(specials,"Promocionales" if family=="promocionales" else "Cartas exclusivas",18,true)
		var rows=b.box(body if family=="normal" else specials,true,12)
		var width=78 if family=="normal" else 72
		for start in range(0,selected.size(),5):
			var row=b.box(rows,false,8)
			row.alignment=BoxContainer.ALIGNMENT_CENTER
			row.set_meta("collection_row",true)
			for code in selected.slice(start,start+5):
				card_tile(row,code,int(b.collection.cards.get(code,0)),width)

func shop():
	var body=signed_body("Tienda")
	if body==null:return
	if not b.collection.loaded:inventory_status(body);return
	if not b.shop.pending_purchase.is_empty():button(body,"Reintentar compra pendiente",b.shop.complete_purchase,b.collection.busy,true)
	var grid=tiles(body,4,6)
	var available=b.collection.shop.duplicate()
	available.sort_custom(func(a,c):return int(a.price)<int(c.price) if a.price!=c.price else str(a.code)<str(c.code))
	for entry in available:
		if not b.game.catalog.has(entry.code):continue
		var d=b.game.catalog[entry.code]
		if d.clase=="Recurso" or d.get("subcoleccion","") in ["promocionales","promocional"]:continue
		var item=b.box(sheet(grid,4),true,4)
		var pic=b.button("",b.catalog_detail.bind(entry.code))
		pic.custom_minimum_size=Vector2(86,118)
		item.add_child(pic)
		var art=b.catalog_image(entry.code,86,118)
		pic.add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var disabled=b.collection.busy or not b.shop.pending_purchase.is_empty() or b.collection.restos<int(entry.price)
		compact(button(item,"%d Restos"%entry.price,b.shop.confirm_purchase.bind(str(entry.code),int(entry.price)),disabled,true),40,13)

func prepare_pack(kind,all_packs=false):
	if b.collection.busy or b.rewards.opening_in_flight:return
	pack_selection={"kind":kind,"all":all_packs,"owner":b.account.player_id()}
	b.render()

func cancel_pack():
	pack_selection.clear()
	b.render()

func submit_tear():
	if pack_selection.is_empty():return
	var selection=pack_selection
	pack_selection={}
	if b.screen!="packs" or selection.owner!=b.account.player_id() or b.collection.pending_opening is Dictionary:return
	b.rewards.start_opening(selection.kind,selection.all)

func rewards():
	if not b.account.signed_in():b.screen="account";account();return
	if pack_selection.get("owner","")!=b.account.player_id() or b.collection.pending_opening is Dictionary:pack_selection.clear()
	var preparing=b.screen=="packs" and not pack_selection.is_empty()
	var opening=b.screen=="packs" and (preparing or b.collection.pending_opening is Dictionary)
	if b.screen=="event" and b.collection.active_events().is_empty():
		b.screen="missions"
		b.rewards.mission_tab="daily"
	var title={"missions":"Misiones","event":"Misiones","gift_code":"Código de regalo","packs":"Mis sobres" if opening else "Mi Colección"}[b.screen]
	if b.screen=="missions" and b.rewards.mission_tab=="event":b.rewards.mission_tab="daily"
	var body=page(title,cancel_pack if preparing else b.go_home,not opening and b.screen in ["event","packs"])
	if not b.collection.loaded and b.screen in ["missions","event","packs"]:
		inventory_status(body)
		return
	if b.screen in ["missions","event"]:
		var tabs=b.box(sheet(body,7),false,6)
		for entry in [["Diarias","daily"],["Históricas","lifetime"],["Evento","event"]]:
			if entry[1]=="event" and b.collection.active_events().is_empty():continue
			var active=b.screen=="event" if entry[1]=="event" else b.screen!="event" and b.rewards.mission_tab==entry[1]
			compact(button(tabs,entry[0],select_mission_tab.bind(entry[1]),false,active),44,16)
		if b.screen=="event":b.rewards.render_event(body)
		elif b.collection.missions.is_empty() and b.collection.mission.is_empty():
			if b.collection.busy:text(body,"Cargando misiones…",18,true)
			else:
				text(body,"Misiones sin sincronizar",18,true)
				button(body,"Recargar misiones",refresh,false,true)
		else:
			b.rewards.render_mission(body)
	elif b.screen=="gift_code":
		space(body,20,true)
		center_art(body,b.UIIcons.view("gift",90))
		space(body,32)
		var form=b.box(sheet(body,20),true,16)
		b.rewards.render_code(form)
		form.get_child(0).hide()
		button(form,"Volver",b.go_home)
		space(body,30,true)
	elif preparing:
		var preview=preload("res://pack_reveal.gd").new().configure(b,[],0,false,"",false,pack_selection.kind)
		preview.preview_only=true
		preview.custom_minimum_size=Vector2(0,570)
		preview.torn.connect(submit_tear,CONNECT_ONE_SHOT)
		body.add_child(preview)
		if pack_selection.all:text(body,"Se abrirán todos los sobres de este tipo.",16,true,Color("fff3d9"))
	elif opening:
		b.rewards.render_packs(body)
		for child in body.get_children():
			if child.has_meta("pack_reveal"):pack_controls(body,child)
	else:
		collection_tabs(body)
		if b.rewards.opening_in_flight:
			text(body,"Preparando tus cartas…",20,true)
			return
		var kinds=[["tc",b.collection.packs,"Sobres TC",preload("res://pack_art.gd")],["normal_card",b.collection.normal_packs,"Carta aleatoria",preload("res://normal_pack_art.gd")],["halloween",b.collection.halloween_packs,"AAMIX Halloween",preload("res://halloween_pack_art.gd")]]
		var empty=true
		for pack in kinds:
			if int(pack[1])<=0:continue
			empty=false
			var row=b.box(sheet(body),false,12)
			var art=TextureRect.new()
			art.texture=pack[3].texture(false)
			art.custom_minimum_size=Vector2(88,136)
			art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(art)
			var info=b.box(row,true,8)
			b.fill(info)
			info.alignment=BoxContainer.ALIGNMENT_CENTER
			text(info,pack[2],21)
			text(info,"%d disponibles"%int(pack[1]),16)
			var actions=b.box(info,false,7)
			var busy=b.collection.busy or b.rewards.opening_in_flight
			var retry=not b.rewards.opening_request.is_empty()
			if retry and pack[0]!=b.rewards.opening_request_kind:continue
			if retry:
				compact(button(actions,"Reintentar",prepare_pack.bind(pack[0],b.rewards.opening_request_all),busy,true),46,16)
			else:
				compact(button(actions,"Elegir uno",prepare_pack.bind(pack[0]),busy,true),46,16)
				if int(pack[1])>1:compact(button(actions,"Elegir todos",prepare_pack.bind(pack[0],true),busy),46,16)
		if empty:text(body,"No tienes sobres por abrir",22,true)
	if b.collection.status!="":text(body,b.collection.status,16)

func pack_controls(body,reveal):
	reveal.custom_minimum_size=Vector2(0,570)
	var advance=button(body,"Continuar",func():
		if reveal.animating or reveal.revealed>=reveal.cards.size():return
		if not reveal.sealed:reveal.slide_card(),false,true)
	var update=func():
		if not is_instance_valid(reveal):return
		advance.visible=not reveal.sealed
	reveal.packet_opened.connect(update)
	reveal.progress_changed.connect(func(_index):update.call())
	update.call()

func select_mission_tab(tab):
	if tab=="event" and b.festival_active():b.festival_home();return
	b.rewards.mission_tab=tab
	b.screen="event" if tab=="event" else "missions"
	b.render()

func mission_row(parent,model,action):
	var holder=sheet(parent,10)
	holder.set_meta("mission_card",true)
	var row=b.box(holder,false,8)
	var claimed=bool(model.get("claimed",false))
	var ready=bool(model.get("ready",false)) and not claimed
	var art=b.box(row,false,2)
	for prize in model.prizes.slice(0,2):
		if prize.kind=="avatar":art.add_child(b.profiles.avatar(prize.code,38))
		else:
			var icon=TextureRect.new()
			icon.texture=prize.texture
			icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.custom_minimum_size=Vector2(38,56)
			icon.set_meta("mission_reward_icon",prize.kind)
			art.add_child(icon)
	var info=b.box(row,true,5)
	info.alignment=BoxContainer.ALIGNMENT_CENTER
	b.fill(info)
	emphasize(text(info,model.title,17))
	var subtitle=text(info,"Recompensa · "+model.caption,14,false,b.MUTED)
	var bar
	if int(model.goal)>1:
		bar=ProgressBar.new()
		bar.show_percentage=false
		bar.max_value=model.goal
		bar.value=model.progress
		bar.custom_minimum_size.y=9
		bar.add_theme_stylebox_override("background",b.visual_theme.flat(Color("e1d8c6")))
		bar.add_theme_stylebox_override("fill",b.visual_theme.flat(Color("be8221")))
		info.add_child(bar)
	var controls=b.box(row,true,4)
	controls.alignment=BoxContainer.ALIGNMENT_CENTER
	text(controls,"%d / %d"%[model.progress,model.goal],15,true)
	var claim=compact(button(controls,"Recibido" if claimed else ("Al ganar" if model.has("pending_hint") else "Reclamar"),action,not ready or b.collection.busy,ready),42,15)
	claim.custom_minimum_size.x=100
	claim.set_meta("mission_reward_button",true)
	if b.screen!="missions" or b.rewards.mission_tab=="daily":row.move_child(art,-1)
	return {"shell":holder,"row":row,"subtitle":subtitle,"bar":bar,"icon":claim}

func settings():
	var center=b.overlay("configuration")
	var shade=center.get_parent()
	var body=b.box(sheet(center,20),true,14)
	body.custom_minimum_size.x=366
	var heading=b.box(body,false,10)
	heading.add_child(b.asset_image("estetica_v150/configuracion.png",31,31))
	text(heading,"Configuración",24)
	for item in [["Juego",b.show_game_settings,"+"],["Sonido",b.show_audio_settings,""],["Visuales",b.show_visual_settings,""]]:
		route(body,item[0],func():b.close_overlay(shade);item[1].call(),item[2])
	button(body,"Volver",b.close_overlay.bind(shade),false,true)

func return_settings(shade):
	b.close_overlay(shade)
	settings()

func challenges():
	if not b.account.signed_in():b.screen="account";account();return
	var body=page("Desafío AAMIX",b.open_single)
	body.set_meta("challenge_body",true)
	var definition=b.CHALLENGES[b.challenge_page]
	var state=b.challenge_state(definition.stage)
	if state.is_empty():
		text(body,"Progreso sin sincronizar",18,true)
		button(body,"Recargar desafíos",refresh,b.collection.busy,true)
		return
	text(body,"Nivel %d" % definition.stage,27,true)
	if not state.get("unlocked",false):
		space(body,24,true)
		var lock=b.UIIcons.view("lock",124)
		lock.set_meta("locked_challenge",definition.stage)
		center_art(body,lock)
		text(body,"Bloqueado",25,true)
		text(body,"Gana el nivel anterior para continuar.",18,true)
		space(body,24,true)
	else:
		text(body,definition.title,24,true)
		var center=CenterContainer.new();body.add_child(center);center.add_child(b.deck_cover(definition.deck_id,170,220))
		if b.challenge_ui==null:b.challenge_ui=preload("res://challenge_ui.gd").new(b)
		var completed=bool(state.get("completed",false))
		b.challenge_ui.mission_row(body,definition.stage,{"id":"first_victory","title":"Primera victoria","goal":1,"progress":1 if completed else 0,"claimed":completed,"can_claim":false,"reward_packs":definition.reward_packs,"reward_cover":definition.has("reward_cover")})
		for mission in state.get("missions",[]):b.challenge_ui.mission_row(body,definition.stage,mission)
		button(body,"Volver a jugar" if completed else "Jugar nivel",b.choose_challenge.bind(definition.stage),b.collection.busy,true)
	text(page_root,"Desliza hacia los lados para cambiar de nivel",15,true,Color("fff3d9"))
	var controls=b.box(page_root,false,8)
	controls.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	button(controls,"Anterior",challenge_page.bind(-1),b.challenge_page<=0)
	text(b.box(sheet(controls,10)),"%d / %d" % [b.challenge_page+1,b.CHALLENGES.size()],18,true).custom_minimum_size.x=80
	button(controls,"Siguiente",challenge_page.bind(1),b.challenge_page>=b.CHALLENGES.size()-1)

func challenge_page(delta):
	if b.screen!="challenges" or not b.overlay_shades.is_empty():return
	var next=clampi(b.challenge_page+delta,0,b.CHALLENGES.size()-1)
	if next==b.challenge_page:return
	b.challenge_page=next
	b.render()
	if b.animations_enabled:
		for content in b.interface_nodes(page_root):
			if content.has_meta("challenge_body"):
				content.modulate.a=0.5
				var tween=content.create_tween().set_parallel(true)
				var left=content.get_parent().get_theme_stylebox("panel").get_content_margin(SIDE_LEFT)
				tween.tween_method(func(x):content.position.x=left+x,delta*70.0,0.0,.21).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				tween.tween_property(content,"modulate:a",1.0,.19)

func social_panel(title,back):
	var area=page(title,back,false)
	area.alignment=BoxContainer.ALIGNMENT_CENTER
	var panel=sheet(area,16)
	panel.set_meta("social_panel",true)
	return b.box(panel,true,12)

func multiplayer():
	if not b.account.signed_in():b.screen="account";account();return
	var online=b.online
	var ui=b.online_ui
	if ui.ranking.active():ui.ranking.draw();return
	var title="Multijugador"
	var back=b.go_home
	if not online.room.is_empty():title="Sala privada"
	elif ui.section!="hub":
		title="Partida privada"
		back=b.show_multiplayer
		if online.lobby_mode in ["create","join"]:
			title="Crear sala" if online.lobby_mode=="create" else "Unirme a una sala"
			back=ui.choose_mode.bind("choice")
	var body=social_panel(title,back)
	if not online.incompatible_room.is_empty():
		text(body,"Sala con otra versión de las reglas",23,true)
		text(body,online.status,17)
		button(body,"Cerrar sala anterior",ui.confirm_incompatible_leave,online.busy,true);return
	if not online.room.is_empty():
		if str(online.room.get("status",""))=="finished":ui.render_rematch(body);return
		text(body,"Código de sala",18,true)
		text(body,str(online.room.get("code","")),32,true)
		button(body,"Copiar código",func():DisplayServer.clipboard_set(str(online.room.get("code",""))))
		var people=b.box(body,false,12)
		var entries=online.room.get("players",[])
		for p in range(2):
			var info=b.box(b.panel(people),true,8);info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			var entry=entries[p] if entries.size()>p and entries[p] is Dictionary else {}
			center_art(info,b.profiles.avatar(str(entry.get("avatar_code","")),48))
			var id=str(entry.get("deck_id",""))
			var deck=b.owned_deck(id) if p==online.slot and id!="" else {}
			var box=b.deck_cover(deck if not deck.is_empty() else id,100,130)
			if box.texture!=null:center_art(info,box)
			else:
				box.free()
				center_art(info,b.asset_image("dorso.jpg",92,130))
			text(info,str(entry.get("name","Esperando jugador")),18,true)
			if entry.has("elo"):text(info,"%d Elo"%entry.elo,16,true)
			text(info,"Confirmado" if online.room.get("confirmed",[false,false])[p] else "Por confirmar",14,true)
		if online.status!="":text(body,online.status,17,true)
		if str(online.room.get("status","")) in ["waiting","ready"]:
			var confirmed=bool(online.room.get("confirmed",[false,false])[online.slot])
			button(body,"Confirmado" if confirmed else "Confirmar",online.confirm,online.busy or confirmed,true)
		if online.in_match():button(body,"Volver a la partida",ui.resume_match,false,true)
		button(body,"Abandonar sala",ui.confirm_leave,online.busy)
		return
	if ui.section=="hub":
		route(body,"Partida privada",ui.open_private,"friends")
		route(body,"Intercambio",b.social_ui.open_trades,"trade")
		button(body,"Volver",b.go_home)
		return
	if online.lobby_mode in ["create","join"]:
		if online.lobby_mode=="join":
			var field=LineEdit.new();field.custom_minimum_size.y=50;field.max_length=8;field.alignment=HORIZONTAL_ALIGNMENT_CENTER;field.add_theme_font_size_override("font_size",22);field.text=online.joining_code;field.placeholder_text="Código de la sala";field.text_changed.connect(func(value):online.joining_code=str(value).to_upper());body.add_child(field)
		text(body,"Elige tu mazo",20,true)
		for deck in b.collection.playable_decks():deck_row(body,deck,ui.select_deck.bind(str(deck.id)),"Elegir",str(deck.id)==online.selected_deck)
		button(body,"Crear sala" if online.lobby_mode=="create" else "Unirme",ui.launch_room,online.busy or online.selected_deck.is_empty(),true)
		button(body,"Volver",ui.choose_mode.bind("choice"),online.busy)
	else:
		route(body,"Crear sala",ui.choose_mode.bind("create"),"+",false,online.busy)
		route(body,"Unirme con código",ui.choose_mode.bind("join"),"#",false,online.busy)
		route(body,"Retomar sala",online.discover,"reload",false,online.busy)
		route(body,"Ranking",ui.ranking.open,"#")
		ui.ranking.lobby_result(body)
		text(body,"Quien crea la sala debe mantener el juego en primer plano.",16,true)
	if online.status!="":text(body,online.status,17,true)

func social():
	if not b.account.signed_in():b.screen="account";account();return
	var body=social_panel("Amigos" if b.screen=="friends" else "Intercambio",b.social_ui.back)
	if not b.social.pending.is_empty():button(body,"Reintentar",b.social_ui.retry,b.social.busy)
	if b.social.status!="":text(body,b.social.status,16,true)
	if not b.social.loaded:text(body,"Conectando con tus amigos…",18,true);return
	if b.screen=="friends":b.social_ui.render_friends(body)
	elif b.social.room().get("active",false):
		b.social_ui.rooms.render_room(body,b.social.room())
	else:
		if b.social_ui.completed_notice!="":text(body,"Intercambio completado",21,true)
		if not b.social.friends().is_empty():text(body,"Elige un amigo para intercambiar.",18,true)
		for peer in b.social.friends():
			var row=b.box(sheet(body),false,12)
			row.add_child(b.profiles.avatar(str(peer.get("avatar_code","")),58))
			var name=text(row,str(peer.get("name","Jugador")),20)
			name.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			var invite=button(row,"Invitar",b.social_ui.rooms.invite.bind(peer),b.social_ui.locked(),true)
			invite.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
			invite.set_meta("trade_invite_friend",peer.id)
		if b.social.friends().is_empty():text(body,"Añade un amigo para abrir tu primera sala.",16,true)
		route(body,"Amigos",b.social_ui.open_friends,"friends")
	b.social_ui.present_received.call_deferred()

func builder():
	var db=b.deck_builder
	if db.owner!=b.account.player_id() or db.editing.is_empty():db.close();return
	var body=page("Crear mazo" if str(db.editing.id).is_empty() else "Editar mazo",db.leave)
	var top=b.box(body,false,8)
	var identity=b.box(top,true,4)
	b.fill(identity)
	text(identity,"Nombre del mazo",15)
	var field=LineEdit.new()
	field.custom_minimum_size.y=46
	field.text=str(db.editing.nombre)
	field.max_length=48
	field.editable=not db.locked()
	field.text_changed.connect(func(value):db.editing.nombre=value;db.refresh_validity())
	identity.add_child(field)
	top.add_child(b.deck_cover(db.editing,48,66))
	var design=compact(button(top,"Elegir diseño",db.open_design_picker,db.locked(),true),46,14)
	design.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	design.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	text(body,"40 cartas · 3 copias por carta · 1 por Singular\nRecursos sin límite de copias",14)
	var filters=b.box(body,false,6)
	var search=LineEdit.new()
	search.custom_minimum_size.y=46
	search.text=db.query
	search.placeholder_text="Buscar por nombre o número"
	search.set_meta("mobile_search",true)
	b.fill(search)
	filters.add_child(search)
	var category=OptionButton.new()
	for item in ["Todas","Aliado","Recurso","Objeto","Evento","Dominio","Promocionales"]:
		category.add_item(item)
		if db.category==item:category.select(category.item_count-1)
	category.add_theme_font_size_override("font_size",14)
	filters.add_child(category)
	var tabs=b.box(body,false,6)
	compact(button(tabs,"Cartas disponibles",set_builder_tab.bind("library"),false,builder_tab=="library"),44,15)
	builder_counts=compact(button(tabs,"Tu mazo",set_builder_tab.bind("selected"),false,builder_tab=="selected"),44,15)
	builder_grid=tiles(body,4,6)
	builder_empty=text(body,"",17,true)
	db.selected_list=b.box(body,true,0)
	db.selected_list.hide()
	var footer=b.box(sheet(page_root,9),true,5)
	db.total_label=text(footer,"",15,true)
	db.total_label.hide()
	db.hint_label=text(footer,"",14,true)
	var actions=b.box(footer,false,8)
	db.draft_button=compact(button(actions,"Guardar borrador",db.save.bind(true)),48,16)
	db.save_button=compact(button(actions,"Guardar y usar",db.save.bind(false),false,true),48,16)
	search.text_changed.connect(func(value):db.query=value;filter_editor())
	search.text_submitted.connect(func(_value):search.release_focus())
	category.item_selected.connect(func(index):db.category=category.get_item_text(index);filter_editor())
	db.counters.clear()
	var codes=b.collection.cards.keys()
	codes.sort()
	for code in codes:
		if not b.game.catalog.has(code) or int(b.collection.cards[code])<=0:continue
		var tile=sheet(builder_grid,3)
		tile.set_meta("builder_card",code)
		var slot=b.box(tile,true,3)
		var picture=b.button("",b.catalog_detail.bind(code))
		picture.custom_minimum_size=Vector2(88,116)
		var art=b.catalog_image(code,84,116)
		picture.add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		slot.add_child(picture)
		var name=emphasize(text(slot,b.game.catalog[code].nombre,13,true))
		name.max_lines_visible=2
		name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		var owned=text(slot,"",12,true)
		var controls=b.box(slot,false,1)
		var minus=compact(button(controls,"−",edit_quantity.bind(code,-1)),42,19)
		var amount=text(controls,str(db.quantity(code)),14,true)
		amount.custom_minimum_size.x=19
		amount.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		var plus=compact(button(controls,"+",edit_quantity.bind(code,1)),42,19)
		db.counters[code]={"amount":amount,"minus":minus,"plus":plus,"owned":owned}
	filter_editor()

func edit_quantity(code,delta):
	b.deck_builder.change(code,delta)
	filter_editor()

func filter_editor():
	var db=b.deck_builder
	var query=db.query.strip_edges().to_lower()
	var visible_count=0
	for tile in builder_grid.get_children():
		var code=tile.get_meta("builder_card")
		var definition=b.game.catalog[code]
		var matches=db.category=="Todas" or definition.clase==db.category or (db.category=="Promocionales" and definition.get("subcoleccion","")=="promocionales")
		tile.visible=matches and (builder_tab=="library" or db.quantity(code)>0) and (query.is_empty() or (str(code)+" "+definition.nombre).to_lower().contains(query))
		if tile.visible:visible_count+=1
		db.counters[code].owned.text="%d disp. · máx. %d"%[int(b.collection.cards[code]),db.maximum(code)]
	builder_empty.visible=visible_count==0
	builder_empty.text="Agrega cartas desde Cartas disponibles." if builder_tab=="selected" and db.total()==0 else "No hay cartas para este filtro."
	builder_counts.text="Tu mazo · %d/40"%db.total()
	db.refresh_validity()
	db.hint_label.visible=not db.hint_label.text.is_empty()

func set_builder_tab(value):builder_tab=value;b.render()

func popup(title, kind = "detail", tall = false):
	var center=b.overlay(kind);var shade=center.get_parent()
	var panel=sheet(center,14)
	panel.custom_minimum_size.x=minf(440,b.get_viewport_rect().size.x-24)
	var outer=b.box(panel,true,12)
	text(outer,title,22,true)
	var body=outer
	if tall:
		var scroll=ScrollContainer.new();scroll.custom_minimum_size=Vector2(0,minf(650,b.get_viewport_rect().size.y-180));scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;outer.add_child(scroll)
		body=b.box(scroll,true,10);body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if kind!="choice":button(outer,"Cerrar",b.close_overlay.bind(shade))
	return body

func inspect_linked(shade,uid):
	if is_instance_valid(shade):b.close_overlay(shade)
	if b.screen=="table" and b.visible_to_human(uid):b.open_card_detail(uid)

func open_equipment(items):
	if b.screen!="table" or b.presenting or b.fx.busy or b.modal_blocks_play():return
	b.clear_tap_selection()
	if items.size()==1:
		b.open_card_detail(items[0])
		return
	var body=popup("Objetos equipados","inspection_detail",true)
	var shade=b.overlay_shades.back()
	for item in items:
		var carrier=b.game.location(item).get("carrier",-1)
		if carrier!=-1:
			button(body,b.game.title(carrier)+" · "+b.game.title(item),inspect_linked.bind(shade,item),false,b.can_activate(item))

func equipment_tabs(body,uid):
	var location=b.game.location(uid)
	var ally=location.get("carrier",uid)
	var item=b.game.instances[ally].get("object",-1)
	if item==-1 or not b.visible_to_human(item):return
	var shade=b.overlay_shades.back()
	var tabs=b.box(body,false,8)
	for target in [ally,item]:
		var caption="Aliado" if target==ally else "Objeto equipado"
		var tab=compact(button(tabs,caption,inspect_linked.bind(shade,target),false,target==uid),52,15)
		tab.set_meta("inspect_uid",target)
		tab.icon=b.texture(target)
		tab.expand_icon=true
		tab.add_theme_constant_override("icon_max_width",30)
		tab.tooltip_text=b.game.title(target)
	if location.get("player")==b.human and b.game.code(item)=="0123" and not b.can_activate(item):
		var reason="Disponible en tu turno, cuando puedas activar habilidades."
		if b.game.definition(ally).tipo_aliado!="Lucha":reason="Pastelito de manjar necesita un Aliado de tipo Lucha."
		elif b.game.instances[item].get("used",-1)==b.game.turn:reason="Ya usaste Pastelito de manjar en este turno."
		text(body,reason,17,true)
	if b.game.actor==b.human and b.can_activate(item) and uid!=item:
		button(body,"Usar habilidad del objeto",b.use_card_action.bind(item,true),false,true)

func detail(code, uid = -1):
	if not b.game.catalog.has(code):return
	var d=b.game.catalog[code]
	var body=popup(d.nombre+" · "+str(code),"detail" if uid==-1 else "inspection_detail",true)
	if uid!=-1:
		equipment_tabs(body,uid)
		if uid!=-1 and b.game.actor==b.human and b.game.code(uid)=="0134" and b.game.location(uid).get("zone")=="graveyard" and b.game.can_play(uid):button(body,"Jugar desde Cementerio",b.use_card_action.bind(uid,false),false,true)
		if b.game.actor==b.human and b.can_activate(uid):button(body,"Usar habilidad",b.use_card_action.bind(uid,true),false,true)
	var center=CenterContainer.new();body.add_child(center);center.add_child(b.catalog_image(code,280,384))
	text(body,d.clase+(" · Coste %d" % int(d.coste) if d.clase!="Recurso" else ""),18,true)
	if d.clase=="Aliado":text(body,"Fuerza %d" % (b.game.force(uid) if uid!=-1 else int(d.fuerza)),18,true)
	text(body,str(d.get("texto_juego",d.get("texto_impreso",""))),18)
	if uid==-1:text(body,"En tu colección: %d" % int(b.collection.cards.get(code,0)),16,true)

func preview_deck(deck):
	var total=0
	for entry in deck.cartas:total+=int(entry.cantidad)
	var body=popup(str(deck.nombre)+" · %d cartas" % total,"detail",true)
	var grid=tiles(body,3,12)
	var entries=deck.cartas.duplicate(true);entries.sort_custom(func(a,c):return str(a.codigo)<str(c.codigo))
	for entry in entries:card_tile(grid,entry.codigo,int(entry.cantidad),116,true)

func choice():
	var pending=b.game.pending
	if pending.kind=="counter":return false
	var body=popup(str(pending.title),"choice",true)
	body.get_parent().set_meta("choice_scroll",true)
	b.restore_choice_scroll.call_deferred(body.get_parent(),b.choice_scroll_offset)
	if pending.kind=="search_hand" and "Pastelito" in pending.title:
		text(body,"Elige un Aliado de coste 2 o menos para añadirlo a tu mano.",16,true)
	text(body,"Seleccionadas %d / %d" % [b.choice_selected.size(),int(pending.max)],16,true)
	var grid=GridContainer.new();grid.columns=3;grid.add_theme_constant_override("h_separation",10);grid.add_theme_constant_override("v_separation",10);body.add_child(grid)
	for uid in pending.options:
		var surface=b.card(grid,uid,"choice",b.human,112,152,uid in b.choice_selected)
		surface.clicked=b.select_choice.bind(uid)
	var footer=body.get_parent().get_parent()
	var actions=b.box(footer,false,8)
	if pending.optional:button(actions,"Omitir",b.skip_choice)
	button(actions,"Confirmar",b.confirm_choice,b.choice_selected.size()<int(pending.min) or b.choice_selected.size()>int(pending.max),true)
	return true

func fit_tree(node, width):
	if node==null or not is_instance_valid(node):return
	var child_width=width
	if node is Control:
		if node.custom_minimum_size.x>width:node.custom_minimum_size.x=width
		if node is Label:
			node.autowrap_mode=TextServer.AUTOWRAP_OFF if node.get_meta("mobile_no_wrap",false) or (node.get_parent() is HBoxContainer and not node.size_flags_horizontal & Control.SIZE_EXPAND) else TextServer.AUTOWRAP_WORD_SMART
			node.text=node.text.replace(String.chr(26)," / ").replace("→"," a ").replace("doble clic","pulsación larga")
			if node.get_theme_font_size("font_size")>26:node.add_theme_font_size_override("font_size",26)
		if node is Button:
			if node.get_combined_minimum_size().x>width:node.clip_text=true
			node.tooltip_text=node.text if node.tooltip_text.is_empty() else node.tooltip_text
		if node is LineEdit and b.dark_theme:
			node.add_theme_stylebox_override("normal",b.panel_style())
			node.add_theme_stylebox_override("read_only",b.panel_style())
		if node is PanelContainer:
			child_width=maxf(40,width-node.get_theme_stylebox("panel").get_minimum_size().x)
		if node is ScrollContainer:
			node.scroll_deadzone=9
			if not node.has_meta("allow_horizontal_scroll"):node.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		if node is GridContainer and not node.has_meta("reference_grid"):
			var largest=0.0
			for child in node.get_children():
				if child is Control:largest=maxf(largest,child.custom_minimum_size.x)
			if largest>0:node.columns=mini(node.columns,maxi(1,int(width/(largest+6))))
			child_width=(width-8*(node.columns-1))/node.columns
		elif node is HBoxContainer:
			var minimum=0.0;var count=0
			for child in node.get_children():
				if child is Control and child.visible:minimum+=child.get_combined_minimum_size().x;count+=1
			if minimum>width and count>0:child_width=maxf(60,(width-7*(count-1))/count)
	for child in node.get_children():fit_tree(child,child_width)

func fit_overlays():
	if not b.mobile_layout:return
	for shade in b.overlay_shades:
		if not is_instance_valid(shade):continue
		shade.color=Color(0.04,0.03,0.02,0.58)
		fit_tree(shade,minf(440,b.get_viewport_rect().size.x-24))
		for node in b.interface_nodes(shade):
			if node is Button and not node.has_meta("interface_close"):
				node.custom_minimum_size.y=maxf(44,node.custom_minimum_size.y)
			if node is Label and node.get_theme_font_size("font_size")>=22:emphasize(node)
			if node is Button and node.text=="Volver · Esc":node.text="Volver"
			if node is Button and node.has_meta("visual_theme"):
				node.alignment=HORIZONTAL_ALIGNMENT_LEFT
				node.custom_minimum_size.y=55
				for i in range(2):
					if node.has_node("Swatch%d"%i):continue
					var swatch=Panel.new()
					swatch.name="Swatch%d"%i
					swatch.mouse_filter=Control.MOUSE_FILTER_IGNORE
					var colors=["fffaf0","ffde85"] if node.get_meta("visual_theme")=="light" else ["292d30","685b45"]
					swatch.add_theme_stylebox_override("panel",b.visual_theme.flat(Color(colors[i]),b.BORDER,4))
					node.add_child(swatch)
					swatch.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
					swatch.offset_left=-68+i*28
					swatch.offset_right=-45+i*28
					swatch.offset_top=-12
					swatch.offset_bottom=12

func table():
	preload("res://mobile_table.gd").new(b).render()

func refit_table():
	var stage=b.get_node_or_null("ReferenceBoard")
	if stage==null:return
	var size=b.get_viewport_rect().size;var ratio=minf(size.x/916.0,size.y/1717.0)
	stage.scale=Vector2.ONE*ratio;stage.position=(size-Vector2(916,1717)*ratio)/2
