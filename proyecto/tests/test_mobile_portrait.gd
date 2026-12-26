extends SceneTree
var b
var checks=0
var failures=[]
var identity="00000000-0000-4000-8000-000000000001"
func _initialize():run.call_deferred()
func check(value,message):
	checks+=1
	if not value:failures.append(message);push_error(message)
func frames(count=10):
	for i in range(count):await process_frame
func render_screen(name):
	b.screen=name;b.render();await frames()
	check(is_instance_valid(b.mobile.page_root),"Portrait screen built: "+name)
	if is_instance_valid(b.mobile.page_root):
		var minimum=b.mobile.page_root.get_combined_minimum_size().x
		check(minimum<=456.1,"Portrait width fits %s: %s" % [name,minimum])
		for node in b.interface_nodes(b.mobile.page_root):
			if node is ScrollContainer and node.has_meta("mobile_scroll"):
				var content=node.get_child(0)
				check(content.size.x<=node.size.x+1,"%s content width %s in %s"%[name,content.size.x,node.size.x])
func overlay_fits(label):
	await frames()
	check(not b.overlay_shades.is_empty(),"Opens "+label)
	if b.overlay_shades.is_empty():return
	var shade=b.overlay_shades.back()
	for node in shade.get_children():
		if node is CenterContainer:
			var dimensions=node.get_combined_minimum_size()
			check(dimensions.x<=480 and dimensions.y<=854,"%s overlay fits %s"%[label,dimensions])
	b.close_overlay(shade)
func screenshot(name):
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/qa_portrait_"+name+".png")
func drag_pack(view,offset,delta,hold=false):
	var start=view.get_global_transform()*offset
	var motion=InputEventMouseMotion.new();motion.position=start;root.push_input(motion,true)
	var event=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.position=start;event.pressed=true;root.push_input(event,true)
	motion=InputEventMouseMotion.new();motion.position=start+delta;motion.relative=delta;motion.button_mask=MOUSE_BUTTON_MASK_LEFT;root.push_input(motion,true)
	if hold:
		check(view.layers.get_child_count()==5 and view.layers.get_children().all(func(n):return n.visible and n.material==view.turn_material),"All five cards tilt together")
		check(view.layers.get_child(0).position.distance_to(view.current.position)>24,"Tilt reveals the stacked edges")
		check(view.rotating and view.current.texture==view.face and view.angles.length()<1.0,"Tilt shows only the front")
		check(Vector2(-view.angles.x,view.angles.y).dot(delta)>0,"Stack follows the first motion")
		await create_timer(.18).timeout
	event=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.position=start+delta;event.pressed=false;root.push_input(event,true)
func run():
	root.size=Vector2i(480,854);root.content_scale_size=Vector2i(480,854)
	b=load("res://main.tscn").instantiate();root.add_child(b)
	b.mobile_layout=true;b.compact_layout=true;b.animations_enabled=false;b.automation_pause=true
	b.account.set_process(false);b.account.configured=false;b.rewards.set_process(false)
	b.online.set_process(false);b.online.realtime.set_process(false);b.social.set_process(false)
	await frames()
	b.guest=true
	for name in ["intro","home","single","decks","account"]:
		await render_screen(name);await screenshot(name)
	b.account.user={"id":identity,"email":"qa@example.invalid","user_metadata":{"display_name":"Prueba local"}}
	b.account.access_token="offline-ui-fixture";b.account.expires_at=Time.get_unix_time_from_system()+3600
	b.session_owner=identity;b.guest=false;b.collection.owner_id=identity;b.collection.loaded=true;b.collection.gift={"deck_id":"kajido"}
	b.collection.decks=b.game.decklists.duplicate(true)
	for code in b.game.catalog:
		b.collection.cards[code]=3 if b.game.catalog[code].clase!="Recurso" else 18
		if b.game.catalog[code].clase!="Recurso":b.collection.shop.append({"code":code,"price":150})
	b.collection.restos=1250;b.collection.packs=3;b.collection.normal_packs=2;b.collection.server_day="2026-11-20"
	b.collection.missions=[{"id":"local","title":"Juega 1 partida","scope":"daily","target":1,"progress":0,"reward_kind":"restos","reward_amount":25,"claimed":false}]
	b.collection.challenges=[{"stage":1,"unlocked":true,"completed":false,"missions":[]}]
	for name in ["home","account","cards","shop","missions","packs","challenges","multiplayer","friends","trades"]:
		await render_screen(name);await screenshot(name)
	await render_screen("gift_code")
	b.rewards.show_code_reward({"reward_cards":["H01","H02","H03","H04","H05"].map(func(code):return {"codigo":code,"cantidad":1})})
	await overlay_fits("Halloween")
	await render_screen("shop")
	b.shop.confirm_purchase("0101",150)
	await overlay_fits("purchase")
	await render_screen("gift_code")
	b.rewards.mission_tab="lifetime"
	b.collection.missions.append({"id":"long","title":"Gana 50 partidas","scope":"lifetime","target":50,"progress":15,"reward_kind":"tc_pack","reward_amount":5,"claimed":false})
	await render_screen("missions")
	await render_screen("event")
	b.collection.cards.erase("01f");b.collection.cards.erase("0101")
	b.cards_tab="collection";await render_screen("cards")
	var slots=b.interface_nodes(b.mobile.page_root).filter(func(n):return n.has_meta("mobile_catalog_card"))
	check(not slots.any(func(n):return n.get_meta("mobile_catalog_card")=="01f"),"No slot for a secret card until unlocked")
	var missing=slots.filter(func(n):return n.get_meta("mobile_catalog_card")=="0101")
	check(missing.size()==1,"Ordinary missing cards keep a slot")
	if not missing.is_empty():
		missing[0].pressed.emit();await frames()
		check(b.interface_nodes(b.modal_layer).any(func(n):return n is Label and n.text=="?"),"Unknown card detail shows a question mark")
		check(not b.interface_nodes(b.modal_layer).any(func(n):return n is Label and "Carta por descubrir" in n.text),"Unknown card has no extra caption")
		await overlay_fits("unknown card")
	for slot in slots:
		check(slot.get_parent().get_parent().alignment==BoxContainer.ALIGNMENT_CENTER,"Collection rows are centered")
	b.collection.cards["01f"]=1;b.collection.cards["0101"]=3
	await render_screen("cards")
	check(b.interface_nodes(b.mobile.page_root).any(func(n):return n.get_meta("mobile_catalog_card","")=="01f"),"Owned secret appears")
	b.collection.challenges.append({"stage":2,"unlocked":false,"completed":false,"missions":[]})
	b.challenge_page=1
	await render_screen("challenges")
	check(b.interface_nodes(b.mobile.page_root).any(func(n):return n.get_meta("locked_challenge",0)==2),"Lock on unavailable challenge")
	b.challenge_page=0
	await render_screen("packs")
	b.mobile.prepare_pack("tc");await frames()
	var preview=b.interface_nodes(b.mobile.page_root).filter(func(n):return n.has_meta("pack_reveal"))[0]
	check(not preview.packet.get_children().any(func(n):return n is Line2D),"No yellow seam or cut line")
	check(not preview.packet.get_children().any(func(n):return n is Polygon2D),"No persistent tear arrow")
	for connection in preview.torn.get_connections():preview.torn.disconnect(connection.callable)
	var tears=[0]
	preview.torn.connect(func():tears[0]+=1)
	var seam=preview.packet_origin+Vector2(55,70)
	drag_pack(preview,seam,Vector2.ZERO)
	drag_pack(preview,seam+Vector2(0,165),Vector2(190,0))
	drag_pack(preview,seam,Vector2(24,0))
	check(preview.sealed and not preview.torn_once and tears[0]==0,"Taps, short or off-seam motions keep the wrapper intact")
	drag_pack(preview,seam,Vector2(190,0))
	await create_timer(.7).timeout
	check(tears[0]==1 and b.collection.packs==3,"One tear submits only one request to a stub")
	b.mobile.cancel_pack();await frames()
	b.rewards.opening_in_flight=true
	for kind in ["tc","normal_card","halloween"]:
		b.rewards.opening_request_kind=kind
		await render_screen("packs")
		var waiting=b.interface_nodes(b.mobile.page_root)
		check(waiting.any(func(n):return n.get_meta("pack_art","")=="open" and n.is_visible_in_tree()),"Open wrapper stays visible while loading "+kind)
		check(not waiting.any(func(n):return n is Label and ("Preparando tus cartas" in n.text or "Cargando tus cartas" in n.text)),"No loading caption")
	b.rewards.opening_in_flight=false
	b.rewards.opening_request_kind="tc"
	b.collection.pending_opening={"kind":"tc","pack_count":1,"opening_id":"local","cards":["0101","0102","0103","0104","0105"]}
	await render_screen("packs")
	var reveal=b.interface_nodes(b.mobile.page_root).filter(func(n):return n.has_meta("pack_reveal"))
	check(reveal.size()==1 and reveal[0].size.x<=452,"Pack reveal fits width")
	check(not b.interface_nodes(b.mobile.page_root).any(func(n):return n is Button and n.text in ["Abrir sobre","Continuar"] and n.is_visible_in_tree()),"Sealed packs cannot be opened with a button")
	b.rewards.reveal_open=true
	await render_screen("packs")
	check(b.interface_nodes(b.mobile.page_root).any(func(n):return n is Button and n.text=="Continuar" and b.control_on_screen(n)),"Card reveal can advance by tap")
	var opened=b.interface_nodes(b.mobile.page_root).filter(func(n):return n.has_meta("pack_reveal"))[0]
	check(not b.interface_nodes(b.mobile.page_root).any(func(n):return n is Label and ("○" in n.text or "●" in n.text)),"No missing progress glyphs")
	var middle=opened.origin+Vector2(148,201)
	for delta in [Vector2(400,0),Vector2(0,210),Vector2(-200,0),Vector2(0,-190)]:
		await drag_pack(opened,middle,delta,true)
		await create_timer(.3).timeout
		check(opened.revealed==0 and opened.angles==Vector2.ZERO,"Paused tilt returns without advancing")
	await create_timer(.35).timeout
	check(opened.revealed==0 and opened.current.texture==opened.face,"Rotation returns to the front without advancing")
	drag_pack(opened,middle,Vector2(-135,0))
	await create_timer(.35).timeout
	check(opened.layers.get_child_count()==4,"Four cards remain after the first swipe")
	check(opened.revealed==1,"A quick swipe advances one card")
	for delta in [Vector2(0,-120),Vector2(125,0),Vector2(0,115)]:
		if opened.animating:await create_timer(1.35).timeout
		var previous=opened.revealed
		drag_pack(opened,middle,delta)
		await create_timer(.35).timeout
		check(opened.revealed==previous+1,"Directional swipe advances exactly once")
	var pack_source=["0103","0101","0105","0102","0104","0119","0101","0102","0104","0106"]
	var sorted=preload("res://pack_reveal.gd").new().configure(b,pack_source,0,true,"sorted",false,"tc",[0,1,5])
	check(sorted.cards==["0101","0102","0104","0103","0105","0101","0102","0104","0106","0119"],"Singulars close each TC pack independently")
	check(sorted.new_card_indices==[0,3,9] and pack_source[0]=="0103","Ordering preserves grants and new badges")
	sorted.free()
	b.animations_enabled=true
	b.rewards.opening_in_flight=true
	b.collection.pending_opening={"kind":"halloween","pack_count":1,"opening_id":"first-singular","cards":["H05"]}
	await render_screen("packs")
	b.rewards.opening_in_flight=false
	var spin=b.interface_nodes(b.mobile.page_root).filter(func(n):return n.has_meta("pack_reveal"))[0]
	check(absf(spin.origin.x+148.0-spin.size.x*.5)<.1 and b.control_on_screen(spin.current),"First Singular centers during container layout")
	spin.update_singular_pose(.5)
	check(spin.current.texture!=null and spin.current.texture==b.asset_texture("dorso.jpg"),"Full turn shows the card back halfway")
	await create_timer(.86).timeout
	check(not spin.animating and spin.current.texture==spin.face and spin.current.scale==Vector2.ONE,"Full turn settles face up")
	var settled=spin.current.position
	await create_timer(.48).timeout
	check(absf(spin.current.position.y-settled.y)>.1 and spin.current.position.distance_to(spin.origin)<=6.1,"Gentle idle float stays in frame")
	b.animations_enabled=false
	b.collection.pending_opening=null
	b.social.owner_id=identity
	b.social.loaded=true
	var peer={"name":"Amigo de prueba","id":"qa-local"}
	b.social.data={"friends":[peer],"friend_code":"ABCDEFGHIJKL"}
	await render_screen("friends")
	await render_screen("trades")
	b.social.data.trade_room={"id":"qa","active":true,"status":"confirming","peer":peer,"role":"host","host_connected":true,"guest_connected":true,"own_code":"0101","peer_code":"0102","own_confirmed":false,"peer_confirmed":false,"revision":1}
	await render_screen("trades")
	b.social_ui.rooms.review(b.social.room())
	await overlay_fits("trade confirmation")
	b.social.data.clear()
	b.cards_tab="decks";await render_screen("cards");await screenshot("my_decks")
	b.online_ui.section="private";await render_screen("multiplayer")
	b.online.lobby_mode="join";b.online.selected_deck=str(b.collection.decks[0].id);await render_screen("multiplayer");await screenshot("join")
	b.online.lobby_mode="create"
	await render_screen("multiplayer")
	var selectors=b.interface_nodes(b.mobile.page_root).filter(func(n):return n is Button and n.has_meta("room_deck"))
	check(selectors.size()==b.collection.playable_decks().size(),"Room lists all playable decks")
	check(selectors.all(func(n):return b.control_on_screen(n)),"Initial room deck choices fit the portrait screen")
	if selectors.size()>1:
		var target_deck=selectors[1].get_meta("room_deck")
		selectors[1].pressed.emit()
		await frames()
		check(b.online.selected_deck==target_deck,"Choosing another deck updates the room selection")
	b.online.slot=0
	b.online.room={"status":"waiting","code":"LOCAL","players":[{"name":"Tú","deck_id":"kajido"},null],"confirmed":[false,false]}
	await render_screen("multiplayer")
	b.online.room.clear()
	b.online.slot=-1
	b.catalog_detail("0100");await frames();check(b.overlay_shades.size()==1,"Portrait card detail opens")
	var center=b.overlay_shades.back().get_children().filter(func(n):return n is CenterContainer)[0]
	check(center.get_combined_minimum_size().x<=480,"Portrait card detail width fits")
	b.close_overlay(b.overlay_shades.back())
	b.preview_deck(b.collection.decks[0]);await frames();check(b.overlay_shades.size()==1,"Portrait deck preview opens");b.close_overlay(b.overlay_shades.back())
	b.deck_builder.owner=identity;b.deck_builder.editing={"id":"","nombre":"Prueba local","cartas":[],"custom":true,"draft":true,"portada":"custom_restos"}
	await render_screen("deck_builder");await screenshot("builder")
	var editor=b.mobile
	check(editor.builder_grid.columns==4,"Portrait deck editor uses four columns")
	b.deck_builder.query="0100"
	editor.filter_editor()
	check(editor.builder_grid.get_children().filter(func(tile):return tile.visible).size()==1,"Live search filters without leaving the field")
	editor.edit_quantity("0100",1)
	check(b.deck_builder.quantity("0100")==1,"Adding a card updates editor")
	editor.set_builder_tab("selected")
	await frames()
	editor.edit_quantity("0100",-1)
	check(editor.builder_empty.visible,"Removing last copy updates selected cards")
	b.deck_builder.open_design_picker()
	await overlay_fits("deck design")
	b.deck_builder.reset()
	b.show_visual_settings()
	await overlay_fits("visuals")
	b.show_audio_settings()
	await overlay_fits("audio")
	b.show_game_settings()
	await overlay_fits("game settings")
	b.tutorial.start();b.tutorial.begin();b.tutorial.active=false;b.game.take_visual_events();b.presenting=false;b.started=true;b.screen="table";b.render();await frames()
	check(is_instance_valid(b.action_panel),"Portrait board retains shared action panel")
	var resource=b.tutorial.refs.resource
	var source=b.targets.filter(func(n):return is_instance_valid(n) and n.uid==resource and n.zone=="hand")[0]
	var target=b.targets.filter(func(n):return is_instance_valid(n) and n.card_owner==b.human and n.zone=="resources")[0]
	check(b.tap_surface(source),"Portrait board selects the actual hand resource")
	check(b.tap_surface(target),"Portrait board plays a resource through shared rules")
	await frames()
	check(b.game.location(resource).zone=="resources","Resource changes zone on portrait board")
	check(b.action_panel.get_global_rect().end.y<=854,"Portrait action buttons fit: %s"%b.action_panel.get_global_rect().end.y)
	for node in b.interface_nodes(b.action_panel):
		if node is Button and node.visible:
			check(node.size.x>=140,"Portrait action has a readable touch width: "+node.text)
			check(node.size.y>=44,"Portrait action has a usable touch height: "+node.text)
	if b.action_panel.get_global_rect().end.y>854:
		for node in b.action_panel.get_parent().get_children():
			if node is Control:print("LAYOUT ",node.get_class()," ",node.get_global_rect()," min=",node.get_combined_minimum_size())
		for node in b.targets:
			if is_instance_valid(node) and node.card_owner==b.human and node.get_meta("pile",false):print("PILE ",node.zone," ",node.get_global_rect()," ",node.get_combined_minimum_size())
	await screenshot("board")
	b.show_configuration();await frames();check(b.overlay_shades.size()==1,"Portrait configuration opens")
	b.close_overlay(b.overlay_shades.back());b.show_audio_settings();await frames();check(b.overlay_shades.size()==1,"Portrait sound controls open")
	b.close_overlay(b.overlay_shades.back());b.show_game_settings();await frames();check(b.overlay_shades.size()==1,"Portrait game settings open")
	b.close_overlay(b.overlay_shades.back())
	b.account.access_token="";b.queue_free();await frames()
	print(JSON.stringify({"portrait":{"checks":checks,"failures":failures,"remote_writes":0}}))
	quit(0 if failures.is_empty() else 1)
