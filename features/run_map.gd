class_name RunMap
extends RefCounted

enum Stop { NONE, START, DUEL, EVENT, ELITE, MERCHANT, PATROL, END }

const ELITE_GOLD_BONUS: int = 20
const HEAL_PRICE: int = 15
const HEAL_AMOUNT: int = 30
const EVENT_GOLD: int = 10
const EVENT_HEAL: int = 20


static func connections(stop: Stop) -> Array[Stop]:
	match stop:
		Stop.START:
			return [Stop.DUEL]
		Stop.DUEL:
			return [Stop.EVENT, Stop.ELITE]
		Stop.EVENT, Stop.ELITE:
			return [Stop.MERCHANT]
		Stop.MERCHANT:
			return [Stop.PATROL]
		Stop.PATROL:
			return [Stop.END]
	return []


static func encounter(stop: Stop) -> String:
	match stop:
		Stop.DUEL:
			return "res://features/combat/scenes/battle.tscn"
		Stop.ELITE:
			return "res://features/combat/scenes/battle_trio.tscn"
		Stop.PATROL:
			return "res://features/combat/scenes/battle_duo.tscn"
	return ""


static func title(stop: Stop) -> String:
	match stop:
		Stop.START:
			return "Départ"
		Stop.DUEL:
			return "Duel · combat standard"
		Stop.EVENT:
			return "Événement · fouiller la rue"
		Stop.ELITE:
			return "Élite · 3 ennemis (+%d or)" % ELITE_GOLD_BONUS
		Stop.MERCHANT:
			return "Marchand"
		Stop.PATROL:
			return "Patrouille · combat standard"
		Stop.END:
			return "Arrivée"
	return ""
