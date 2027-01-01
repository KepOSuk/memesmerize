class_name EquipmentPlacement
extends RefCounted

signal changed(message: String)

enum Result { FREE, SWAP, OUT_OF_BOUNDS, MULTIPLE, LOCKED, BUDGET }

var held_item: CombatEquipment
var held_turns: int = 0
var can_displace: Callable
var accepts_new_item: Callable
var _drafts: Dictionary[EquipmentLayout, EquipmentLayout] = {}


func view_of(layout: EquipmentLayout) -> EquipmentLayout:
	return _drafts.get(layout, layout)


func inspect(item: CombatEquipment, destination: EquipmentLayout, rect: Rect2i, is_new: bool) -> Result:
	if not rect.has_area() or not destination.bounds().encloses(rect):
		return Result.OUT_OF_BOUNDS
	if is_new and accepts_new_item.is_valid() and not accepts_new_item.call(item):
		return Result.BUDGET
	var overlaps: Array[CombatEquipment] = view_of(destination).overlapping_items(rect, item)
	if overlaps.size() > 1:
		return Result.MULTIPLE
	if overlaps.is_empty():
		return Result.FREE
	if can_displace.is_valid() and not can_displace.call(overlaps[0]):
		return Result.LOCKED
	return Result.SWAP


func place(item: CombatEquipment, turns: int, source: EquipmentLayout, destination: EquipmentLayout, origin: Vector2i) -> void:
	var rect := Rect2i(origin, EquipmentLayout.rotated_size(item, turns))
	var result: Result = inspect(item, destination, rect, source == null and held_item == null)
	if result != Result.FREE and result != Result.SWAP:
		cancel(_refusal(result))
		return
	var target: EquipmentLayout = _draft_for(destination)
	var previous: EquipmentLayout = _draft_for(source) if source != null else null
	if target == null or (source != null and (previous == null or not previous.has_item(item))):
		cancel("Impossible de préparer le déplacement.")
		return
	if result == Result.SWAP:
		held_item = target.overlapping_items(rect, item)[0]
		held_turns = target.rotation(held_item)
		target.remove(held_item)
	else:
		held_item = null
	if previous != null:
		previous.remove(item)
	if not target.add(item, origin, turns):
		cancel("Impossible de poser cet objet.")
		return
	if held_item != null:
		changed.emit("%s en main · R : pivoter · Échap : annuler" % held_item.display_name)
		return
	for layout in _drafts:
		layout.apply_arrangement(_drafts[layout])
	_drafts.clear()
	changed.emit("Objet rangé.")


func cancel(message: String = "Déplacement annulé.") -> void:
	_drafts.clear()
	held_item = null
	changed.emit(message)


func _draft_for(layout: EquipmentLayout) -> EquipmentLayout:
	if not _drafts.has(layout):
		var draft: EquipmentLayout = layout.copy()
		if draft == null:
			return null
		_drafts[layout] = draft
	return _drafts[layout]


func _refusal(result: Result) -> String:
	match result:
		Result.MULTIPLE:
			return "Plusieurs objets seraient déplacés : déplacement annulé."
		Result.LOCKED:
			return "Cet équipement est verrouillé pendant le choix du loot."
		Result.BUDGET:
			return "Budget dépassé. Retirez une offre déjà placée."
		_:
			return "L’objet ne tient pas à cet emplacement."
