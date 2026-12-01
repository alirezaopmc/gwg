extends TestCase


func test_excludes_maxed() -> void:
	var mod_a: ModifierDef = _make_def(&"a", ModifierDef.Rarity.COMMON, 1)
	var mod_b: ModifierDef = _make_def(&"b", ModifierDef.Rarity.COMMON, 3)
	var pool: ModifierPool = _make_pool([mod_a, mod_b])
	var world: World = TestWorlds.make(1)

	var owned_partial: Dictionary[StringName, int] = {&"a": 1, &"b": 2}
	var choices: Array[ModifierDef] = DraftService.draw(pool, owned_partial, 3, world)
	assert_eq(choices.size(), 1)
	assert_eq(choices[0].id, &"b")

	var owned_all_maxed: Dictionary[StringName, int] = {&"a": 1, &"b": 3}
	var empty_choices: Array[ModifierDef] = DraftService.draw(pool, owned_all_maxed, 3, world)
	assert_eq(empty_choices.size(), 0)


func test_excludes_incompatible_both_ways() -> void:
	var owned_mod: ModifierDef = _make_def(
		&"owned_mod",
		ModifierDef.Rarity.COMMON,
		1,
		[&"blocked_by_owned"]
	)
	var blocks_owned: ModifierDef = _make_def(
		&"blocks_owned",
		ModifierDef.Rarity.COMMON,
		1,
		[&"owned_mod"]
	)
	var blocked_by_owned: ModifierDef = _make_def(&"blocked_by_owned")
	var neutral: ModifierDef = _make_def(&"neutral")
	var pool: ModifierPool = _make_pool([owned_mod, blocks_owned, blocked_by_owned, neutral])
	var world: World = TestWorlds.make(2)
	var owned: Dictionary[StringName, int] = {&"owned_mod": 1}

	var choices: Array[ModifierDef] = DraftService.draw(pool, owned, 5, world)
	assert_eq(choices.size(), 1)
	assert_eq(choices[0].id, &"neutral")


func test_returns_fewer_when_pool_small() -> void:
	var mod_a: ModifierDef = _make_def(&"a")
	var mod_b: ModifierDef = _make_def(&"b")
	var pool: ModifierPool = _make_pool([mod_a, mod_b])
	var world: World = TestWorlds.make(3)
	var owned: Dictionary[StringName, int] = {}

	var choices: Array[ModifierDef] = DraftService.draw(pool, owned, 3, world)
	assert_eq(choices.size(), 2)


func test_no_duplicates() -> void:
	var pool: ModifierPool = _make_pool([
		_make_def(&"m1", ModifierDef.Rarity.COMMON),
		_make_def(&"m2", ModifierDef.Rarity.COMMON),
		_make_def(&"m3", ModifierDef.Rarity.RARE),
		_make_def(&"m4", ModifierDef.Rarity.RARE),
		_make_def(&"m5", ModifierDef.Rarity.EPIC),
	])
	var world: World = TestWorlds.make(4)
	var owned: Dictionary[StringName, int] = {}

	for _i: int in range(100):
		var choices: Array[ModifierDef] = DraftService.draw(pool, owned, 3, world)
		assert_eq(choices.size(), 3)
		var seen: Dictionary[StringName, bool] = {}
		for def: ModifierDef in choices:
			seen[def.id] = true
		assert_eq(seen.size(), 3)


func test_deterministic_for_seed() -> void:
	var pool: ModifierPool = _make_pool([
		_make_def(&"m1", ModifierDef.Rarity.COMMON),
		_make_def(&"m2", ModifierDef.Rarity.RARE),
		_make_def(&"m3", ModifierDef.Rarity.EPIC),
		_make_def(&"m4", ModifierDef.Rarity.COMMON),
		_make_def(&"m5", ModifierDef.Rarity.RARE),
	])
	var owned: Dictionary[StringName, int] = {}
	var world_a: World = TestWorlds.make(42)
	var world_b: World = TestWorlds.make(42)

	var choices_a: Array[ModifierDef] = DraftService.draw(pool, owned, 3, world_a)
	var choices_b: Array[ModifierDef] = DraftService.draw(pool, owned, 3, world_b)
	assert_eq(choices_a.size(), 3)
	assert_eq(choices_b.size(), 3)
	for i: int in range(choices_a.size()):
		assert_eq(choices_a[i].id, choices_b[i].id)


func test_rarity_weights_roughly_hold() -> void:
	var common_def: ModifierDef = _make_def(&"common", ModifierDef.Rarity.COMMON)
	var rare_def: ModifierDef = _make_def(&"rare", ModifierDef.Rarity.RARE)
	var epic_def: ModifierDef = _make_def(&"epic", ModifierDef.Rarity.EPIC)
	var pool: ModifierPool = _make_pool([common_def, rare_def, epic_def])
	var world: World = TestWorlds.make(99)
	var owned: Dictionary[StringName, int] = {}

	var draws: int = 3000
	var common_count: int = 0
	var rare_count: int = 0
	var epic_count: int = 0
	for _i: int in range(draws):
		var choices: Array[ModifierDef] = DraftService.draw(pool, owned, 1, world)
		assert_eq(choices.size(), 1)
		match choices[0].rarity:
			ModifierDef.Rarity.COMMON:
				common_count += 1
			ModifierDef.Rarity.RARE:
				rare_count += 1
			ModifierDef.Rarity.EPIC:
				epic_count += 1

	var common_share: float = float(common_count) / float(draws)
	var rare_share: float = float(rare_count) / float(draws)
	var epic_share: float = float(epic_count) / float(draws)
	assert_true(common_share >= 0.55 and common_share <= 0.65, "common share: %f" % common_share)
	assert_true(rare_share >= 0.25 and rare_share <= 0.35, "rare share: %f" % rare_share)
	assert_true(epic_share >= 0.06 and epic_share <= 0.14, "epic share: %f" % epic_share)


func _make_def(
	p_id: StringName,
	p_rarity: ModifierDef.Rarity = ModifierDef.Rarity.COMMON,
	p_max_stacks: int = 1,
	p_incompatible: Array[StringName] = []
) -> ModifierDef:
	var def: ModifierDef = ModifierDef.new()
	def.id = p_id
	def.rarity = p_rarity
	def.max_stacks = p_max_stacks
	def.incompatible_with = p_incompatible
	return def


func _make_pool(mods: Array[ModifierDef]) -> ModifierPool:
	var pool: ModifierPool = ModifierPool.new()
	pool.modifiers = mods
	return pool
