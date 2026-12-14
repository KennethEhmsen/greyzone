class_name Score
extends RefCounted
## One soldier's points for one mission. main.gd feeds it events as they
## happen (kills, armour, objectives) and the end-of-mission facts (accuracy,
## time, civilians, squad); the results screen shows breakdown(), total() and
## rank(). Pure data with no scene access, so tests and co-op can use it as is.
##
## Points:
##   kill 100, headshot +50, machine gunner or sniper +50, squad mate's kill 25,
##   armour 500, objective 250, mission complete 1000,
##   accuracy up to 500 (at 100%, needs 5+ shots), each civilian unharmed 50,
##   each squad mate alive 200, every second under par time 2 (completed only,
##   at most 600),
##   each checkpoint used -300. The total is multiplied by the difficulty:
##   Recruit x0.75, Regular x1, Veteran x1.5.

signal changed(total: int, popup: String)

const KILL := 100
const HEADSHOT := 50
const SPECIALIST := 50
const SQUAD_KILL := 25
const ARMOUR := 500
const OBJECTIVE := 250
const MISSION_COMPLETE := 1000
const ACCURACY_MAX := 500
const ACCURACY_MIN_SHOTS := 5
const CIVILIAN_SAFE := 50
const SQUAD_ALIVE := 200
const TIME_BONUS := 2
const TIME_BONUS_MAX := 600
const CHECKPOINT := -300
const DIFFICULTY_MULT: Array[float] = [0.75, 1.0, 1.5]
## [fraction of the potential score, rank, title], best first.
const RANKS := [
	[0.85, "S", "Outstanding"],
	[0.70, "A", "Excellent"],
	[0.55, "B", "Good"],
	[0.40, "C", "Fair"],
	[0.00, "D", "Poor"],
]

enum Credit { NONE, PLAYER, SQUAD }

# Live events.
var kills := 0
var headshots := 0
var specialists := 0
var squad_kills := 0
var armour := 0
var objectives := 0

# Facts filled in at the end of the mission.
var completed := false
var shots := 0
var hits := 0
var civilians_total := 0
var civilians_harmed := 0
var squad_total := 0
var squad_alive := 0
var elapsed := 0.0
var par_time := 0.0
var checkpoints_used := 0
var difficulty := 1

# What was there to get, for the rank.
var enemies_total := 0
var armour_total := 0
var objectives_total := 0


## Who gets the points for something `source` did: you (your rifle, grenade,
## rocket, drone or bomb), your squad, or nobody (mortars, enemy fire).
static func credit_for(source: Object) -> Credit:
	if source == null or not is_instance_valid(source):
		return Credit.NONE
	if source is Player:
		return Credit.PLAYER
	if source is Friendly:
		return Credit.SQUAD
	if source is Grenade:
		return credit_for((source as Grenade).thrower)
	if source is Rocket:
		return credit_for((source as Rocket).shooter)
	if source is FpvDrone or source is DroneBomb:
		return Credit.PLAYER
	return Credit.NONE


## An enemy down. Returns the points it was worth.
func add_kill(headshot := false, specialist := false) -> int:
	kills += 1
	var points := KILL
	var label := "Kill"
	if headshot:
		headshots += 1
		points += HEADSHOT
		label = "Headshot"
	if specialist:
		specialists += 1
		points += SPECIALIST
		label += ", specialist"
	_changed("+%d  %s" % [points, label])
	return points


func add_squad_kill() -> int:
	squad_kills += 1
	_changed("+%d  Squad kill" % SQUAD_KILL)
	return SQUAD_KILL


func add_armour() -> int:
	armour += 1
	_changed("+%d  Armour destroyed" % ARMOUR)
	return ARMOUR


func add_objective() -> int:
	objectives += 1
	_changed("+%d  Objective" % OBJECTIVE)
	return OBJECTIVE


func accuracy() -> float:
	return 0.0 if shots <= 0 else clampf(float(hits) / shots, 0.0, 1.0)


func time_bonus() -> int:
	if not completed or par_time <= 0.0:
		return 0
	return clampi(int((par_time - elapsed) * TIME_BONUS), 0, TIME_BONUS_MAX)


func accuracy_bonus() -> int:
	return roundi(accuracy() * ACCURACY_MAX) if shots >= ACCURACY_MIN_SHOTS else 0


## [label, points] for every line that scored, in the order the results show them.
func breakdown() -> Array:
	var lines := []
	_line(lines, "Kills x%d" % kills, kills * KILL)
	_line(lines, "Headshots x%d" % headshots, headshots * HEADSHOT)
	_line(lines, "Specialists x%d" % specialists, specialists * SPECIALIST)
	_line(lines, "Squad kills x%d" % squad_kills, squad_kills * SQUAD_KILL)
	_line(lines, "Armour x%d" % armour, armour * ARMOUR)
	_line(lines, "Objectives x%d" % objectives, objectives * OBJECTIVE)
	_line(lines, "Mission complete", MISSION_COMPLETE if completed else 0)
	_line(lines, "Accuracy %d%%" % roundi(accuracy() * 100.0), accuracy_bonus())
	_line(lines, "Civilians safe x%d" % civilians_safe(), civilians_safe() * CIVILIAN_SAFE)
	_line(lines, "Squad alive x%d" % squad_alive, squad_alive * SQUAD_ALIVE)
	_line(lines, "Under par time", time_bonus())
	_line(lines, "Checkpoints x%d" % checkpoints_used, checkpoints_used * CHECKPOINT)
	return lines


func civilians_safe() -> int:
	return maxi(0, civilians_total - civilians_harmed)


## Points before the difficulty multiplier.
func subtotal() -> int:
	var sum := 0
	for l: Array in breakdown():
		sum += l[1]
	return sum


func multiplier() -> float:
	return DIFFICULTY_MULT[clampi(difficulty, 0, DIFFICULTY_MULT.size() - 1)]


func total() -> int:
	return maxi(0, roundi(subtotal() * multiplier()))


## What the HUD shows during the mission: the live events only, multiplied.
func running_total() -> int:
	var sum := kills * KILL + headshots * HEADSHOT + specialists * SPECIALIST + squad_kills * SQUAD_KILL \
		+ armour * ARMOUR + objectives * OBJECTIVE
	return roundi(sum * multiplier())


## A very good run's subtotal: every enemy (half by headshot), every vehicle
## and objective, 60% accuracy, nobody lost and 40% under par.
func potential() -> int:
	return roundi(enemies_total * (KILL + HEADSHOT * 0.5) + armour_total * ARMOUR
		+ objectives_total * OBJECTIVE + MISSION_COMPLETE + ACCURACY_MAX * 0.6
		+ civilians_total * CIVILIAN_SAFE + squad_total * SQUAD_ALIVE
		+ minf(par_time * 0.4 * TIME_BONUS, TIME_BONUS_MAX))


## S to D, from how much of the potential you earned beyond simply finishing.
## A failed mission is at best a D.
func rank() -> String:
	return _rank_row()[1]


func rank_title() -> String:
	return _rank_row()[2]


func _rank_row() -> Array:
	if not completed:
		return RANKS[-1]
	var fraction := float(subtotal() - MISSION_COMPLETE) / maxf(1.0, potential() - MISSION_COMPLETE)
	for r: Array in RANKS:
		if fraction >= r[0]:
			return r
	return RANKS[-1]


## The score as plain data, for saving and for sending to co-op peers.
func to_dict() -> Dictionary:
	return {
		"kills": kills, "headshots": headshots, "specialists": specialists, "squad_kills": squad_kills,
		"armour": armour, "objectives": objectives, "completed": completed, "shots": shots, "hits": hits,
		"civilians_total": civilians_total, "civilians_harmed": civilians_harmed,
		"squad_total": squad_total, "squad_alive": squad_alive, "elapsed": elapsed, "par_time": par_time,
		"checkpoints_used": checkpoints_used, "difficulty": difficulty,
		"enemies_total": enemies_total, "armour_total": armour_total, "objectives_total": objectives_total,
	}


static func from_dict(d: Dictionary) -> Score:
	var s := Score.new()
	for key: String in d:
		if key in s:
			s.set(key, d[key])
	return s


## The results screen's score block: total, rank, then the breakdown four to a line.
func summary_text(new_best := false) -> String:
	var head := "SCORE %d    Rank %s  %s" % [total(), rank(), rank_title()]
	if multiplier() != 1.0:
		head += "    (difficulty x%.2f)" % multiplier()
	if new_best:
		head += "    NEW BEST"
	var parts := PackedStringArray()
	for l: Array in breakdown():
		parts.append("%s %+d" % [l[0], l[1]])
	var rows := PackedStringArray([head])
	for i in range(0, parts.size(), 4):
		rows.append("   ".join(parts.slice(i, i + 4)))
	return "\n".join(rows)


func _line(lines: Array, label: String, points: int) -> void:
	if points != 0:
		lines.append([label, points])


func _changed(popup: String) -> void:
	changed.emit(running_total(), popup)
