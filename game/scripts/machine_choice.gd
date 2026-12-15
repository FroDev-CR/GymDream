extends RefCounted

# Which machine a client picks for a step, and whether they queue for it
# (docs/plan-v2.md, 3.3). Pure.

const CONDITION_WEIGHT = 0.10
const NOVELTY_WEIGHT = 20.0
const DISTANCE_WEIGHT = 0.6
const WAIT_WEIGHT = 4.0

# How much a client wants one machine. `stats` has comfort and quality;
# `distance` is in grid cells; `expected_wait` in seconds; `novelty` is 1
# for a model the client never tried.
static func value(personality: Dictionary, stats: Dictionary, condition: float, distance: float, expected_wait: float, novelty: float = 0.0) -> float:
	return float(personality.get("comfort",0.25))*float(stats.get("comfort",60))+float(personality.get("quality",0.25))*float(stats.get("quality",60))+CONDITION_WEIGHT*condition+float(personality.get("novelty",0.0))*novelty*NOVELTY_WEIGHT-DISTANCE_WEIGHT*distance-expected_wait*float(personality.get("wait",0.25))*WAIT_WEIGHT

# options: [{"key","value","available"}], where `available` means free and
# nobody ahead in its queue. Returns the best option with "queue" true when
# the client has to wait for it, or {} when there is no option at all.
static func pick(options: Array) -> Dictionary:
	var best: Dictionary = {}
	for option in options:
		if best.is_empty() or float(option.value)>float(best.value): best = option
	if best.is_empty(): return {}
	var result = best.duplicate()
	result.queue = not bool(best.available)
	return result
