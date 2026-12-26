extends SceneTree
class InventoryStub:
	extends "res://collection.gd"
	var calls=[]
	var snapshot={}
	var denied=false
	func inventory_reply(endpoint, _body):
		calls.append(endpoint)
		await get_tree().process_frame
		if denied:return [HTTPRequest.RESULT_SUCCESS,401,[],"{}".to_utf8_buffer()]
		if endpoint=="aamix_events_sync":return []
		return [HTTPRequest.RESULT_SUCCESS,200,[],JSON.stringify([snapshot]).to_utf8_buffer()]

class SessionStorage:
	var saved=""
	func read(_service):return saved
	func save(_service,previous,value):
		if previous!="" and previous!=saved:return false
		saved=value
		return true

class SessionStub:
	extends "res://account.gd"
	func send(path,body,_bearer="",_method=HTTPClient.METHOD_POST):
		if path=="/token?grant_type=refresh_token" and body.refresh_token=="fake-session":
			return {"ok":true,"data":{"user":{"id":"00000000-0000-4000-8000-000000000001"},"access_token":"new-access","refresh_token":"rotated","expires_in":3600}}
		return {"ok":false}

var b
var checks=0
var failures=[]
var identity="00000000-0000-4000-8000-000000000001"
func _initialize():run.call_deferred()
func frames(n=8):
	for i in range(n):await process_frame
func check(value,message):
	checks+=1
	if not value:failures.append(message);push_error(message)
func nodes():return b.interface_nodes(b)+b.interface_nodes(b.modal_layer)
func find_button(caption):
	for n in nodes():
		if n is Button and n.is_visible_in_tree() and n.text==caption:return n
	return null
func click_node(node,jitter=Vector2.ZERO,hold=false):
	check(is_instance_valid(node),"Interactive control exists")
	if not is_instance_valid(node):return
	var at=node.get_global_rect().get_center()
	var motion=InputEventMouseMotion.new();motion.position=at;root.push_input(motion,true)
	var event=InputEventMouseButton.new();event.position=at;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=true;root.push_input(event,true)
	if hold:await create_timer(.56).timeout
	else:await frames(2)
	motion=InputEventMouseMotion.new();motion.position=at+jitter;motion.relative=jitter;motion.button_mask=MOUSE_BUTTON_MASK_LEFT;root.push_input(motion,true)
	event=InputEventMouseButton.new();event.position=at+jitter;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=false;root.push_input(event,true)
	await frames()
func click(caption):await click_node(find_button(caption),Vector2(2,2))
func icon(caption):
	var found=nodes().filter(func(n):return n is Button and n.is_visible_in_tree() and n.tooltip_text==caption)
	check(not found.is_empty(),"Header control exists: "+caption)
	if not found.is_empty():await click_node(found[0])
func touch(caption):
	var node=find_button(caption);check(node!=null,"Touch target exists: "+caption)
	if node==null:return
	await touch_node(node)

func touch_node(node):
	var at=node.get_global_rect().get_center()
	Input.emulate_mouse_from_touch=true
	var event=InputEventScreenTouch.new();event.index=0;event.position=at;event.pressed=true;Input.parse_input_event(event)
	await frames(2)
	event=InputEventScreenTouch.new();event.index=0;event.position=at+Vector2(2,2);event.pressed=false;Input.parse_input_event(event)
	await frames()
func screen(name):b.screen=name;b.render();await frames()
func swipe(at,delta):
	Input.emulate_mouse_from_touch=true
	var press=InputEventScreenTouch.new();press.index=0;press.position=at;press.pressed=true;Input.parse_input_event(press)
	await frames(2)
	for step in range(1,6):
		var drag=InputEventScreenDrag.new();drag.index=0;drag.position=at+delta*step/5.0;drag.relative=delta/5.0
		Input.parse_input_event(drag);await frames(2)
	var release=InputEventScreenTouch.new();release.index=0;release.position=at+delta;release.pressed=false;Input.parse_input_event(release)
	await frames(4)

func check_scroll(target,context):
	var view=target.get_parent()
	while view!=null and not view is ScrollContainer:view=view.get_parent()
	check(view!=null and view.get_v_scroll_bar().max_value>view.get_v_scroll_bar().page,context+" has overflowing content")
	var count=b.overlay_shades.size()
	var point=target.get_global_rect().get_center()
	await swipe(point,Vector2(2,-125))
	check(view.scroll_vertical>=110 and b.overlay_shades.size()==count,context+" scrolls from a tile without activating it")
	var prior=view.scroll_vertical
	await frames(5)
	check(view.scroll_vertical>prior,context+" glides after release")
	var reversal=view.scroll_vertical
	await swipe(point,Vector2(4,85))
	check(view.scroll_vertical<reversal,context+" scrolls back down")
	await swipe(point,Vector2(0,340))
	await frames(5)

func check_social_layout():
	var panels=nodes().filter(func(n):return n.has_meta("social_panel"))
	check(panels.size()==1,"Single multiplayer panel")
	if panels.size()!=1:return
	var panel=panels[0]
	var area=panel.get_parent()
	check(absf(panel.position.y*2+panel.size.y-area.size.y)<3,"Centered inside scroll area")
	check(panel.size.y<=panel.get_combined_minimum_size().y+1,"Panel hugs the controls")

func run():
	root.size=Vector2i(480,900);root.content_scale_size=Vector2i(480,900)
	b=load("res://main.tscn").instantiate();root.add_child(b);b.mobile_layout=true;b.compact_layout=true;b.animations_enabled=false;b.automation_pause=true
	b.account.set_process(false);b.account.configured=false;b.rewards.set_process(false);b.online.set_process(false);b.online.realtime.set_process(false);b.social.set_process(false)
	await frames();await screen("intro");await click("Jugar como invitado");check(b.screen=="home" and b.guest,"Guest button routes to home with finger jitter")
	await click("Partida individual");check(b.screen=="single","Single-player button routes correctly")
	await click("Partida aleatoria");check(b.screen=="decks","Random match opens deck selection")
	await icon("Inicio");check(b.screen=="home","Home control returns to home")
	await touch("Partida individual");check(b.screen=="single","ScreenTouch reaches the button with finger jitter")
	await icon("Inicio")
	b.guest=false
	await screen("intro");await touch("Iniciar sesión");check(b.screen=="account","Sign-in opens account form")
	var store=SessionStorage.new()
	b.account.web_session=store
	await touch("Recuérdame en este dispositivo")
	check(b.account.remember_me and store.saved=="","Remembering is opt-in and waits for authentication")
	await touch("Recuérdame en este dispositivo")
	check(not b.account.remember_me,"Unchecking revokes opt-in")
	var auth=SessionStub.new()
	auth.web_session=store;auth.configured=true
	var login={"user":{"id":identity},"access_token":"fake-access","refresh_token":"fake-session","expires_in":3600}
	check(auth.accept_session(login) and store.saved=="","Default login has no persistent credentials")
	check(auth.set_remember_me(true) and store.saved=="fake-session","Only refresh credential saved")
	auth.free()
	auth=SessionStub.new();auth.web_session=store;auth.configured=true
	check(auth._load_remembered() and not auth.signed_in(),"A stored credential is not an authenticated user")
	check(await auth._restore_remembered() and store.saved=="rotated" and auth.player_id()==identity,"Restore validates and rotates before entering")
	auth.configured=false;await auth.sign_out()
	check(store.saved=="" and not auth._load_remembered(),"Sign out removes remembered session")
	auth.free()
	await icon("Inicio");check(b.screen=="intro","Home on signed-out account returns to sign-in options")
	await touch("Iniciar sesión");await click("Crear cuenta");check(b.account_register,"Registration tab selects registration")
	check(nodes().any(func(n):return n is LineEdit and n.get_meta("account_field","")=="account_password" and n.secret and n.max_length==128),"Password field is masked and accepts full passwords")
	check(find_button("Enviar código")==null,"OTP request is absent from mobile account")
	b.account.user={"id":identity,"email":"qa@example.invalid","user_metadata":{"display_name":"Prueba local"}};b.account.access_token="offline-ui-fixture";b.account.expires_at=Time.get_unix_time_from_system()+3600
	b.session_owner=identity;b.guest=false;b.collection.owner_id=identity;b.collection.loaded=true;b.collection.gift={"deck_id":"kajido"};b.collection.decks=b.game.decklists.duplicate(true);b.collection.set_process(false);b.collection.busy=true;b.social.busy=true
	var sample={"user_id":identity,"collection":{"0101":1},"decks":b.game.decklists.duplicate(true),"gift":{"deck_id":"kajido"},"welcome_pack":{"claimed":true},"restos_welcome_claimed":true,"available_avatar_codes":["0101","0102"],"profile":{"avatar_code":"0101"},"missions":[{"id":"play_one","progress":0},{"id":"play_ten","progress":3}],"challenges":[{"stage":1,"deck_id":"papito","unlocked":true,"missions":[]}]}
	var stub=InventoryStub.new()
	b.add_child(stub)
	stub.account=b.account
	stub.snapshot=sample
	check(await stub.load_inventory(),"Read inventory if event sync is unavailable")
	check(stub.calls==["aamix_events_sync","aamix_inventory"],"Read-only fallback does not repeat a grant")
	check(stub.missions.size()==2 and stub.available_avatar_codes.size()==2 and stub.profile.avatar_code=="0101","Profile and missions load from the same response")
	stub.denied=true;stub.calls.clear()
	check(not await stub.load_inventory() and stub.calls==["aamix_events_sync"],"Do not retry unauthorized requests")
	stub.free()
	b.collection.busy=false;b.collection.loaded=false;b.collection.status="Error de conexión"
	await screen("home")
	check(find_button("Reintentar carga")!=null,"A failed sync exposes a retry control")
	await touch("Partida individual")
	await touch("Partida aleatoria")
	check(not b.overlay_shades.is_empty(),"A failed sync explains why deck selection is blocked")
	if not b.overlay_shades.is_empty():b.close_overlay(b.overlay_shades.back())
	check(b.collection.apply_social_inventory(sample),"Apply an authenticated account snapshot")
	check(not b.collection.apply_social_inventory({"user_id":"someone-else","collection":{},"decks":[]}),"Reject another player's data")
	await frames()
	await touch("Desafío AAMIX")
	check(b.screen=="challenges" and find_button("Jugar nivel")!=null,"Challenge displays the unlocked level")
	b.collection.challenges.append({"stage":2,"unlocked":false,"completed":false,"missions":[]})
	await swipe(Vector2(330,380),Vector2(-175,12))
	check(b.challenge_page==1 and nodes().any(func(n):return n.has_meta("locked_challenge")) and find_button("Jugar nivel")==null,"Swipe to locked challenge")
	await swipe(Vector2(185,360),Vector2(-8,-126))
	check(b.challenge_page==1,"Vertical movement does not turn a page")
	await swipe(Vector2(145,340),Vector2(170,5))
	check(b.challenge_page==0 and find_button("Jugar nivel")!=null,"Reverse swipe returns to first level")
	await touch("Jugar nivel")
	check(b.screen=="decks","Choose a challenge deck")
	await click("Elegir")
	check(b.screen=="versus","Deck selection opens the correct opponent")
	await icon("Volver");check(b.screen=="decks","Back from preparation returns to the deck list")
	await icon("Volver");check(b.screen=="challenges","Back from a challenge deck returns to the level")
	await icon("Inicio");await icon("Mi cuenta")
	check(b.screen=="account" and b.profiles.current_code()=="0101","Profile reflects saved photo")
	await touch("Elegir foto de perfil")
	check(b.profiles.choices.size()==2,"Photo choices open on tap")
	await click("Cancelar")
	b.collection.available_avatar_codes=b.profiles.ally_codes()
	await touch("Elegir foto de perfil")
	var current_photo=b.profiles.selected_code
	await check_scroll(b.profiles.choices.values()[4],"Profile")
	check(b.profiles.selected_code==current_photo,"Dragging leaves photo unchanged")
	await click("Cancelar")
	b.collection.busy=true
	await screen("home");await touch("Misiones")
	check(nodes().any(func(n):return n.get_meta("mission_row","")=="play_one"),"Daily missions show real rows")
	await touch("Históricas")
	check(nodes().any(func(n):return n.get_meta("mission_row","")=="play_ten"),"Lifetime missions show real rows")
	b.rewards.mission_tab="daily"
	for code in b.game.catalog:b.collection.cards[code]=3
	await screen("home");await icon("Amigos");check(b.screen=="friends","Friends icon opens friends")
	await screen("home");await icon("Tienda");check(b.screen=="shop","Shop icon opens shop")
	await screen("home");await icon("Regalo");check(b.screen=="gift_code","Gift icon opens redemption screen")
	check(find_button("Canjear código")!=null or find_button("Canjear")!=null,"Redemption control is present")
	await screen("home");await icon("Ajustes");check(b.overlay_shades.any(func(n):return n.get_meta("overlay_kind","")=="configuration"),"Settings icon opens settings")
	await click("Sonido");check(b.overlay_shades.any(func(n):return n.get_meta("overlay_kind","")=="audio"),"Sound button opens sound controls")
	await screen("home");await click("Mi Colección");check(b.screen=="cards","Collection button opens collection")
	var tiles=nodes().filter(func(n):return n.has_meta("mobile_catalog_card"))
	await check_scroll(tiles[7],"Collection")
	await touch_node(tiles[7])
	check(b.overlay_shades.size()==1,"A tap still opens the card")
	if not b.overlay_shades.is_empty():b.close_overlay(b.overlay_shades.back())
	b.preview_deck(b.collection.decks[0]);await frames()
	var preview=b.interface_nodes(b.overlay_shades.back()).filter(func(n):return n.has_meta("mobile_catalog_card"))
	await check_scroll(preview[4],"Deck preview")
	await click("Cerrar")
	await click("Mis Mazos");check(b.cards_tab=="decks","Deck tab opens owned decks")
	await click("Mis sobres");check(b.screen=="packs","Pack tab opens packs")
	await touch("Colección");check(b.screen=="cards" and b.cards_tab=="collection","Collection tab returns from packs")
	await touch("Mis sobres");await touch("Mis Mazos");check(b.screen=="cards" and b.cards_tab=="decks","Deck tab returns from packs")
	await icon("Inicio");await click("Misiones");check(b.screen=="missions","Missions button opens missions")
	await click("Históricas");check(b.rewards.mission_tab=="lifetime","Historical mission tab has correct destination")
	check(find_button("Evento")==null,"Inactive event tab is hidden")
	b.collection.apply_events({"server_time":1,"events_valid_until":500,"events":[{"id":"test","title":"Prueba","card_code":"H05","summary":"Prueba","start_day":"2026-10-30","end_day":"2026-11-01","missions":[]}]})
	b.render();await frames()
	await click("Evento");check(b.rewards.mission_tab=="event","Event tab has correct destination")
	b.collection.events_deadline_tick=0;b.collection.expire_events();await frames()
	check(b.screen=="missions" and find_button("Evento")==null,"Expired event closes and hides the tab")
	# Keep background room discovery from replacing simulated rows mid-gesture.
	b.online.busy=true
	await screen("home");await click("Multijugador");check(b.screen=="multiplayer","Multiplayer button opens its hub")
	check_social_layout()
	check(find_button("Ranking")==null,"Ranking is inside private rooms only")
	await click("Partida privada");check(b.online_ui.section=="private","Private game opens room choices")
	check_social_layout()
	check(find_button("Ranking")!=null,"Ranking entry in private menu")
	var ranking=b.online_ui.ranking
	ranking.owner=b.account.player_id()
	b.online_ui.section="ranking"
	ranking.rows=[]
	for i in range(25):
		ranking.rows.append({"position":i+1,"elo":1150-i,"wins":12,"losses":5,"mine":i==20,"name":"Jugador "+str(i+1),"avatar_code":""})
	b.render();await frames()
	var rank_tiles=nodes().filter(func(n):return n.has_meta("rank_row"))
	check(rank_tiles.size()==26 and rank_tiles.back().get_meta("pinned") and b.control_on_screen(rank_tiles.back()),"Pinned player below standings")
	check(not nodes().any(func(n):return n is Label and n.text=="Victorias"),"No record in public rows")
	await touch_node(rank_tiles[0])
	check(nodes().any(func(n):return n is Label and n.text=="Victorias"),"Tap opens profile")
	if not b.overlay_shades.is_empty():b.close_overlay(b.overlay_shades.back())
	await touch("?")
	check(nodes().any(func(n):return n is Label and n.text.begins_with("5. ")),"Rules include first appearance")
	if not b.overlay_shades.is_empty():b.close_overlay(b.overlay_shades.back())
	await check_scroll(rank_tiles[3],"Ranking")
	ranking.result(b.mobile.page_root,{"room_id":"demo","elo":{"before":1000,"delta":16}})
	check(nodes().any(func(n):return n.has_meta("elo_result") and n.text=="1016 Elo"),"Actual room delta applied")
	b.animations_enabled=true
	ranking.result(b.mobile.page_root,{"room_id":"loss","elo":{"before":1016,"delta":-17}})
	var score=nodes().filter(func(n):return n.has_meta("elo_result")).back()
	check(score.text=="1016 Elo","Animated rating starts from prior total")
	await create_timer(1.0).timeout
	check(score.text=="999 Elo","Animation ends at server score")
	b.animations_enabled=false
	ranking.back();await frames()
	b.online.busy=false
	for mode in ["create","join"]:
		b.online_ui.choose_mode(mode);await frames();check_social_layout()
	for page in ["trades","friends"]:
		await screen(page);check_social_layout()
	b.collection.busy=false;b.social.busy=false
	await screen("account");check_social_layout()
	b.account.password_recovery=true;b.render();await frames();check(find_button("Guardar contraseña")!=null,"Recovery link session routes to password form")
	b.account.password_recovery=false;b.account_register=false
	b.tutorial.start();b.tutorial.begin();b.tutorial.active=false;b.game.take_visual_events();b.presenting=false;b.screen="table";b.started=true;b.render();await frames()
	var stage=b.get_node_or_null("ReferenceBoard");check(stage!=null,"Reference board is rendered")
	if stage!=null:
		check(stage.get_meta("reference_size")==Vector2(916,1717),"Board retains exact reference proportions")
		var scale_before=stage.scale;b.pop_in(stage);await frames();check(stage.scale==scale_before,"Entry animation cannot move visual touch targets")
	for node in b.targets:
		if node.zone=="resources" and node.card_owner==b.human:check(node.has_meta("pile_image"),"Own resource pile uses PC card graphics")
	var resource=b.tutorial.refs.resource
	var source=b.targets.filter(func(n):return n.uid==resource and n.zone=="hand")[0]
	await click_node(source)
	check(b.tap_selection.get("uid",-1)==resource,"Pointer release selects actual card through GUI")
	var target=b.targets.filter(func(n):return n.zone=="resources" and n.card_owner==b.human)[0]
	await click_node(target)
	check(b.game.location(resource).zone=="resources","Pointer release plays actual card to resource pile")
	for n in nodes():
		if n is ScrollContainer:check(n.scroll_deadzone>=20,"Touch list allows finger jitter")
	var zones={}
	for n in b.targets:
		if n.card_owner==b.human and not n.get_meta("card_surface",false):zones[n.zone]=n.get_global_rect()
	check(zones.resources.end.x<zones.defense.position.x and zones.resources.size.x>zones.deck.size.x,"Large reserve stays left of defense")
	check(zones.paid.end.y<=zones.deck.position.y and zones.deck.end.y<=zones.resources.position.y,"Paid cards above deck above reserve")
	check(zones.graveyard.end.x<=zones.hand.position.x and zones.burned.position.x>=zones.hand.end.x,"Graveyard left of hand, burned pile on right")
	check(zones.resources.end.y<=zones.graveyard.position.y and zones.resources.position.x<zones.graveyard.get_center().x and zones.resources.end.x>zones.graveyard.get_center().x,"Reserve is above the graveyard")
	var ally=b.game.spawn("0102",b.human)
	var item=b.game.spawn("0123",b.human)
	var option=b.game.spawn("0101",b.human)
	b.game.players[b.human].deck.push_front(option)
	var rival=b.game.spawn("0102",b.computer)
	b.game.players[b.computer].defense.append(rival)
	b.game.instances[ally].object=item
	b.game.players[b.human].defense.append(ally)
	b.game.actor=b.human;b.game.active=b.human;b.game.phase="main";b.game.winner=-1
	b.game.pending.clear();b.game.payment_request.clear()
	b.presenting=false;b.render();await frames()
	var groups=[]
	for player in [b.human,b.computer]:
		for zone in ["attack","defense"]:
			var original=b.game.players[player][zone].duplicate()
			var ids=[]
			for index in range(9):ids.append(b.game.spawn("0102",player))
			b.game.players[player][zone]=ids
			groups.append([player,zone,original,ids])
	b.clear_tap_selection()
	b.render();await frames()
	for group in groups:
		var last_card=b.targets.filter(func(n):return n.uid==group[3].back())[0]
		var lane=last_card.get_parent().get_parent()
		var bounds=lane.get_global_rect()
		var start=bounds.position+Vector2(bounds.size.x*.75,bounds.size.y*.5)
		for repeat in 3:await swipe(start,Vector2(-bounds.size.x*.64,2))
		check(bounds.has_point(last_card.get_global_rect().get_center()),"Last ally reachable in "+group[1])
		check(b.tap_selection.is_empty() and b.draft.is_empty() and b.overlay_shades.is_empty(),"Lane pan does not select, inspect or play")
	b.render();await frames()
	var far=b.targets.filter(func(n):return n.uid==groups[1][3].back())[0]
	check(b.control_on_screen(far),"Lane offset survives table redraw")
	await click_node(far,Vector2.ZERO,true)
	check(not b.overlay_shades.is_empty(),"Can inspect the last ally after panning")
	if not b.overlay_shades.is_empty():b.close_overlay(b.overlay_shades.back())
	b.game.players[b.human].defense=groups[1][3].slice(0,5)
	b.game.players[b.human].attack=[]
	b.render();await frames()
	var fifth=b.targets.filter(func(n):return n.uid==groups[1][3][4])[0]
	var five_lane=fifth.get_parent().get_parent()
	var middle_lane=five_lane.get_global_rect().get_center()
	await swipe(middle_lane,Vector2(100,0))
	check(five_lane.scroll_horizontal==0,"Swipe back reaches the first ally")
	await swipe(middle_lane,Vector2(-100,0))
	check(five_lane.scroll_horizontal>0 and five_lane.get_global_rect().encloses(fifth.get_global_rect().grow(-1)),"Fifth ally is fully reachable")
	await touch_node(fifth)
	check(b.tap_selection.get("uid")==fifth.uid,"Tap selects fifth ally after scrolling")
	b.clear_tap_selection()
	await swipe(fifth.get_global_rect().get_center(),Vector2(0,-105))
	check(groups[1][3][4] in b.draft,"Vertical drag still sends the fifth ally to attack")
	b.draft.clear()
	for group in groups:
		b.game.players[group[0]][group[1]]=group[2]
		for uid in group[3]:b.game.instances.erase(uid)
	b.clear_tap_selection()
	b.render();await frames()
	check(b.can_activate(item),"Equipped ability is available on a Lucha ally")
	var opponent=b.targets.filter(func(n):return n.uid==rival and n.zone=="defense")[0]
	check(opponent.get_child(0) is TextureRect and opponent.get_child(0).rotation==0,"Opponent faces the player")
	await touch("Pastelito de manjar")
	check(find_button("Usar habilidad")!=null,"Equipment shortcut opens Pastelito")
	await click("Cerrar")
	var equip=b.targets.filter(func(n):return n.uid==item and n.zone=="object")[0]
	await touch_node(equip)
	check(find_button("Usar habilidad")!=null,"Object thumbnail opens Pastelito with a tap")
	await click("Cerrar")
	var carrier=b.targets.filter(func(n):return n.uid==ally and n.zone=="defense")[0]
	await click_node(carrier,Vector2.ZERO,true)
	check(b.overlay_shades.size()==1 and find_button("Usar habilidad del objeto")!=null,"Hold opens just one inspection with equipment")
	await click("Objeto equipado")
	check(find_button("Aliado")!=null,"Inspect the equipped object and keep the link to its ally")
	await touch("Usar habilidad")
	check(b.game.instances[item].used==b.game.turn and not b.can_activate(item),"Activate item once using shared match rules")
	check(b.game.pending.get("kind")=="search_hand" and find_button("Confirmar")!=null,"Pastelito offers a card search")
	var choices=b.targets.filter(func(n):return n.zone=="choice" and n.uid==option)
	check(not choices.is_empty(),"Eligible low-cost ally appears in choice overlay")
	if not choices.is_empty():
		await touch_node(choices[0])
		check(option in b.choice_selected,"Select the ally")
		await touch("Confirmar")
		check(option in b.game.players[b.human].hand and b.game.pending.is_empty(),"Pastelito places the selected ally in hand")
	b.game.manual_payment[b.human]=false;b.ask_automatic_cost=false;b.automatic_cost=false
	for i in range(16):b.game.players[b.human].resources.append(b.game.spawn("0100",b.human))
	var azul=b.game.spawn("0111",b.computer)
	var miku=b.game.spawn("0124",b.computer)
	b.game.instances[azul].object=miku
	b.game.players[b.computer].defense.append(azul)
	var death=b.game.spawn("0133",b.human)
	b.game.players[b.human].hand.append(death)
	b.render();await frames()
	var att=b.targets.filter(func(n):return n.uid==miku and n.zone=="object")[0]
	var play=b.drag_payload(death,"hand",b.human)
	check(play!=null and b.apply_drop(play,att.descriptor()),"Death can land on the equipment thumbnail")
	await frames()
	check(azul not in b.game.field(b.computer),"Death prioritizes the equipped ally")
	var second_item=b.game.spawn("0124",b.computer)
	b.game.instances[rival].object=second_item
	var second_death=b.game.spawn("0133",b.human)
	b.game.players[b.human].hand.append(second_death)
	b.render();await frames()
	check(b.request_card(second_death),"Open the target picker")
	await frames()
	check(second_item in b.game.pending.get("options",[]),"Equipment is still a separate choice")
	b.choice_selected=[second_item];b.confirm_choice();await frames()
	check(rival in b.game.field(b.computer) and second_item in b.game.players[b.computer].graveyard,"Explicitly picking equipment spares the ally")
	b.game.manual_payment[b.human]=true;b.ask_automatic_cost=true
	for i in range(7):b.game.players[b.human].resources.append(b.game.spawn("0100",b.human))
	var guitar=b.game.spawn("0134",b.human)
	b.game.players[b.human].graveyard.append_array([guitar,b.game.spawn("0102",b.human)])
	b.render();await frames()
	var pile=b.targets.filter(func(n):return n.zone=="graveyard" and n.card_owner==b.human)[0]
	await touch_node(pile)
	check(b.inspection.is_open(),"Tap opens the graveyard")
	await touch("Jugar Guitarramala · 7 recursos")
	await touch("No")
	check(b.game.payment_request.get("uid")==guitar,"Manual payment works from graveyard")
	var before_payment=b.game.players[b.human].resources.size()
	for i in range(7):
		b.perform(b.game.reserve_resource.bind(b.game.players[b.human].resources.front()))
		await frames()
	check(b.game.players[b.human].resources.size()==before_payment-7,"Pays exactly seven resources")
	check(guitar in b.game.field(b.human) and not b.inspection.is_open(),"Buried Guitarramala enters play")
	await festival_flow(sample)
	b.account.access_token="";b.queue_free();await frames()
	print(JSON.stringify({"mobile_interactions":{"checks":checks,"failures":failures,"remote_writes":0}}));quit(0 if failures.is_empty() else 1)

func festival_flow(sample):
	b.reset_match()
	b.guest=false
	var live=InventoryStub.new()
	b.collection.queue_free()
	b.collection=live
	b.add_child(live)
	live.account=b.account
	live.changed.connect(b.collection_changed)
	var missions=[{"id":"play27","progress":1,"claimed":false},{"id":"win2","progress":1,"claimed":false},{"id":"win7","progress":1,"claimed":false}]
	var event={"id":"fin_2026","next_stage":7,"missions":missions}
	sample.merge({"server_time":1,"events_valid_until":500,"events":[event]},true)
	live.snapshot=sample
	live.apply_social_inventory(sample)
	await screen("home")
	var logo=nodes().filter(func(n):return n.get_meta("home_logo",false))[0]
	check(absf(logo.get_global_rect().get_center().x-240)<3,"Festival keeps logo centered")
	await icon("Evento fin de año")
	check(b.screen=="fiesta","Masks open year-end event")
	await touch("Jugar partida")
	check(b.pending_match.get("event_battle",false) and b.pending_match.get("opponent",{}).get("id")=="miku","Event previews assigned challenge deck")
	sample.merge({"match_id":"test-festival","match_deck":b.play_decks()[0],"event_opponent":b.challenge_opponent(7)},true)
	event.next_stage=11
	await b.begin_prepared_match();b.automation_pause=true;await frames()
	check(b.active_event_battle and b.festival_round and b.active_challenge_stage==0 and b.last_opponent_deck.id=="miku","Start a real event without advancing the challenge")
	check(live.calls==["aamix_begin_event_match"],"Only use the event endpoint")
	b.game.winner=b.human;b.game.phase="finished";b.render();await frames()
	for m in missions:m.progress=2
	await b.rewards.pump_receipts()
	b.festival_home();await frames()
	check(b.season.wins==2 and find_button("Cobrar")!=null,"Confirmed wins unlock the reward")
	missions[1].claimed=true
	sample.event_reward={"normal_packs":7};sample.normal_packs=7
	await touch("Cobrar")
	check(live.normal_packs==7 and live.calls.back()=="aamix_claim_event_mission","Server grants seven single-card packs")
	b.festival_home();await frames()
	check(find_button("Cobrar")==null and b.next_rival().id=="transmision","Claim stays locked and next opponent changes")
	b.festival_play();await b.begin_prepared_match();b.automation_pause=true;await frames()
	b.confirm_abandon_match();await frames()
	await touch("Cancelar")
	check(b.game.winner==-1 and find_button("Abandonar")==null,"Cancel keeps the match running")
	b.confirm_abandon_match();await frames()
	await touch("Abandonar")
	check(b.game.winner!=-1 and find_button("Abandonar")==null,"Abandon closes the confirmation before results")
	check(b.rewards.active_receipt.is_empty(),"Abandoning cannot register a completed event match")
	b.festival_home()
	live.events_deadline_tick=0;live.expire_events();await frames()
	check(b.screen=="home" and not nodes().any(func(n):return n.has_meta("festival_access")),"No festival access after expiry")
