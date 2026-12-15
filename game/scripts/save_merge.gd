extends RefCounted

# Compares the save in this browser with the one in the player's account and
# decides what signing in should do. Pure functions over save JSON text.

const MONTHS = ["ene","feb","mar","abr","may","jun","jul","ago","sep","oct","nov","dic"]

# Level, coins, visits and save time of a save; "meaningful" marks progress
# worth keeping (any visit, purchase or building work).
static func summary(text: String) -> Dictionary:
	var json = JSON.new()
	var data = json.data if not text.is_empty() and json.parse(text)==OK else null
	if not data is Dictionary: return {"valid":false,"meaningful":false,"level":1,"coins":0,"visits":0,"saved_at":0}
	var decorations = data.get("decorations",[])
	var built = data.get("upper_floor",false)==true or int(data.get("expansion_stage",0))>0
	var visits = maxi(0,int(data.get("visits",0)))
	return {
		"valid":true,
		"meaningful":visits>0 or built or (decorations is Array and not decorations.is_empty()),
		"level":maxi(1,int(data.get("level",1))),
		"coins":maxi(0,int(data.get("coins",0))),
		"visits":visits,
		"saved_at":maxi(0,int(data.get("saved_at",0))),
	}

# "cloud": use the account save. "ask": both have progress, let the player
# choose. "offer_upload": only this browser has progress. "fresh": neither.
static func decide(local_text: String, cloud_text: String) -> String:
	var has_local = summary(local_text).meaningful
	var has_cloud = summary(cloud_text).valid
	if has_cloud and has_local: return "ask"
	if has_cloud: return "cloud"
	if has_local: return "offer_upload"
	return "fresh"

# The more recent of two copies of the same account; the cloud wins ties.
static func newest(cache_text: String, cloud_text: String) -> String:
	var cache = summary(cache_text)
	var cloud = summary(cloud_text)
	if not cache.valid: return cloud_text if cloud.valid else ""
	if not cloud.valid: return cache_text
	return cache_text if int(cache.saved_at)>int(cloud.saved_at) else cloud_text

static func describe(text: String) -> String:
	var info = summary(text)
	if not info.valid: return "Sin partida"
	var line = "Nivel %d · %d monedas · %d visitas" % [info.level,info.coins,info.visits]
	if int(info.saved_at)<=0: return line
	return line+"\n"+date_text(int(info.saved_at))

static func date_text(unix: int) -> String:
	var local = Time.get_datetime_dict_from_unix_time(unix+_utc_offset())
	return "%d %s %d · %02d:%02d" % [local.day,MONTHS[int(local.month)-1],local.year,local.hour,local.minute]

static func _utc_offset() -> int:
	return int(Time.get_time_zone_from_system().get("bias",0))*60
