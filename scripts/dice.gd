class_name Dice
extends RefCounted

const COUNT := 2
const SIDES := 6
const LOWEST := COUNT * 1
const HIGHEST := COUNT * SIDES


class Roll:
	extends RefCounted
	var faces: Array[int] = []
	var target := 0
	var low := true
	var hit := false

	func total() -> int:
		var sum := 0
		for face in faces:
			sum += face
		return sum

	func chance() -> float:
		return Dice.chance_at_most(target) if low else Dice.chance_at_least(target)

	func rule() -> String:
		return "%d or %s" % [target, "less" if low else "more"]


static func ways(total: int) -> int:
	if total < LOWEST or total > HIGHEST:
		return 0
	return SIDES - absi(total - (SIDES + 1))


static func chance_at_most(total: int) -> float:
	var count := 0
	for t in range(LOWEST, mini(total, HIGHEST) + 1):
		count += ways(t)
	return count / float(SIDES ** COUNT)


static func chance_at_least(total: int) -> float:
	return 1.0 - chance_at_most(total - 1)


static func at_most_for(chance: float) -> int:
	var best := LOWEST - 1
	for total in range(LOWEST, HIGHEST + 1):
		if absf(chance_at_most(total) - chance) < absf(chance_at_most(best) - chance) - 0.000001:
			best = total
	return best


static func at_least_for(chance: float) -> int:
	return LOWEST + HIGHEST - at_most_for(chance)


static func snap(chance: float) -> float:
	return chance_at_most(at_most_for(chance))


static func rule_at_most(chance: float) -> String:
	return "%d or less" % at_most_for(chance)


static func rule_at_least(chance: float) -> String:
	return "%d or more" % at_least_for(chance)


static func roll_at_most(rng: RandomNumberGenerator, chance: float) -> Roll:
	return _roll(rng, at_most_for(chance), true)


static func roll_at_least(rng: RandomNumberGenerator, chance: float) -> Roll:
	return _roll(rng, at_least_for(chance), false)


static func _roll(rng: RandomNumberGenerator, target: int, low: bool) -> Roll:
	var roll := Roll.new()
	for i in COUNT:
		roll.faces.append(rng.randi_range(1, SIDES))
	roll.target = target
	roll.low = low
	roll.hit = roll.total() <= target if low else roll.total() >= target
	return roll
