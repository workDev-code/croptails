extends "res://tests/lib/test_case.gd"

const FIXTURE := "res://world/tests/fixtures/test_scene_collectable.tscn"
const WOOD := &"wood"


class LimitedInventory extends Inventory:
	func add(id: StringName, amount: int = 1) -> int:
		var accepted := clampi(1 - count(id), 0, amount)
		if accepted > 0:
			super.add(id, accepted)
		return amount - accepted


func run_suite() -> void:
	suite_name = "test_collectable"
	await _placed_pickup()
	await _partially_collected_pickup()
	await _tree_drop()


func _placed_pickup() -> void:
	print("== ground pickup requires E in range and transfers once")
	var world := await fresh(FIXTURE)
	if world == null:
		return
	var player: Player = world.get_node("Player")
	var pickup: Collectable = world.get_node("PlacedWood")
	var area: Interactable = pickup.get_node("InteractableComponent")
	check("pickup uses the item icon", pickup.get_node("Sprite2D").texture, pickup.item.icon)

	tap("interact")
	await frames(2)
	check("out-of-range E does not collect", player.inventory.count(WOOD), 0)
	player.global_position = pickup.global_position
	await frames(3)
	check("walking over the item does not collect", player.inventory.count(WOOD), 0)

	# Simulate a listener attempting to collect again before the first call returns.
	var reentries := [0]
	player.inventory.changed.connect(func(_id: StringName, _total: int) -> void:
		if reentries[0] == 0:
			reentries[0] += 1
			area.interact(player)
	)
	tap("interact")
	tap("interact")
	await frames(3)
	check("inventory listener ran once", reentries[0], 1)
	check("E transfers the stack exactly once", player.inventory.count(WOOD), 2)
	check_false("fully collected pickup is removed", is_instance_valid(pickup))


func _partially_collected_pickup() -> void:
	print("== any leftover stays on the ground")
	var world := await fresh(FIXTURE)
	if world == null:
		return
	var player: Player = world.get_node("Player")
	var pickup: Collectable = world.get_node("PlacedWood")
	player.inventory = LimitedInventory.new()
	player.global_position = pickup.global_position
	await frames(3)
	tap("interact")
	tap("interact")
	await frames(3)
	check("limited inventory accepts one", player.inventory.count(WOOD), 1)
	if check_true("leftover pickup is not removed", is_instance_valid(pickup)):
		check("unaccepted wood remains on ground", pickup.amount, 1)


func _tree_drop() -> void:
	print("== tree drops wood once, and the stump does not prevent pickup")
	var world := await fresh(FIXTURE)
	if world == null:
		return
	var player: Player = world.get_node("Player")
	var tree: BaseTree = world.get_node("Tree")
	world.position = Vector2(20, 30)
	var trunk := tree.get_trunk_position()
	player.global_position = trunk + Vector2(-18, 0)
	player.facing = PlayerConstants.Facing.RIGHT
	tap("select_chopping")
	await frames(2)

	for i in 4:
		tap("use_tool")
		await frames(32)
		check("swing %d: ground drop count" % (i + 1), _drops(world).size(), 0 if i < 2 else 1)
	check("wood is not granted before pickup", player.inventory.count(WOOD), 0)
	var drops := _drops(world)
	if drops.size() != 1:
		return
	var drop := drops[0]
	check("tree spawned wood at the trunk", drop.global_position, trunk)
	player.global_position = trunk
	await frames(3)
	tap("interact")
	await frames(3)
	check("tree drop added one wood", player.inventory.count(WOOD), 1)
	check("tree drop is gone", _drops(world).size(), 0)


func _drops(world: Node) -> Array[Collectable]:
	var drops: Array[Collectable] = []
	for child in world.get_children():
		if child is Collectable and child.name != &"PlacedWood":
			drops.append(child)
	return drops
