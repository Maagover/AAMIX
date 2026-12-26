extends "res://main.gd"

# This script is only copied into the separate /pruebas/ export.
func _ready():
	mobile_layout=true
	compact_layout=true
	super._ready()
	for service in [account,collection,rewards,online,online.realtime,social]:
		service.set_process(false)
	var identity="00000000-0000-4000-8000-000000000001"
	account.user={"id":identity,"user_metadata":{"display_name":"Pruebas"}}
	account.access_token="offline-demo"
	account.expires_at=Time.get_unix_time_from_system()+86400
	session_owner=identity
	guest=false
	collection.owner_id=identity
	collection.loaded=true
	collection.gift={"deck_id":"kajido"}
	collection.decks=game.decklists.duplicate(true)
	for code in game.catalog:
		collection.cards[code]=18 if game.catalog[code].clase=="Recurso" else 3
	collection.challenges=[{"stage":1,"unlocked":true,"completed":false,"missions":[]}]
	social.loaded=true
	restore_festival()
	match_finished.connect(festival_result)
	match_started.disconnect(rewards.match_started)
	match_finished.disconnect(rewards.match_finished)
	screen="home"
	render()

func open_account():
	show_notice("Perfil de prueba","El avance de Fin de Año se guarda en este dispositivo. Las cuentas reales están desconectadas.")

func show_multiplayer(private_room=false):
	online_ui.section="private" if private_room else "hub"
	screen="multiplayer"
	render()

# Preview is intentionally open early. Live schedule, America/Santiago,
# 2026-12-27 00:00 inclusive to 2027-01-04 00:00 exclusive.
const QUESTS=[
	["Juega 27 partidas",27,"2.027 Restos","restos",2027],
	["Gana 2 partidas",2,"7 sobres de carta individual","normal_packs",7],
	["Gana 7 partidas",7,"2 sobres TC","packs",2]
]
var save_path="user://aamix_preview_fin_2026.cfg"
var season={"played":0,"wins":0,"last":"","claimed":[],"extras":{}}
var festival_round=false
var counted=false
var chosen=0

func restore_festival():
	var cfg=ConfigFile.new()
	if cfg.load(save_path)!=OK:return
	season.merge(cfg.get_value("festival","state",{}),true)
	for key in ["packs","normal_packs","restos","pending_opening"]:
		if cfg.has_section_key("wallet",key):collection.set(key,cfg.get_value("wallet",key))
	for code in season.extras:
		collection.cards[code]=(18 if game.catalog[code].clase=="Recurso" else 3)+season.extras[code]

func save_festival():
	var cfg=ConfigFile.new()
	cfg.set_value("festival","state",season)
	for key in ["packs","normal_packs","restos","pending_opening"]:
		cfg.set_value("wallet",key,collection.get(key))
	if cfg.save(save_path)!=OK:push_warning("No se pudo guardar el avance de prueba")

func festival_home():
	pending_match={}
	screen="fiesta"
	render()

func next_rival():
	var stages=CHALLENGES.filter(func(stage):return stage.deck_id!=season.last)
	return challenge_opponent(stages[deck_rng.randi_range(0,stages.size()-1)].stage)

func festival_play():
	if festival_round and started and game.winner==-1 and not practice_match:
		screen="table";render();return
	selected_challenge_stage=0
	selected_event_battle=false
	start_match(chosen,next_rival())
	if screen=="versus" and not pending_match.is_empty():
		pending_match.festival=true
		render()

func track_festival_start(pending):
	festival_round=pending.get("festival",false)
	counted=false
	if festival_round:
		season.last=pending.opponent.id
		save_festival()

func is_festival_result():
	return festival_round and not practice_match

func abandon_match():
	if festival_round:counted=true
	super.abandon_match()

func festival_result(victory):
	if counted or not is_festival_result() or game.winner==-1:return
	counted=true
	season.played+=1
	if victory:season.wins+=1
	save_festival()

func progress_for(i):
	return season.played if i==0 else season.wins

func prize_art(i):
	if i==0:return rewards.RestosArt.texture()
	if i==1:return rewards.NormalPackArt.texture(false)
	return rewards.PackArt.texture(false)

func claim_festival(i):
	if i<0 or i>=QUESTS.size() or i in season.claimed:return
	var quest=QUESTS[i]
	if progress_for(i)<quest[1]:return
	season.claimed.append(i)
	collection.set(quest[3],collection.get(quest[3])+quest[4])
	save_festival()
	render()
	celebrate_reward("¡Misión cumplida!",quest[2],prize_art(i))

const EVENT_DATES="27 dic 2026 – 3 ene 2027"

func festival_masks(dimensions):
	var art=rewards.EventArt.new().configure(rewards.event_icon(),dimensions,false,animations_enabled)
	art.set_meta("festival_masks",true)
	return art

func festival_access(frame,art):
	var action=button("",festival_home)
	action.flat=true
	action.tooltip_text="Evento fin de año"
	action.set_meta("festival_access",true)
	for state in ["normal","hover","pressed","disabled"]:
		action.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	frame.add_child(action)
	var content=box(action,true,0)
	content.mouse_filter=Control.MOUSE_FILTER_IGNORE
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.add_child(festival_masks(Vector2(88,82)))
	for line in [["Evento fin de año",15], [EVENT_DATES,12]]:
		var caption=centered_label(line[0],line[1],Color("fff2cf") if line[1]==15 else Color.WHITE)
		if line[1]==15:mobile.emphasize(caption)
		caption.set_meta("mobile_no_wrap",true)
		caption.set_meta("reference_text",true)
		caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
		caption.add_theme_color_override("font_outline_color",Color("152122"))
		caption.add_theme_constant_override("outline_size",4)
		content.add_child(caption)
	var layout=func():
		var width=frame.size.x
		var ratio=minf(.50,maxf(.27,(width-146.0)/540.0))
		art.scale=Vector2.ONE*ratio
		art.position=Vector2((width-150.0-520.0*ratio)*.5,29.0*ratio)
		art.logo.set_meta("rest_position",Vector2(15,186))
		art.logo.position.y=186
		action.size=Vector2(150,126)
		action.position=Vector2(width-action.size.x,frame.size.y-action.size.y+20)
	frame.resized.connect(layout)
	layout.call_deferred()

func festival_page():
	var body=mobile.page("Fin de Año",go_home,false)
	body.alignment=BoxContainer.ALIGNMENT_CENTER
	body.add_child(festival_masks(Vector2(116,94)))
	var hero=mobile.sheet(body,14)
	hero.add_theme_stylebox_override("panel",visual_theme.flat(Color("123b39"),Color("dbb779"),16))
	var top=box(hero,true,6)
	for line in [["27 DIC 2026   ·   03 ENE 2027",15],["¡Hola, 2027!",34],["AAMIX te desea un hermoso año 2027",17]]:
		var t=mobile.text(top,line[0],line[1],true,Color("ffe3a2") if line[1]==34 else Color("fff6df"))
		t.set_meta("reference_text",true)
	var setup=box(mobile.sheet(body,12),true,9)
	mobile.text(setup,"Rival aleatorio del Desafío AAMIX",17,true)
	var picker=OptionButton.new()
	picker.alignment=HORIZONTAL_ALIGNMENT_CENTER
	picker.custom_minimum_size.y=46
	for deck in play_decks():picker.add_item("Tu mazo · "+str(deck.nombre))
	picker.select(chosen)
	picker.item_selected.connect(func(i):chosen=i)
	setup.add_child(picker)
	var resume=festival_round and started and game.winner==-1 and not practice_match
	picker.disabled=resume
	mobile.button(setup,"Continuar partida" if resume else "Jugar partida",festival_play,false,true)
	for i in range(QUESTS.size()):
		var quest=QUESTS[i]
		var row=box(mobile.sheet(body,11),false,10)
		row.alignment=BoxContainer.ALIGNMENT_CENTER
		var art=TextureRect.new()
		art.texture=prize_art(i)
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.custom_minimum_size=Vector2(50,66)
		row.add_child(art)
		var words=box(row,true,4)
		fill(words)
		words.alignment=BoxContainer.ALIGNMENT_CENTER
		mobile.emphasize(mobile.text(words,quest[0],17))
		mobile.text(words,quest[2],15)
		var bar=ProgressBar.new()
		bar.max_value=quest[1];bar.value=progress_for(i);bar.show_percentage=false
		bar.custom_minimum_size.y=7
		bar.add_theme_stylebox_override("background",visual_theme.flat(Color("c6c5ae"),Color.TRANSPARENT,4))
		bar.add_theme_stylebox_override("fill",visual_theme.flat(Color("299978"),Color.TRANSPARENT,4))
		words.add_child(bar)
		if i in season.claimed or progress_for(i)<quest[1]:
			var state=centered_label("Recibido" if i in season.claimed else "%d / %d"%[progress_for(i),quest[1]],16,TEXT)
			state.custom_minimum_size.x=85
			state.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			row.add_child(state)
		else:
			var claim=button("Cobrar",claim_festival.bind(i),false,true)
			claim.custom_minimum_size=Vector2(86,46)
			claim.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			row.add_child(claim)
	if collection.packs+collection.normal_packs>0 or collection.pending_opening is Dictionary:
		mobile.button(body,"Mis sobres",func():screen="packs";render())

func local_pack(kind,all_packs):
	if collection.pending_opening is Dictionary or kind not in ["normal_card","tc"]:return
	var key="normal_packs" if kind=="normal_card" else "packs"
	var amount=collection.get(key) if all_packs else 1
	if amount<1 or collection.get(key)<amount:return
	var pool=game.catalog.keys().filter(func(code):return str(code).is_valid_int() and str(code).begins_with("01") and game.catalog[code].clase!="Recurso")
	var cards=[]
	for n in range(amount*(1 if kind=="normal_card" else 5)):
		var code=pool.pick_random()
		cards.append(code)
		season.extras[code]=season.extras.get(code,0)+1
		collection.cards[code]+=1
	collection.set(key,collection.get(key)-amount)
	collection.pending_opening={"opening_id":collection.request_id(),"kind":kind,"cards":cards,"pack_count":amount}
	save_festival()
	rewards.opening_in_flight=true
	render()
	rewards.opening_in_flight=false

func finish_local_pack():
	collection.pending_opening=null
	rewards.reveal_id=""
	rewards.reveal_index=0
	save_festival()
	render()
