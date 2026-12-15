extends RefCounted

const Session = preload("res://scripts/session.gd")
# La consulta usa la sesión activa de Clerk. No incluye datos de la partida.
# El servidor filtra por identidad y sólo acepta lectura de la propia fila.
const CONSULTA = """
(() => {
 const clerk = window.Clerk, config = window.GYM_AUTH_CONFIG;
 const id = clerk?.user?.id, session = clerk?.session;
 if (!id || !session || !config?.supabaseUrl) return false;
 const old = window.gymTestAccess;
 const check = {id,session:session.id,ok:old?.id===id && old.session===session.id && old.ok===true};
 window.gymTestAccess = check;
 (async () => {
   const token = await session.getToken();
   if (!token) return;
   const url = new URL('/rest/v1/gym_testers', config.supabaseUrl);
   url.searchParams.set('select','user_id,enabled');
   url.searchParams.set('user_id','eq.'+id);
   const response = await fetch(url,{cache:'no-store',headers:{
     apikey:config.supabaseAnonKey, Authorization:'Bearer '+token
   }});
   if (!response.ok) return;
   const rows = await response.json();
   check.ok = rows.length===1 && rows[0].enabled===true && rows[0].user_id===id;
   check.done = true;
 })().catch(()=>{});
 return true;
})()
"""
const ESTADO = """
(() => {
 const check = window.gymTestAccess;
 if (!check || check.id!==window.Clerk?.user?.id || check.session!==window.Clerk?.session?.id) return '';
 return check.done ? (check.ok ? check.id : '-') : (check.ok ? '~' : '');
})()
"""
var identidad := ""
var siguiente := 0
var consultar_estado := 0
var valido_hasta := 0

func vigente() -> bool:
	if not Session.cloud() or Session.signing_out or identidad!=Session.user_id: return false
	if not OS.has_feature("web"): return false
	return Time.get_ticks_msec()<valido_hasta and JavaScriptBridge.eval(ESTADO,true) in [identidad,"~"]

func actualizar() -> bool:
	if not OS.has_feature("web") or not Session.cloud() or Session.signing_out: return false
	var ahora = Time.get_ticks_msec()
	if identidad!=Session.user_id:
		identidad = Session.user_id
		siguiente = 0
		valido_hasta = 0
	if ahora>=siguiente:
		siguiente = ahora+15000
		consultar_estado = ahora+10000
		JavaScriptBridge.eval(CONSULTA,true)
	if ahora<consultar_estado:
		var resultado = JavaScriptBridge.eval(ESTADO,true)
		if resultado==identidad or resultado=="-":
			consultar_estado = 0
			valido_hasta = ahora+300000 if resultado==identidad else 0
			siguiente = ahora+270000 if resultado==identidad else ahora+60000
	return vigente()
