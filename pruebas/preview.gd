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
	screen="home"
	render()

func open_account():
	show_notice("Perfil de prueba","Los cambios se reinician al recargar. Las cuentas reales están desconectadas.")

func show_multiplayer(private_room=false):
	online_ui.section="private" if private_room else "hub"
	screen="multiplayer"
	render()
