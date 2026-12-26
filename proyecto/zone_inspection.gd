extends RefCounted
## A passive reader survives board renders; it never advances or pauses the rules.
var board
var shade
var grid
var scroll
var player=-1
var zone=""
var signature=""
var play_button
var guitar=-1

func _init(value):board=value
func is_open():return is_instance_valid(shade) and not shade.is_queued_for_deletion()
func open(p,z):
	if p not in [0,1] or z not in ["graveyard","burned"] or not board.started:return
	close()
	player=p;zone=z;signature=""
	var center=board.overlay("inspection")
	shade=center.get_parent();shade.set_meta("passive_inspection",true)
	var body=board.box(board.panel(center),true,12)
	body.custom_minimum_size=Vector2(1070,600)
	body.add_child(board.label("%s · %s" % [board.game.players[p].name,board.game.zone_name(z)],24,board.GOLD))
	play_button=board.button("Jugar Guitarramala",play_guitar,false,true)
	body.add_child(play_button)
	scroll=ScrollContainer.new();scroll.custom_minimum_size=Vector2(1040,480);scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	grid=GridContainer.new();grid.columns=3 if board.mobile_layout else 7;scroll.add_child(grid)
	body.add_child(board.button("Volver a la mesa",close))
	refresh()
func refresh():
	if not is_open():return
	if board.screen!="table" or not board.started or board.game.players.size()!=2:
		close();return
	var cards=board.game.players[player][zone]
	guitar=-1
	if zone=="graveyard" and player==board.human:
		for uid in cards:
			if board.game.code(uid)=="0134":
				guitar=uid
				break
	play_button.visible=guitar!=-1
	if guitar!=-1:
		play_button.disabled=not playable()
		play_button.text="Jugar Guitarramala · 7 recursos"
		if play_button.disabled:
			play_button.text="Guitarramala · Fase principal" if board.game.phase!="main" or board.game.actor!=player else "Guitarramala · Requiere 7 recursos"
	var state=str(cards)
	if state==signature:return
	signature=state
	for child in grid.get_children():grid.remove_child(child);child.queue_free()
	board.targets=board.targets.filter(func(n):return is_instance_valid(n) and n.zone!="inspection")
	for uid in cards:
		var tile=board.card(grid,uid,"inspection",player,116 if board.mobile_layout else 137,158 if board.mobile_layout else 183)
		if board.mobile_layout:tile.clicked=board.open_card_detail.bind(uid)
	if cards.is_empty():grid.add_child(board.label("Sin cartas en esta zona.",18,board.MUTED))
func close():
	if is_open():board.close_overlay(shade)
	shade=null;signature=""
	if board!=null:board.targets=board.targets.filter(func(n):return is_instance_valid(n) and n.zone!="inspection")

func playable():
	return player==board.human and board.game.actor==player and not board.presenting and not board.fx.busy and board.game.can_play(guitar) and not (board.online.in_match() and board.online.waiting_action())

func play_guitar():
	if not is_open() or not playable() or guitar not in board.game.players[player].graveyard:return
	var uid=guitar
	close()
	board.request_card(uid)
