extends Node
# Hooked — when another player's bobber lands on you, in water or on land, and they reel it in,
# you get dragged back along the line like a fish and plop down in front of them.
# Jump to wriggle off the hook. Only moves your own player; everyone sees it through position sync.
#
# player.gd (decompiled) facts this relies on:
#   animation_data["state"] is synced: FISHING = 7, FISHING_CANCEL = 8, FISHING_STRUGGLE = 9
#   holding click in FISHING reels: the bobber creeps toward the caster (0.6 m/s, 2.4 sprinting)
#   and FISHING_CANCEL fires once it's within 1.5 m (or on a plain cancel / a landed catch)
#   FISHING_CANCEL runs _bobber_retract(): bobber holds 0.4 s, hops 2 m and slides home over 0.6 s
#   the caster's `bobber` node animates all of that on our screen; it hides when they're back to DEFAULT
#   _process_movement honors `gravity_disable`
# Other mods it has to share the player with:
#   FlyFishing (F3) keeps gravity_disable on and move_and_slides you itself: we restore its flag on release
#   Ragdoll (R) adds player.ragdolling + player.ragdollrigidbody and copies the body's transform onto
#   the player every frame, so while ragdolled we drag the RigidBody instead and let it tumble

const FISHING_CAST = 6
const FISHING = 7
const FISHING_CANCEL = 8
const FISHING_STRUGGLE = 9

const HOOK_RADIUS = 0.75    # horizontal distance bobber -> you that counts as "on the hook": stand on it
# Height: anywhere along your body, from under your feet (on land the bobber sinks into the ground) up to your
# head (wading, it floats around your legs). Your origin is your middle.
const HALF_HEIGHT = 1.0     # origin to feet, standing at scale 1
const RAGDOLL_HALF = 0.5    # origin to ground with the ragdoll capsule lying flat (1.0 upright)
const HOOK_BELOW = 0.9      # how far under your feet still counts
const SETTLE_TIME = 0.6     # the bobber jumps a little when the cast tween hands over; ignore that
const REEL_TRIGGER = 0.35   # metres the bobber must creep toward the caster to count as a reel
const LAND_AHEAD = 1.4      # where you land, in front of the caster
const MAX_PULL = 30.0       # seconds on the line before you slip off anyway
const FLOP = 9.0            # little upward hop when you land
const FLOP_SPIN = 6.0       # ragdolled: random tumble on landing, rad/s
# A cast that lands on ground/dock (not valid water) never reaches FISHING: it goes CAST -> CANCEL and the
# bobber sits where it landed for 0.4 s before the retract. Anyone within range during that hold is hooked.
const CANCEL_WINDOW = 0.45
const LOG_RANGE = 15.0      # log casts/reels whose bobber comes this close, to user://hooked.log
const LOG_PATH = "user://hooked.log"
const LOG_MAX_BYTES = 1048576  # ~1 MB cap: once the log passes this, wipe it and start fresh

var watch = {}              # caster -> {state, settle, rest (bobber->caster distance), near, cancel_t}
var caster = null
var start_offset = Vector3()
var start_dist = 1.0
var pull_t = 0.0
var had_gravity_disable = false  # FlyFishing's flight flag, to hand back untouched

func _ready():
	process_priority = 100  # after the player's own movement, so our position wins
	_log("ready")

func _log(text):
	print("[Hooked] ", text)
	var f = File.new()
	if f.open(LOG_PATH, File.READ_WRITE if f.file_exists(LOG_PATH) else File.WRITE) == OK:
		if f.get_len() > LOG_MAX_BYTES:
			f.close()  # reopening in WRITE truncates to empty, so the log can't grow forever
			if f.open(LOG_PATH, File.WRITE) != OK:
				return
		f.seek_end()
		f.store_line(Time.get_datetime_string_from_system() + " " + text)
		f.close()

func _name(a):
	return str(Network._get_username_from_id(a.owner_id))

func _local_player():
	for n in get_tree().get_nodes_in_group("controlled_player"):
		if is_instance_valid(n) and not n.is_queued_for_deletion():
			return n
	return null

func _flat(v):
	return Vector2(v.x, v.z).length()

func _on_bobber(b, my_pos, half):
	var up = b.y - my_pos.y
	return _flat(b - my_pos) <= HOOK_RADIUS and up >= -half - HOOK_BELOW and up <= half

# Your origin's height off the ground: follows your size (sodas, size mods), or how far a ragdoll has tipped over.
func _half_height(me):
	var rb = _ragdoll(me)
	if rb == null:
		return HALF_HEIGHT * abs(me.scale.y)
	return lerp(RAGDOLL_HALF, HALF_HEIGHT, abs(rb.global_transform.basis.y.y))

# The Ragdoll mod's RigidBody while you're ragdolled, else null.
func _ragdoll(me):
	var rb = me.get("ragdollrigidbody")
	if me.get("ragdolling") and rb != null and is_instance_valid(rb):
		return rb
	return null

# Where you actually are: the ragdoll body when there is one.
func _pos(me):
	var rb = _ragdoll(me)
	return rb.global_transform.origin if rb != null else me.global_transform.origin

func _move_to(me, pos, vel):
	var rb = _ragdoll(me)
	if rb != null:
		rb.sleeping = false
		rb.global_transform.origin = pos
		rb.linear_velocity = vel
	me.global_transform.origin = pos

func _physics_process(delta):
	var me = _local_player()
	if me == null:
		watch.clear()
		caster = null
		return
	if caster != null:
		_pull(me, delta)
		return
	var my_pos = _pos(me)
	var half = _half_height(me)
	for a in get_tree().get_nodes_in_group("player"):
		if not is_instance_valid(a) or a == me or a.get("NPC_body") or not a.get("animation_data"):
			continue
		var st = int(a.animation_data.get("state", 0))
		var bob = a.get("bobber")
		var w = watch.get(a, {"state": 0, "settle": 0.0, "rest": 0.0, "near": false, "cancel_t": 0.0})
		var out = bob != null and bob.visible and a.visible
		if out and st != w["state"]:
			var bp = bob.global_transform.origin
			if _flat(bp - my_pos) <= LOG_RANGE:
				_log("%s state %d->%d bobber %.1fm from you (%.1fm up), %.1fm from them, armed=%s" % [_name(a), w["state"], st,
					_flat(bp - my_pos), bp.y - my_pos.y, _flat(bp - a.global_transform.origin), w["near"]])
		if out and st == FISHING_CANCEL:
			if w["state"] != FISHING_CANCEL:
				# the land-cast window only opens straight out of a cast; a reel-in (FISHING -> CANCEL) goes by
				# "near", so someone standing where a reel ends (at the caster's feet) isn't grabbed
				w["cancel_t"] = 0.0 if w["state"] == FISHING_CAST else CANCEL_WINDOW + 1.0
				if w["near"]:
					_hook(me, a)
					return
			w["cancel_t"] += delta
			if w["cancel_t"] <= CANCEL_WINDOW and _on_bobber(bob.global_transform.origin, my_pos, half):
				_hook(me, a)
				return
		if out and (st == FISHING or st == FISHING_STRUGGLE):
			var b = bob.global_transform.origin
			var d = _flat(b - a.global_transform.origin)
			if w["state"] != FISHING and w["state"] != FISHING_STRUGGLE:
				w = {"state": st, "settle": 0.0, "rest": d, "near": false, "cancel_t": 0.0}
			w["settle"] += delta
			if w["settle"] < SETTLE_TIME or d > w["rest"]:
				w["rest"] = d  # still settling, or they let line out: that's the new resting spot
			if w["near"] and d < w["rest"] - REEL_TRIGGER:
				_hook(me, a)
				return
			# "near" only updates while the bobber sits at rest, so reeling it away keeps you hooked
			if w["settle"] >= SETTLE_TIME and d >= w["rest"] - 0.05:
				w["near"] = _on_bobber(b, my_pos, half)
		elif st != FISHING_CANCEL:
			w["near"] = false
		w["state"] = st
		watch[a] = w
	for a in watch.keys():
		if not is_instance_valid(a):
			watch.erase(a)

func _hook(me, a):
	watch.clear()
	caster = a
	pull_t = 0.0
	had_gravity_disable = me.gravity_disable
	var b = a.bobber.global_transform.origin
	start_offset = _pos(me) - b
	start_dist = max(_flat(b - a.global_transform.origin), 0.5)
	PlayerData._send_notification("Hooked by " + _name(a) + "! (jump to wriggle free)")
	_log("HOOKED by %s, bobber %.1fm from you, %.1fm out, ragdoll=%s" % [_name(a), _flat(start_offset), start_dist, _ragdoll(me) != null])

func _pull(me, delta):
	pull_t += delta
	var a = caster
	if Input.is_action_just_pressed("move_jump"):
		_release(me, 0.0)
		PlayerData._send_notification("Wriggled free")
		return
	var st = int(a.animation_data.get("state", 0)) if is_instance_valid(a) else 0
	if not is_instance_valid(a) or pull_t > MAX_PULL or not a.bobber.visible \
			or not (st == FISHING or st == FISHING_CANCEL or st == FISHING_STRUGGLE):
		_land(me)
		return
	var home = a.global_transform.origin
	var b = a.bobber.global_transform.origin
	# 0 while the bobber is still out where you were, 1 once it's back at the rod
	var k = clamp(1.0 - _flat(b - home) / start_dist, 0.0, 1.0)
	var ahead = -a.global_transform.basis.z.normalized() * LAND_AHEAD
	var target = b + start_offset * (1.0 - k) + ahead * k
	me.gravity_disable = true
	me.gravity_vec = Vector3.ZERO
	me.velocity = Vector3.ZERO
	me.dive_vec = Vector3.ZERO
	me.diving = false
	var from = _pos(me)
	var to = from.linear_interpolate(target, 0.5)
	_move_to(me, to, (to - from) / max(delta, 0.001))  # a ragdoll keeps that speed if it slips off
	var face = home - to
	if _ragdoll(me) == null and _flat(face) > 0.1:
		me.rotation.y = atan2(-face.x, -face.z)  # nose toward the rod, like a fish on the line

func _land(me):
	var rb = _ragdoll(me)
	if is_instance_valid(caster):
		var home = caster.global_transform.origin
		# standing: raise you by however much bigger you are than them, so your feet don't land in the floor
		var lift = 0.3 + (max(abs(me.scale.y) - abs(caster.scale.y), 0.0) if rb == null else 0.0)
		_move_to(me, home - caster.global_transform.basis.z.normalized() * LAND_AHEAD + Vector3(0, lift, 0), Vector3(0, FLOP * 0.5, 0))
	if rb != null:  # flop around on the dock
		rb.angular_velocity = Vector3(rand_range(-1, 1), rand_range(-1, 1), rand_range(-1, 1)).normalized() * FLOP_SPIN
	_release(me, FLOP)
	if me.has_method("_sync_sfx"):
		me._sync_sfx("splash")

func _release(me, hop):
	caster = null
	me.gravity_disable = had_gravity_disable  # still flying if you were
	if had_gravity_disable:
		hop = 0.0
	me.gravity_vec = Vector3(0, hop, 0)
	me.ignore_snap = 10 if hop > 0.0 else 0
