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
	season={"played":0,"wins":0,"last":"","claimed":[],"extras":{}}
	restore_festival()
	collection.packs=maxi(1,collection.packs)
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
var save_path="user://aamix_preview_fin_2026.cfg"
var counted=false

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

func festival_active():return true
func sync_festival():pass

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

func claim_festival(i):
	if i<0 or i>=QUESTS.size() or i in season.claimed:return
	var quest=QUESTS[i]
	if progress_for(i)<quest[1]:return
	season.claimed.append(i)
	collection.set(quest[3],collection.get(quest[3])+quest[4])
	save_festival()
	render()
	celebrate_reward("¡Misión cumplida!",quest[2],prize_art(i))

func local_pack(kind,all_packs):
	if collection.pending_opening is Dictionary or kind not in ["normal_card","tc"]:return
	var key="normal_packs" if kind=="normal_card" else "packs"
	var amount=collection.get(key) if all_packs else 1
	if amount<1 or collection.get(key)<amount or rewards.opening_in_flight:return
	rewards.opening_request_kind=kind
	rewards.opening_in_flight=true
	render()
	await get_tree().create_timer(.65).timeout
	var pool=game.catalog.keys().filter(func(code):return str(code).is_valid_int() and str(code).begins_with("01") and game.catalog[code].clase!="Recurso")
	# The repeatable demo pack always showcases a Singular. No live grants.
	var demo=kind=="tc" and amount==1
	var special=pool.filter(func(code):return preload("res://pack_reveal.gd").is_singular(code))
	if demo:pool=pool.filter(func(code):return not preload("res://pack_reveal.gd").is_singular(code))
	var cards=[]
	for n in range(amount*(1 if kind=="normal_card" else 5)):
		var code=special.pick_random() if demo and n==4 else pool.pick_random()
		cards.append(code)
		season.extras[code]=season.extras.get(code,0)+1
		collection.cards[code]+=1
	collection.set(key,collection.get(key)-amount)
	collection.pending_opening={"opening_id":collection.request_id(),"kind":kind,"cards":cards,"pack_count":amount}
	save_festival()
	render()
	rewards.opening_in_flight=false

func finish_local_pack():
	collection.packs=maxi(1,collection.packs)
	collection.pending_opening=null
	rewards.reveal_id=""
	rewards.reveal_index=0
	save_festival()
	render()
