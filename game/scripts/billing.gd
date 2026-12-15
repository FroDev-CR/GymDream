extends RefCounted

# Monthly membership fee, its charges and the income calendar
# (docs/plan-v2.md, 2 and 4). Pure rules: no scene nodes.
#
# A game month is 4 weeks (28 days), so a member is charged on the same
# weekday every month. Days are absolute: day 0 is Monday of week 1.

const MONTH_DAYS = 28
const DEFAULT_FEE = 120
const MIN_FEE = 40
const MAX_FEE = 600
const FEE_STEP = 10
# Charges kept for the calendar and the account copy: about two months.
const LEDGER_DAYS = MONTH_DAYS*2

var fee = DEFAULT_FEE
# {"day":d,"id":member id,"amount":coins}
var ledger: Array = []

static func day_index(week_number: int, week_day: int) -> int:
	return (week_number-1)*7+week_day

# Month number, starting at 1.
static func month_of(day: int) -> int:
	return floori(float(day)/MONTH_DAYS)+1

const MONTH_NAMES = ["Enero","Febrero","Marzo","Abril","Mayo","Junio","Julio","Agosto","Septiembre","Octubre","Noviembre","Diciembre"]

# "Febrero"; from the second year on, "Febrero · año 2".
static func month_name(month: int) -> String:
	var year = floori((month-1)/12.0)+1
	return MONTH_NAMES[posmod(month-1,12)]+("" if year==1 else " · año %d" % year)

# Day of the month, 1..28.
static func day_of_month(day: int) -> int:
	return posmod(day,MONTH_DAYS)+1

static func first_day_of(month: int) -> int:
	return (month-1)*MONTH_DAYS

# True on the joining day and every 28 days after it.
static func is_due(joined_day: int, day: int) -> bool:
	return day>=joined_day and (day-joined_day)%MONTH_DAYS==0

static func clamp_fee(value: int) -> int:
	return clampi(snappedi(value,FEE_STEP),MIN_FEE,MAX_FEE)

func set_fee(value: int) -> int:
	fee = clamp_fee(value)
	return fee

func record(day: int, id: String, amount: int):
	ledger.append({"day":day,"id":id,"amount":amount})
	var oldest = day-LEDGER_DAYS
	while not ledger.is_empty() and int(ledger[0].day)<oldest: ledger.pop_front()

func paid(day: int, id: String) -> bool:
	for entry in ledger:
		if int(entry.day)==day and entry.id==id: return true
	return false

func collected_on(day: int) -> int:
	var total = 0
	for entry in ledger:
		if int(entry.day)==day: total += int(entry.amount)
	return total

# One entry per day of `month`: fees still due that day (from the active
# members' joining days), who pays them and what was already collected. `members` maps an
# id to {"joined_day","active"}; `today` marks past and future days.
func month_calendar(month: int, members: Dictionary, today: int) -> Array:
	var days: Array = []
	var start = first_day_of(month)
	for offset in range(MONTH_DAYS):
		var day = start+offset
		var payers: Array = []
		if day>=today:
			for id in members:
				var member: Dictionary = members[id]
				if member.get("active",false) and is_due(int(member.joined_day),day) and not paid(day,str(id)): payers.append(id)
		var collected = collected_on(day) if day<=today else 0
		days.append({"day":day,"date":offset+1,"due":payers.size()*fee,"payers":payers,"collected":collected,"today":day==today,"past":day<today})
	return days

# Income of one calendar day: what was collected plus what is still due.
static func day_amount(entry: Dictionary) -> int:
	return int(entry.collected)+int(entry.due)

# Fees for the whole month: collected so far plus still due.
static func month_total(calendar: Array) -> int:
	var total = 0
	for entry in calendar: total += day_amount(entry)
	return total

func to_dict() -> Dictionary:
	return {"fee":fee,"ledger":ledger}

func from_dict(data) -> void:
	fee = DEFAULT_FEE
	ledger = []
	if not data is Dictionary: return
	fee = clamp_fee(int(data.get("fee",DEFAULT_FEE)))
	var saved = data.get("ledger",[])
	if saved is Array:
		for entry in saved:
			if entry is Dictionary and str(entry.get("id","")).length()>0:
				ledger.append({"day":int(entry.get("day",0)),"id":str(entry.id),"amount":maxi(0,int(entry.get("amount",0)))})
