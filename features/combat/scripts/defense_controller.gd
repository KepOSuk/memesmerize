class_name DefenseController
extends Node
## Turns player input into defensive outcomes (dodge, parry, guard, counter) for one combatant.

const ACTION_GUARD: StringName = &"guard"
const ACTION_DODGE: StringName = &"dodge"
const ACTION_PARRY: StringName = &"parry"
const ACTION_COUNTER: StringName = &"counter"

const DODGE_COST: int = 5
const PARRY_COST: int = 8
const COUNTER_COST: int = 5

const DODGE_WINDOW_MSEC: int = 350
const PARRY_WINDOW_MSEC: int = 150
const COUNTER_CUE_MSEC: int = 700
const COUNTER_TOLERANCE_MSEC: int = 150

@export var defender: Combatant

var guard_available: bool = false

var _active: bool = false
var _dodge_msec: int = -1
var _parry_msec: int = -1
var _counter_open: bool = false
var _counter_start_msec: int = 0
var _counter_pressed: bool = false
var _counter_success: bool = false


static func register_inputs() -> void:
	_register_key(ACTION_GUARD, KEY_Q)
	_register_key(ACTION_DODGE, KEY_SPACE)
	_register_key(ACTION_PARRY, KEY_E)
	_register_key(ACTION_COUNTER, KEY_F)


static func describe_controls() -> String:
	return "Avant l’impact : Espace · esquive (%d ms, %d énergie)  |  E · parade sur bleu (%d ms, %d énergie)\nQ · maintenir jusqu’à l’impact sur rouge ou bleu avec un bouclier" % [
		DODGE_WINDOW_MSEC, DODGE_COST, PARRY_WINDOW_MSEC, PARRY_COST]


func describe_reactions(attack: AttackData) -> String:
	var reactions: String = "Espace · esquive dans les %d ms avant l’impact (%d énergie)" % [
		DODGE_WINDOW_MSEC, DODGE_COST]
	if attack.is_parryable():
		reactions += "\nE · parade dans les %d ms avant l’impact (%d énergie)" % [PARRY_WINDOW_MSEC, PARRY_COST]
	var guard_cost: int = attack.block_cost()
	if guard_cost > 0:
		reactions += "  |  " if attack.is_parryable() else "\n"
		reactions += "Q · maintenir jusqu’à l’impact (%d énergie)" % guard_cost if guard_available \
			else "Garde indisponible : pas de bouclier"
	return reactions


static func describe_counter() -> String:
	return "F · au signal de l’anneau (%d ms ± %d ms après son apparition, %d énergie)" % [
		COUNTER_CUE_MSEC, COUNTER_TOLERANCE_MSEC, COUNTER_COST]


static func _register_key(action: StringName, keycode: Key) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var event := InputEventKey.new()
	event.keycode = keycode
	InputMap.action_add_event(action, event)


func _ready() -> void:
	assert(defender != null, "DefenseController needs a defender.")


func _process(_delta: float) -> void:
	if _active:
		defender.set_guarding(_is_guard_requested())


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION_DODGE):
		_on_reaction_pressed(DODGE_COST, true)
	elif event.is_action_pressed(ACTION_PARRY):
		_on_reaction_pressed(PARRY_COST, false)
	elif event.is_action_pressed(ACTION_COUNTER):
		_on_counter_pressed()


## Enables reactions (and clears stale presses). Call when the defender is about to be attacked.
func set_active(active: bool) -> void:
	_active = active
	_dodge_msec = -1
	_parry_msec = -1
	if not active:
		defender.set_guarding(false)


## Resolves an incoming attack at the moment of impact. Priority: parry > dodge > guard.
func evaluate(attack: AttackData) -> AttackData.Outcome:
	var now: int = Time.get_ticks_msec()
	var parried: bool = attack.is_parryable() and _parry_msec >= 0 and now - _parry_msec <= PARRY_WINDOW_MSEC
	var dodged: bool = _dodge_msec >= 0 and now - _dodge_msec <= DODGE_WINDOW_MSEC
	_dodge_msec = -1
	_parry_msec = -1
	if parried:
		return AttackData.Outcome.PARRIED
	if dodged:
		return AttackData.Outcome.DODGED
	var guard_cost: int = attack.block_cost()
	if guard_cost > 0 and _is_guard_requested():
		if defender.spend_stamina(guard_cost):
			return AttackData.Outcome.BLOCKED
		defender.spend_stamina(defender.current_stamina)
		print("[Combat] %s : garde brisée." % defender.data.display_name)
		defender.show_popup("Garde brisée !", Color(1.0, 0.5, 0.2))
	return AttackData.Outcome.HIT


func _is_guard_requested() -> bool:
	return guard_available and Input.is_action_pressed(ACTION_GUARD)


## Shows the counter cue and returns true if the player pressed the counter key on time.
func run_counter_window() -> bool:
	_counter_open = true
	_counter_pressed = false
	_counter_success = false
	_counter_start_msec = Time.get_ticks_msec()
	defender.show_counter_cue(COUNTER_CUE_MSEC / 1000.0)
	await get_tree().create_timer((COUNTER_CUE_MSEC + COUNTER_TOLERANCE_MSEC) / 1000.0).timeout
	_counter_open = false
	return _counter_success


func _on_reaction_pressed(cost: int, is_dodge: bool) -> void:
	if not _active:
		return
	if not defender.spend_stamina(cost):
		defender.show_popup("Épuisé", Color(0.7, 0.7, 0.7))
		return
	if is_dodge:
		_dodge_msec = Time.get_ticks_msec()
	else:
		_parry_msec = Time.get_ticks_msec()


func _on_counter_pressed() -> void:
	if not _counter_open or _counter_pressed:
		return
	if not defender.spend_stamina(COUNTER_COST):
		defender.show_popup("Épuisé", Color(0.7, 0.7, 0.7))
		return
	_counter_pressed = true
	var elapsed: int = Time.get_ticks_msec() - _counter_start_msec
	_counter_success = absi(elapsed - COUNTER_CUE_MSEC) <= COUNTER_TOLERANCE_MSEC
	if not _counter_success:
		defender.show_popup("Raté", Color(0.7, 0.7, 0.7))
