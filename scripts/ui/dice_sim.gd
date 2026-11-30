class_name DiceSim
extends RefCounted

const STEP := 1.0 / 120.0
const MAX_TIME := 3.5
const TRIES := 8
const ITERATIONS := 8
const HALF := 0.5
const REACH := 0.87
const GRAVITY := 42.0
const RESTITUTION := 0.35
const WALL_RESTITUTION := 0.5
const BOUNCE_FROM := 1.5
const FRICTION := 0.5
const LINEAR_DAMP := 0.3
const ANGULAR_DAMP := 1.0
const INV_MASS := 1.0
const INV_INERTIA := 6.0
const REST_SPEED := 0.12
const REST_SPIN := 0.25
const REST_TIME := 0.2
const SETTLE_TIME := 0.12
const HIT_FROM := 2.0

const ARENA := Vector2(3.0, 1.6)
const BACK_WALL := -9.0
const MIN_APART := 1.25

const FACE_NORMALS := {
	1: Vector3.UP, 6: Vector3.DOWN,
	2: Vector3.BACK, 5: Vector3.FORWARD,
	3: Vector3.RIGHT, 4: Vector3.LEFT,
}


class Body:
	var pos: Vector3
	var basis: Basis
	var vel: Vector3
	var spin: Vector3


class Contact:
	var a: Body
	var b: Body
	var normal: Vector3
	var ra: Vector3
	var rb: Vector3
	var mass_n: float
	var bounce: float
	var impact: float
	var jn := 0.0
	var jt := Vector3.ZERO


var positions: Array[PackedVector3Array] = []
var rotations: Array[Array] = []
var turns: Array[Basis] = []
var hits: PackedVector2Array = []
var duration := 0.0

var done := false

var _bodies: Array[Body] = []
var _planes: Array[Plane] = []
var _points: PackedVector3Array = []
var _faces: Array[int] = []
var _rng: RandomNumberGenerator
var _try := 0
var _time := 0.0
var _still := 0.0


static func start(faces: Array[int], rng: RandomNumberGenerator) -> DiceSim:
	var sim := DiceSim.new()
	sim._faces = faces
	sim._rng = rng
	sim._begin_try()
	return sim


static func throw(faces: Array[int], rng: RandomNumberGenerator) -> DiceSim:
	var sim := start(faces, rng)
	sim.advance(-1)
	return sim


func advance(budget_usec: int) -> bool:
	var began := Time.get_ticks_usec()
	while not done:
		if _time >= MAX_TIME or _still >= REST_TIME:
			duration = _time
			if _clean() or _try >= TRIES - 1:
				_settle()
				for i in _faces.size():
					turns.append(_turn_for(_bodies[i].basis, _faces[i]))
				done = true
				break
			_try += 1
			_begin_try()
			continue
		_step(_time)
		_time += STEP
		_record()
		var moving := false
		for body in _bodies:
			if body.vel.length() > REST_SPEED or body.spin.length() > REST_SPIN:
				moving = true
		_still = 0.0 if moving else _still + STEP
		if budget_usec >= 0 and Time.get_ticks_usec() - began >= budget_usec:
			break
	return done


func pose(index: int, time: float) -> Transform3D:
	var steps := positions[index].size()
	var at := clampf(time / STEP, 0.0, steps - 1.0)
	var i := int(at)
	var j := mini(i + 1, steps - 1)
	var t := at - i
	var position := positions[index][i].lerp(positions[index][j], t)
	var rotation: Quaternion = (rotations[index][i] as Quaternion).slerp(rotations[index][j], t)
	return Transform3D(Basis(rotation) * turns[index], position)


func _init() -> void:
	_planes = [
		Plane(Vector3.UP, 0.0),
		Plane(Vector3.RIGHT, -ARENA.x),
		Plane(Vector3.LEFT, -ARENA.x),
		Plane(Vector3.FORWARD, -ARENA.y),
		Plane(Vector3.BACK, BACK_WALL),
	]
	for x in [-HALF, HALF]:
		for y in [-HALF, HALF]:
			for z in [-HALF, HALF]:
				_points.append(Vector3(x, y, z))
	for axis in 3:
		for u in [-HALF, HALF]:
			for v in [-HALF, HALF]:
				var p := Vector3.ZERO
				p[(axis + 1) % 3] = u
				p[(axis + 2) % 3] = v
				_points.append(p)


func _begin_try() -> void:
	var count := _faces.size()
	_bodies.clear()
	positions.clear()
	rotations.clear()
	hits.clear()
	_time = 0.0
	_still = 0.0
	for i in count:
		var side := (i - (count - 1) / 2.0)
		var body := Body.new()
		body.pos = Vector3(side * _rng.randf_range(1.4, 2.6), _rng.randf_range(5.0, 6.2), _rng.randf_range(-5.0, -4.0))
		body.basis = Basis(Quaternion(Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized(),
				_rng.randf() * TAU))
		body.vel = Vector3(-side * _rng.randf_range(0.0, 2.0), _rng.randf_range(-3.0, 0.0), _rng.randf_range(7.5, 10.0))
		body.spin = Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized() * _rng.randf_range(9.0, 16.0)
		_bodies.append(body)
		positions.append(PackedVector3Array())
		rotations.append([])
	_record()


func _clean() -> bool:
	for i in _bodies.size():
		var body := _bodies[i]
		if _up_axis(body.basis).dot(body.basis.transposed() * Vector3.UP) < 0.99:
			return false
		if body.pos.z < -ARENA.y + HALF:
			return false
		for j in range(i + 1, _bodies.size()):
			if body.pos.distance_to(_bodies[j].pos) < MIN_APART:
				return false
	return true


func _settle() -> void:
	var from: Array[Transform3D] = []
	var to: Array[Transform3D] = []
	for body in _bodies:
		from.append(Transform3D(body.basis, body.pos))
		var up := body.basis * _up_axis(body.basis)
		body.basis = (Basis(Quaternion(up.normalized(), Vector3.UP)) * body.basis).orthonormalized()
		body.pos.y = HALF
		to.append(Transform3D(body.basis, body.pos))
	var steps := ceili(SETTLE_TIME / STEP)
	for s in range(1, steps + 1):
		var t := smoothstep(0.0, 1.0, s / float(steps))
		for i in _bodies.size():
			positions[i].append(from[i].origin.lerp(to[i].origin, t))
			rotations[i].append(from[i].basis.get_rotation_quaternion().slerp(to[i].basis.get_rotation_quaternion(), t))
	duration += steps * STEP


func _record() -> void:
	for i in _bodies.size():
		positions[i].append(_bodies[i].pos)
		rotations[i].append(_bodies[i].basis.get_rotation_quaternion())


func _step(time: float) -> void:
	for body in _bodies:
		body.vel.y -= GRAVITY * STEP

	var contacts: Array[Contact] = []
	for body in _bodies:
		for p in _planes.size():
			var plane := _planes[p]
			if plane.distance_to(body.pos) > REACH:
				continue
			for corner in range(8):
				var point := body.pos + body.basis * _points[corner]
				if plane.distance_to(point) < 0.002:
					contacts.append(_contact(body, null, plane.normal, point,
							WALL_RESTITUTION if p > 0 else RESTITUTION))
	for i in _bodies.size():
		for j in _bodies.size():
			if i != j and _bodies[i].pos.distance_to(_bodies[j].pos) < REACH * 2.0:
				_points_inside(_bodies[i], _bodies[j], contacts)

	var hardest := 0.0
	for contact in contacts:
		hardest = maxf(hardest, contact.impact)
	if hardest >= HIT_FROM:
		hits.append(Vector2(time, hardest))

	for pass_ in ITERATIONS:
		for contact in contacts:
			_solve(contact)

	for body in _bodies:
		body.pos += body.vel * STEP
		var speed := body.spin.length()
		if speed > 0.000001:
			body.basis = (Basis(body.spin / speed, speed * STEP) * body.basis).orthonormalized()
		body.vel *= maxf(1.0 - LINEAR_DAMP * STEP, 0.0)
		body.spin *= maxf(1.0 - ANGULAR_DAMP * STEP, 0.0)
	_push_out()


func _points_inside(a: Body, b: Body, contacts: Array[Contact]) -> void:
	var to_b := b.basis.transposed()
	for p in _points:
		var point := a.pos + a.basis * p
		var local := to_b * (point - b.pos)
		var depth := Vector3(HALF - absf(local.x), HALF - absf(local.y), HALF - absf(local.z))
		if depth.x <= 0.0 or depth.y <= 0.0 or depth.z <= 0.0:
			continue
		var axis := depth.min_axis_index()
		var normal := Vector3.ZERO
		normal[axis] = signf(local[axis])
		contacts.append(_contact(a, b, b.basis * normal, point, RESTITUTION))


func _contact(a: Body, b: Body, normal: Vector3, point: Vector3, restitution: float) -> Contact:
	var contact := Contact.new()
	contact.a = a
	contact.b = b
	contact.normal = normal
	contact.ra = point - a.pos
	contact.rb = point - b.pos if b != null else Vector3.ZERO
	contact.mass_n = _inverse_mass(contact, normal)
	var approach := _relative_velocity(contact).dot(normal)
	contact.impact = maxf(-approach, 0.0)
	contact.bounce = -restitution * approach if approach < -BOUNCE_FROM else 0.0
	return contact


func _inverse_mass(contact: Contact, direction: Vector3) -> float:
	var arm := contact.ra.cross(direction)
	var mass := INV_MASS + INV_INERTIA * arm.dot(arm)
	if contact.b != null:
		arm = contact.rb.cross(direction)
		mass += INV_MASS + INV_INERTIA * arm.dot(arm)
	return mass


func _relative_velocity(contact: Contact) -> Vector3:
	var velocity := contact.a.vel + contact.a.spin.cross(contact.ra)
	if contact.b != null:
		velocity -= contact.b.vel + contact.b.spin.cross(contact.rb)
	return velocity


func _apply(contact: Contact, impulse: Vector3) -> void:
	contact.a.vel += impulse * INV_MASS
	contact.a.spin += contact.ra.cross(impulse) * INV_INERTIA
	if contact.b != null:
		contact.b.vel -= impulse * INV_MASS
		contact.b.spin -= contact.rb.cross(impulse) * INV_INERTIA


func _solve(contact: Contact) -> void:
	var velocity := _relative_velocity(contact)
	var normal_speed := velocity.dot(contact.normal)
	var jn := maxf(contact.jn + (contact.bounce - normal_speed) / contact.mass_n, 0.0)
	_apply(contact, contact.normal * (jn - contact.jn))
	contact.jn = jn

	velocity = _relative_velocity(contact)
	var sliding := velocity - contact.normal * velocity.dot(contact.normal)
	var slide_speed := sliding.length()
	if slide_speed < 0.000001:
		return
	var direction := sliding / slide_speed
	var jt := contact.jt - direction * (slide_speed / _inverse_mass(contact, direction))
	var limit := FRICTION * contact.jn
	if jt.length() > limit:
		jt = jt.normalized() * limit if limit > 0.0 else Vector3.ZERO
	_apply(contact, jt - contact.jt)
	contact.jt = jt


func _push_out() -> void:
	for body in _bodies:
		for plane in _planes:
			if plane.distance_to(body.pos) > REACH:
				continue
			var deepest := 0.0
			for corner in range(8):
				deepest = maxf(deepest, -plane.distance_to(body.pos + body.basis * _points[corner]))
			body.pos += plane.normal * deepest
	for i in _bodies.size():
		for j in range(i + 1, _bodies.size()):
			var a := _bodies[i]
			var b := _bodies[j]
			if a.pos.distance_to(b.pos) >= REACH * 2.0:
				continue
			var push := _deepest_inside(a, b) - _deepest_inside(b, a)
			a.pos += push * 0.5
			b.pos -= push * 0.5


func _deepest_inside(a: Body, b: Body) -> Vector3:
	var to_b := b.basis.transposed()
	var best := Vector3.ZERO
	for p in _points:
		var local := to_b * (a.pos + a.basis * p - b.pos)
		var depth := Vector3(HALF - absf(local.x), HALF - absf(local.y), HALF - absf(local.z))
		if depth.x <= 0.0 or depth.y <= 0.0 or depth.z <= 0.0:
			continue
		var axis := depth.min_axis_index()
		if depth[axis] > best.length():
			var normal := Vector3.ZERO
			normal[axis] = signf(local[axis])
			best = b.basis * normal * depth[axis]
	return best


static func _up_axis(basis: Basis) -> Vector3:
	var up := basis.transposed() * Vector3.UP
	var axis := up.abs().max_axis_index()
	var result := Vector3.ZERO
	result[axis] = signf(up[axis])
	return result


static func _turn_for(basis: Basis, face: int) -> Basis:
	var up := _up_axis(basis)
	var wanted: Vector3 = FACE_NORMALS[face]
	var axes := [Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3.LEFT, Vector3.DOWN, Vector3.FORWARD]
	for x: Vector3 in axes:
		for y: Vector3 in axes:
			if absf(x.dot(y)) > 0.5:
				continue
			var turn := Basis(x, y, x.cross(y))
			if (turn * wanted).is_equal_approx(up):
				return turn
	return Basis.IDENTITY
