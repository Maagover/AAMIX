import fs from 'node:fs/promises';
import path from 'node:path';

// Apply drafts only to a clean, disposable project after both live exports.
export async function preparePreview(root,project,build) {
  const draft=path.join(build,'preview-source');
  await fs.rm(draft,{recursive:true,force:true});
  await fs.cp(project,draft,{recursive:true,filter:file=>path.basename(file)!=='.godot'});
  await fs.cp(path.join(root,'pruebas'),draft,{recursive:true});
  async function patch(file,pattern,value) {
    const target=path.join(draft,file);
    const original=await fs.readFile(target,'utf8');
    const next=original.replace(pattern,()=>value);
    if(next===original)throw new Error('Missing preview hook in '+file);
    await fs.writeFile(target,next);
  }
  await fs.writeFile(path.join(draft,'data/cuentas.json'),'{}');
  await patch('account.gd',/func _ready\(\):[\s\S]*?(?=\nfunc )/,'func _ready():\n\tconfigured=false\n');
  await patch('main.tscn','res://main.gd','res://preview.gd');
  await patch('project.godot',/config\/custom_user_dir_name="[^"]+"/,'config/custom_user_dir_name="AAMIX-Pruebas"');
  await patch('web/shell.html',/<title>.*<\/title>/,'<title>AAMIX · Pruebas</title>\n<meta name="robots" content="noindex,nofollow">\n<meta http-equiv="Content-Security-Policy" content="connect-src \'self\' blob: data:">');
  await patch('web/shell.html',/window\.aamixSession =[\s\S]*?(?=const config = \$GODOT_CONFIG)/,'// Offline build. No session storage or RPC bridge.\n    ');
  await patch('web/shell.html','Pulsa para jugar','Entrar a pruebas');
  await patch('web/shell.html','Juega como invitado o inicia sesión con tu cuenta de PC.','Perfil de prueba · Sin conexión al servidor. Fin de Año · Avance local.');
  // No network calls, including retries. The trial has only local decks.
  for (const [file,signature,guard] of [
    ['collection.gd','func request(endpoint, body):','if account.service_url.is_empty():return fail("Solo disponible en el juego principal")'],
    ['social.gd','func request(endpoint, payload, quiet = false):','if board.account.service_url.is_empty():return false'],
    ['online_match.gd','func request(endpoint,body):','if board.account.service_url.is_empty():return {"ok":false}'],
    ['rewards_ui.gd','func prepare_match(deck_id, challenge_stage = 0, event_battle = false):','if board.account.service_url.is_empty():return board.owned_deck(deck_id).duplicate(true)']
  ]) await patch(file,signature,signature+'\n\t'+guard);
  await patch('mobile_ui.gd','"intro": intro()', '"intro": intro()\n\t\t"fiesta": b.festival_page()');
  await patch('mobile_ui.gd','hero(body,196)','hero(body,222)');
  await patch('mobile_ui.gd','frame.resized.connect(fit_hero.bind(frame,art))','if b.screen=="home":\n\t\tb.festival_access(frame,art)\n\t\treturn\n\tframe.resized.connect(fit_hero.bind(frame,art))');
  await patch('mobile_ui.gd','b.screen not in ["gift_code","multiplayer"','b.screen not in ["fiesta","gift_code","multiplayer"');
  await patch('mobile_ui.gd','page("Preparar partida",return_to_decks)','page("Fin de Año" if b.pending_match.has("festival") else "Preparar partida",b.festival_home if b.pending_match.has("festival") else return_to_decks)');
  await patch('rewards_ui.gd','func start_opening(kind = "tc", all_packs = false):','func start_opening(kind = "tc", all_packs = false):\n\tif board.account.service_url.is_empty():\n\t\tboard.local_pack(kind,all_packs)\n\t\treturn');
  await patch('rewards_ui.gd','func finish_opening():','func finish_opening():\n\tif board.account.service_url.is_empty():\n\t\tboard.finish_local_pack()\n\t\treturn');
  await patch('main.gd','game.new_game(-1, match_decks)','game.new_game(-1, match_decks)\n\tcall("track_festival_start",pending_match)');
  await patch('main.gd',/elif active_challenge_stage>0:\r?\n\t\tif victory:/,'elif call("is_festival_result"):\n\t\tcontrols.add_child(button("Otra partida",Callable(self,"festival_play"),false,true))\n\t\tcontrols.add_child(button("Evento",Callable(self,"festival_home")))\n\telif active_challenge_stage>0:\n\t\tif victory:');
  return draft;
}
