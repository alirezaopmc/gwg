class_name DraftService
extends RefCounted
## Weighted modifier draft selection without replacement.

const RARITY_WEIGHTS: Dictionary[int, int] = {
	ModifierDef.Rarity.COMMON: 60,
	ModifierDef.Rarity.RARE: 30,
	ModifierDef.Rarity.EPIC: 10,
}


## Draws up to `count` eligible modifiers from `pool`, applies MODIFY_DRAFT hooks, and returns them.
static func draw(
	pool: ModifierPool,
	owned: Dictionary[StringName, int],
	count: int,
	world: World
) -> Array[ModifierDef]:
	assert(world != null, "DraftService.draw: world must not be null")
	var picked: Array[ModifierDef] = []
	if pool != null and count > 0:
		var eligible: Array[ModifierDef] = _collect_eligible(pool, owned)
		var draw_count: int = mini(count, eligible.size())
		for _i: int in range(draw_count):
			var idx: int = _pick_weighted_index(eligible, world.rng)
			picked.append(eligible[idx])
			eligible.remove_at(idx)

	var ctx: DraftContext = DraftContext.new()
	ctx.choices = picked
	world.hooks.run(Hooks.MODIFY_DRAFT, world.context(ctx))
	return ctx.choices


static func _collect_eligible(
	pool: ModifierPool,
	owned: Dictionary[StringName, int]
) -> Array[ModifierDef]:
	var blocked: Dictionary[StringName, bool] = _blocked_by_owned_map(pool, owned)
	var eligible: Array[ModifierDef] = []
	for mod_def: ModifierDef in pool.modifiers:
		if _is_eligible(mod_def, owned, blocked):
			eligible.append(mod_def)
	return eligible


static func _blocked_by_owned_map(
	pool: ModifierPool,
	owned: Dictionary[StringName, int]
) -> Dictionary[StringName, bool]:
	var blocked: Dictionary[StringName, bool] = {}
	for mod_def: ModifierDef in pool.modifiers:
		if mod_def == null or not _is_owned(mod_def.id, owned):
			continue
		for bad_id: StringName in mod_def.incompatible_with:
			blocked[bad_id] = true
	return blocked


static func _is_eligible(
	def: ModifierDef,
	owned: Dictionary[StringName, int],
	blocked: Dictionary[StringName, bool]
) -> bool:
	if def == null:
		return false
	var stacks: int = owned[def.id] if owned.has(def.id) else 0
	if stacks >= def.max_stacks:
		return false
	if blocked.has(def.id):
		return false
	for bad_id: StringName in def.incompatible_with:
		if _is_owned(bad_id, owned):
			return false
	return true


static func _is_owned(id: StringName, owned: Dictionary[StringName, int]) -> bool:
	return owned.has(id) and owned[id] > 0


static func _pick_weighted_index(eligible: Array[ModifierDef], rng: RandomNumberGenerator) -> int:
	var total_weight: int = 0
	for def: ModifierDef in eligible:
		total_weight += _weight_for(def)
	if total_weight <= 0:
		return rng.randi_range(0, eligible.size() - 1)
	var roll: int = rng.randi_range(1, total_weight)
	var cumulative: int = 0
	for i: int in range(eligible.size()):
		cumulative += _weight_for(eligible[i])
		if roll <= cumulative:
			return i
	return eligible.size() - 1


static func _weight_for(def: ModifierDef) -> int:
	if RARITY_WEIGHTS.has(def.rarity):
		return maxi(0, RARITY_WEIGHTS[def.rarity])
	return 0
