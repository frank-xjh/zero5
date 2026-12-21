extends SceneTree

# ART02: Verify character transparent edges, background-key removal, outline
# preservation, and unclipped OAM bounds on light and dark backgrounds for
# Repair Factory actors (FactoryGuard, FactoryHellbat, Blue 2D Door, and Zero).
const Factory := preload("res://scripts/runtime/factory_map.gd")
const Frames := preload("res://scripts/runtime/factory_frames.gd")
const Guard := preload("res://scripts/factory_guard.gd")
const HellbatFrames := preload("res://scripts/runtime/hellbat_frames.gd")
const DoorFrames := preload("res://scripts/runtime/factory_door_frames.gd")
const ClassicLibrary := preload("res://scripts/rmz_classic_enemy_library.gd")
const ZeroLibrary := preload("res://scripts/rmz_zero_motion_library.gd")

const PREBAKED_GUARD_DIR := "res://assets_local/rmz3_classic_enemies/pantheon_hunter/frames/"
const ZERO_FRAMES_DIR := "res://assets_local/zero_mmz3/frames/"
const LIGHT_BG := Color8(240, 244, 248, 255)
const DARK_BG := Color8(16, 20, 28, 255)
const TEAL_KEY_RGBA := 0x4a9494ff
const DOOR_GREEN_KEY_RGBA := 0x4aa473ff
const BLACK_RGBA := 0x000000ff

# Valid dark/colored outline colors in pantheon_hunter/sheet.png PLTE[1..15].
const GUARD_DARK_OUTLINE_RGBAS := [
	0x4a5a39ff, # idx 14: dark olive outer edge
	0x004aacff, # idx 8:  dark cobalt armor edge
	0x181818ff, # idx 15: dark charcoal visor / charred cut
	0x5a836aff, # idx 13: shadow green
	0x9c2029ff, # idx 4:  dark crimson visor/trim
]
const GUARD_VISOR_RGBA := 0x181818ff

const EXPECTED_GUARD_OPAQUE := [589, 519, 537, 548, 547, 518, 256, 370, 79, 49, 34, 496, 551, 486, 523]
const EXPECTED_GUARD_PRE_BLACK := [371, 377, 359, 412, 413, 239, 128, 221, 49, 15, 30, 426, 534, 372, 500]
const EXPECTED_GUARD_RESTORED := [0, 0, 0, 0, 0, 0, 0, 12, 0, 0, 0, 80, 43, 43, 45]
const EXPECTED_GUARD_DARK_EDGE := [136, 118, 113, 129, 119, 106, 52, 84, 15, 11, 12, 85, 120, 94, 104]
const EXPECTED_GUARD_VISOR18 := [9, 9, 9, 9, 8, 14, 13, 13, 10, 0, 0, 9, 9, 9, 9]

const ZERO_SAMPLE_FRAMES := [
	"idle_00.png", "idle_01.png", "idle_02.png", "idle_03.png",
	"run_00.png", "run_02.png", "run_05.png", "run_08.png",
	"dash_00.png", "dash_01.png", "dash_02.png",
	"jump_00.png", "jump_04.png", "jump_08.png",
	"wall_00.png", "wall_02.png", "hurt_00.png", "hurt_02.png",
	"buster_idle_00.png", "buster_idle_04.png", "saber_1_00.png", "saber_1_02.png",
]

var checks := 0
var failures := 0
var trace := 0
var restored_guard_px := 0
var restored_hellbat_px := 0
var hellbat_checked := 0
var door_checked := 0
var zero_checked := 0
var _hellbat_old_frames: Array[Texture2D] = []


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, detail: String) -> void:
	checks += 1
	if ok:
		return
	failures += 1
	push_error("ART02 FAIL %s" % detail)


func _mix(value: int) -> void:
	trace = (trace * 131 + (value & 0x7fffffff)) % 1000000007


func _u32be(bytes: PackedByteArray, off: int) -> int:
	return (int(bytes[off]) << 24) | (int(bytes[off + 1]) << 16) | (int(bytes[off + 2]) << 8) | int(bytes[off + 3])


func _parse_png_plte(path: String) -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() < 33:
		return {}
	var pos := 8
	var out := {"bit_depth": -1, "color_type": -1, "plte": PackedInt64Array()}
	while pos + 12 <= bytes.size():
		var length := _u32be(bytes, pos)
		var ctype := bytes.slice(pos + 4, pos + 8).get_string_from_ascii()
		var data_start := pos + 8
		if data_start + length + 4 > bytes.size():
			break
		if ctype == "IHDR" and length >= 10:
			out["bit_depth"] = int(bytes[data_start + 8])
			out["color_type"] = int(bytes[data_start + 9])
		elif ctype == "PLTE":
			var pal := PackedInt64Array()
			for i in range(0, length, 3):
				var rgba := (int(bytes[data_start + i]) << 24) \
					| (int(bytes[data_start + i + 1]) << 16) \
					| (int(bytes[data_start + i + 2]) << 8) | 0xff
				pal.append(rgba)
			out["plte"] = pal
		pos = data_start + length + 4
	return out


func _verify_indexed_key(path: String, expected_key_rgba: int) -> PackedInt64Array:
	var info := _parse_png_plte(path)
	var pal: PackedInt64Array = info.get("plte", PackedInt64Array())
	_check(int(info.get("color_type", -1)) == 3 and int(info.get("bit_depth", -1)) == 4 and pal.size() == 16,
		"%s must be 4-bit indexed PNG with 16 PLTE entries" % path)
	if pal.size() < 16:
		return pal
	_check(pal[0] == expected_key_rgba, "%s PLTE[0] expected 0x%08x got 0x%08x" % [path, expected_key_rgba, pal[0]])
	var dups := 0
	for i in range(1, pal.size()):
		if pal[i] == expected_key_rgba:
			dups += 1
	_check(dups == 0, "%s has %d non-zero PLTE entries colliding with transparent key" % [path, dups])
	return pal


func _composite(sprite: Image, bg: Color) -> Image:
	var canvas := Image.create(sprite.get_width(), sprite.get_height(), false, Image.FORMAT_RGBA8)
	canvas.fill(bg)
	canvas.blend_rect(sprite, Rect2i(Vector2i.ZERO, sprite.get_size()), Vector2i.ZERO)
	return canvas


func _scan_edge_metrics(img: Image, forbidden_rgba: int, allowed_palette: PackedInt64Array) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var light := _composite(img, LIGHT_BG)
	var dark := _composite(img, DARK_BG)
	var light_rgba := LIGHT_BG.to_rgba32()
	var dark_rgba := DARK_BG.to_rgba32()
	var opaque := 0
	var semi := 0
	var forbidden := 0
	var border_opaque := 0
	var composite_halo := 0
	var palette_unknown := 0
	var pixel_hash := 0
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			var rgba := c.to_rgba32()
			var lc := light.get_pixel(x, y).to_rgba32()
			var dc := dark.get_pixel(x, y).to_rgba32()
			if c.a8 == 0:
				if lc != light_rgba or dc != dark_rgba:
					composite_halo += 1
			elif c.a8 == 255:
				opaque += 1
				if x == 0 or y == 0 or x == w - 1 or y == h - 1:
					border_opaque += 1
				if rgba == forbidden_rgba:
					forbidden += 1
				if lc != rgba or dc != rgba:
					composite_halo += 1
				if not allowed_palette.is_empty() and not allowed_palette.has(rgba):
					palette_unknown += 1
				pixel_hash = (pixel_hash * 31 + ((x + 1) * 73 + (y + 1) * 19 + (rgba & 0xffffff))) % 1000000007
			else:
				semi += 1
				# Any semi-transparent pixel blends differently onto light vs dark backgrounds.
				if lc != dc and lc != light_rgba and dc != dark_rgba:
					composite_halo += 1
	return {
		"opaque": opaque,
		"semi": semi,
		"forbidden": forbidden,
		"border_opaque": border_opaque,
		"composite_halo": composite_halo,
		"palette_unknown": palette_unknown,
		"hash": pixel_hash,
	}


func _count_guard_outlines(img: Image) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var dark_edge := 0
	var visor18 := 0
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a8 != 255:
				continue
			var rgba := c.to_rgba32()
			if rgba == GUARD_VISOR_RGBA:
				visor18 += 1
			var on_edge := false
			for dir in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var nx: int = x + dir.x
				var ny: int = y + dir.y
				if nx < 0 or ny < 0 or nx >= w or ny >= h or img.get_pixel(nx, ny).a8 == 0:
					on_edge = true
					break
			if on_edge and GUARD_DARK_OUTLINE_RGBAS.has(rgba):
				dark_edge += 1
	return {"dark_edge": dark_edge, "visor18": visor18}


func _test_guard() -> void:
	var pal := _verify_indexed_key(Guard.SOURCES[1], BLACK_RGBA)
	var valid_pal := pal.slice(1)
	_check(Guard.load_frames(), "Guard.load_frames() failed")
	_check(Guard._frames.size() == 15, "Guard._frames expected 15 got %d" % Guard._frames.size())
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(Guard.SOURCES[0]))
	_check(meta is Dictionary and meta.data.size() == 15, "Guard metasprite.json invalid")

	var guard_oam_clipped := 0
	var total_cleared_bg := 0
	for fidx in Guard._frames.size():
		var rec: Dictionary = meta.data[fidx]
		for part: Dictionary in rec.subsprites:
			var ox := Guard.PIVOT.x + int(part.x)
			var oy := Guard.PIVOT.y + int(part.y)
			if ox < 0 or oy < 0 or ox + int(part.size[0]) > Guard.CANVAS.x or oy + int(part.size[1]) > Guard.CANVAS.y:
				guard_oam_clipped += 1
		var img := Guard._frames[fidx].get_image()
		_check(img.get_size() == Guard.CANVAS, "Guard f%02d wrong size %s" % [fidx, img.get_size()])
		var m := _scan_edge_metrics(img, BLACK_RGBA, valid_pal)
		var out := _count_guard_outlines(img)
		_check(m.forbidden == 0, "Guard f%02d has %d opaque black pixels" % [fidx, m.forbidden])
		_check(m.semi == 0 and m.composite_halo == 0,
			"Guard f%02d has semi=%d halo=%d on light/dark composite" % [fidx, m.semi, m.composite_halo])
		_check(m.border_opaque == 0, "Guard f%02d touches canvas edge (%d px)" % [fidx, m.border_opaque])
		_check(m.palette_unknown == 0, "Guard f%02d has %d non-palette pixels" % [fidx, m.palette_unknown])
		_check(m.opaque == EXPECTED_GUARD_OPAQUE[fidx],
			"Guard f%02d opaque expected %d got %d" % [fidx, EXPECTED_GUARD_OPAQUE[fidx], m.opaque])
		_check(out.dark_edge == EXPECTED_GUARD_DARK_EDGE[fidx],
			"Guard f%02d dark outline expected %d got %d" % [fidx, EXPECTED_GUARD_DARK_EDGE[fidx], out.dark_edge])
		_check(out.visor18 == EXPECTED_GUARD_VISOR18[fidx],
			"Guard f%02d #181818 pixel count expected %d got %d" % [fidx, EXPECTED_GUARD_VISOR18[fidx], out.visor18])

		# Compare against pre-baked frame to verify black matte vanished & OAM-overlap torso restored.
		var pre := Image.new()
		_check(pre.load_png_from_buffer(FileAccess.get_file_as_bytes(PREBAKED_GUARD_DIR + "frame_%03d.png" % fidx)) == OK,
			"Prebaked guard f%02d load failed" % fidx)
		pre.convert(Image.FORMAT_RGBA8)
		var pre_blk := 0
		var cleared_bg := 0
		var restored := 0
		for y in Guard.CANVAS.y:
			for x in Guard.CANVAS.x:
				var pc := pre.get_pixel(x, y)
				if pc.a8 == 255 and pc.to_rgba32() == BLACK_RGBA:
					pre_blk += 1
					var cc := img.get_pixel(x, y)
					if cc.a8 == 0:
						cleared_bg += 1
					elif cc.a8 == 255 and cc.to_rgba32() != BLACK_RGBA:
						restored += 1
		_check(pre_blk == EXPECTED_GUARD_PRE_BLACK[fidx],
			"Guard f%02d prebaked black expected %d got %d" % [fidx, EXPECTED_GUARD_PRE_BLACK[fidx], pre_blk])
		_check(restored == EXPECTED_GUARD_RESTORED[fidx],
			"Guard f%02d restored overlap body expected %d got %d" % [fidx, EXPECTED_GUARD_RESTORED[fidx], restored])
		_check(cleared_bg == pre_blk - restored,
			"Guard f%02d cleared bg mismatch %d vs %d" % [fidx, cleared_bg, pre_blk - restored])
		total_cleared_bg += cleared_bg
		restored_guard_px += restored
		_mix(m.hash)
	_check(guard_oam_clipped == 0, "Guard has %d OAM subsprites extending outside canvas" % guard_oam_clipped)
	_check(total_cleared_bg == 4223 and restored_guard_px == 223,
		"Guard totals expected cleared=4223 restored=223 got %d/%d" % [total_cleared_bg, restored_guard_px])

	# Verify live FactoryGuard runtime pose switching, shared-cache isolation, and reload safety.
	var guard := Guard.new()
	root.add_child(guard)
	await process_frame
	var cached_walk := ClassicLibrary.load_motion(&"pantheon_hunter", 9)
	var cached_idle := ClassicLibrary.load_motion(&"pantheon_hunter", 0)
	_check(guard.current_submotion == 9 and guard._motion != cached_walk, "Guard patrol must not mutate shared cache")
	_check(cached_walk.frames != Guard._frames and cached_walk.texture_at_tick(0) != Guard._frames[11],
		"Shared classic library walk frames were mutated")
	_check(guard._motion.tick_track == cached_walk.tick_track, "Guard patrol timing changed")
	var walk_motion_first := guard._motion
	for tick in [0, 9, 19, 28]:
		var tex := guard._motion.texture_at_tick(tick)
		_check(Guard._frames.has(tex), "Guard patrol tick %d not using keyed frame" % tick)
	guard._set_motion(0)
	_check(guard._motion != cached_idle and cached_idle.frames != Guard._frames
		and guard._motion.texture_at_tick(0) == Guard._frames[0],
		"Guard fire/idle pose must use keyed frame 0 without mutating shared cache")
	guard._set_motion(9)
	_check(guard._motion == walk_motion_first, "Guard patrol motion should reuse cached patched copy")
	# Clearing ClassicLibrary cache must refresh FactoryGuard's patched entry cleanly on next switch.
	ClassicLibrary.clear_cache()
	guard._set_motion(0)
	guard._set_motion(9)
	var reloaded_walk := ClassicLibrary.load_motion(&"pantheon_hunter", 9)
	_check(guard._motion != reloaded_walk and reloaded_walk.frames != Guard._frames
		and guard._motion.texture_at_tick(0) == Guard._frames[11],
		"Guard motion cache failed to stay isolated after ClassicLibrary.clear_cache()")
	guard.queue_free()
	await process_frame


func _test_hellbat() -> void:
	var palettes: Array[PackedInt64Array] = []
	for i in 19:
		var pal := _verify_indexed_key(HellbatFrames.ROOT + "sheet/%d.png" % i, BLACK_RGBA)
		palettes.append(pal.slice(1))

	var art := HellbatFrames.new()
	_check(art.read(), "HellbatFrames.read() failed")
	var art2 := HellbatFrames.new()
	_check(art2.read() and art2.frames == art.frames, "HellbatFrames static cache reuse failed")
	# Both the initial load and a cache hit must own their nested animation data.
	var expected := art.sequences.duplicate(true)
	var idle := art.pose(0, 0)
	art.sequences[0][0].frameIdx = 19
	art2.sequences[1].clear()
	_check(art2.pose(0, 0) == idle and art2.sequences[0] == expected[0],
		"HellbatFrames shared an animation command across instances")
	_check(art.sequences[1] == expected[1], "HellbatFrames shared a track across instances")
	art2.frames.clear()
	var art3 := HellbatFrames.new()
	_check(art3.read() and art3.frames.size() == 46 and art3.sequences.size() == 21,
		"HellbatFrames static cache isolation failed")
	_check(art3.sequences == expected and art3.pose(0, 0) == idle,
		"HellbatFrames edits changed the cached animation data")

	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(HellbatFrames.ROOT + "metasprite.json"))
	_check(meta is Dictionary and meta.data.size() == 46, "Hellbat metasprite.json invalid")

	var oam_clipped := 0
	for fidx in art.frames.size():
		var rec: Dictionary = meta.data[fidx]
		var sidx := int(rec.sheetIdx)
		for part: Dictionary in rec.subsprites:
			var ox := HellbatFrames.PIVOT.x + int(part.x)
			var oy := HellbatFrames.PIVOT.y + int(part.y)
			if ox < 0 or oy < 0 or ox + int(part.size[0]) > HellbatFrames.CANVAS.x or oy + int(part.size[1]) > HellbatFrames.CANVAS.y:
				oam_clipped += 1
		var img := art.frames[fidx].get_image()
		_check(img.get_size() == HellbatFrames.CANVAS, "Hellbat f%02d wrong size %s" % [fidx, img.get_size()])
		var m := _scan_edge_metrics(img, BLACK_RGBA, palettes[sidx])
		_check(m.opaque > 0, "Hellbat f%02d unexpectedly empty" % fidx)
		_check(m.forbidden == 0, "Hellbat f%02d has %d opaque black pixels" % [fidx, m.forbidden])
		_check(m.semi == 0 and m.composite_halo == 0,
			"Hellbat f%02d has semi=%d halo=%d on light/dark composite" % [fidx, m.semi, m.composite_halo])
		_check(m.border_opaque == 0, "Hellbat f%02d touches canvas edge (%d px)" % [fidx, m.border_opaque])
		_check(m.palette_unknown == 0, "Hellbat f%02d has %d non-palette pixels" % [fidx, m.palette_unknown])
		hellbat_checked += 1
		_mix(m.hash)
	_check(oam_clipped == 0, "Hellbat has %d OAM subsprites extending outside canvas" % oam_clipped)

	# Measure exact wing/wingtip pixels recovered vs the old 112x88 pivot (56,80) canvas.
	var old_pivot := Vector2i(56, 80)
	var old_canvas := Vector2i(112, 88)
	var expected_clip := {19: 156, 20: 139, 42: 4}
	for fidx in expected_clip.keys():
		var img := art.frames[fidx].get_image()
		var recovered := 0
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).a8 == 255:
					var ox: int = old_pivot.x + (x - HellbatFrames.PIVOT.x)
					var oy: int = old_pivot.y + (y - HellbatFrames.PIVOT.y)
					if ox < 0 or oy < 0 or ox >= old_canvas.x or oy >= old_canvas.y:
						recovered += 1
		_check(recovered == int(expected_clip[fidx]),
			"Hellbat f%02d recovered wing pixels expected %d got %d" % [fidx, expected_clip[fidx], recovered])
		restored_hellbat_px += recovered
	_check(restored_hellbat_px == 299, "Hellbat total recovered wing pixels expected 299 got %d" % restored_hellbat_px)

	# Build old-canvas frames once and verify all 43 unclipped frames keep identical pivot-relative pixels.
	var sheets: Array = []
	for i in 19:
		sheets.append(Frames.read_keyed(HellbatFrames.ROOT + "sheet/%d.png" % i, Color.BLACK))
	_hellbat_old_frames.clear()
	_check(Frames.compose(meta.data, sheets, old_canvas, old_pivot, _hellbat_old_frames), "Old Hellbat reference compose failed")
	var unclipped_diffs := 0
	var shift := HellbatFrames.PIVOT - old_pivot
	for fidx in art.frames.size():
		if expected_clip.has(fidx):
			continue
		var new_img := art.frames[fidx].get_image()
		var old_img := _hellbat_old_frames[fidx].get_image()
		for y in old_canvas.y:
			for x in old_canvas.x:
				if old_img.get_pixel(x, y).to_rgba32() != new_img.get_pixel(x + shift.x, y + shift.y).to_rgba32():
					unclipped_diffs += 1
	_check(unclipped_diffs == 0, "Hellbat 43 unclipped frames shifted relative to pivot (%d diffs)" % unclipped_diffs)


func _test_door_and_zero() -> void:
	var door_pal := _verify_indexed_key(DoorFrames.SOURCES[2], DOOR_GREEN_KEY_RGBA)
	var door_meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(DoorFrames.SOURCES[0]))
	_check(door_meta is Dictionary and door_meta.data.size() == 17, "Door metasprite.json invalid")
	var door_oam_clipped := 0
	for rec: Dictionary in door_meta.data.slice(0, 16):
		for part: Dictionary in rec.subsprites:
			var ox := DoorFrames.PIVOT.x + int(part.x)
			var oy := DoorFrames.PIVOT.y + int(part.y)
			var w := int(part.size[0])
			var h := int(part.size[1])
			if ox < 0 or oy < 0 or ox + w > DoorFrames.SIZE.x or oy + h > DoorFrames.SIZE.y:
				door_oam_clipped += 1
			if not (int(part.tileNum) in [8, 24]):
				var mx := DoorFrames.PIVOT.x + (-int(part.x) - w)
				if mx < 0 or mx + w > DoorFrames.SIZE.x:
					door_oam_clipped += 1
	_check(door_oam_clipped == 0, "Door has %d OAM subsprites extending outside 42x96" % door_oam_clipped)

	var door := DoorFrames.new()
	_check(door.read() and door.frames.size() == 16, "DoorFrames.read() failed")
	for fidx in door.frames.size():
		var img := door.frames[fidx].get_image()
		var m := _scan_edge_metrics(img, DOOR_GREEN_KEY_RGBA, door_pal.slice(1))
		var m_blk := _scan_edge_metrics(img, BLACK_RGBA, PackedInt64Array())
		_check(m.opaque > 0 and m.forbidden == 0 and m_blk.forbidden == 0 and m.semi == 0 and m.composite_halo == 0,
			"Door f%02d matte/semi/black/halo failure" % fidx)
		_check(m.palette_unknown == 0, "Door f%02d non-palette pixel failure" % fidx)
		door_checked += 1
		_mix(m.hash)

	# Check Repair Factory Zero poses (TSR + OAM + ROM ladder motions 7 and 29).
	var empty_pal := PackedInt64Array()
	for name in ZERO_SAMPLE_FRAMES:
		var img := Image.new()
		_check(img.load_png_from_buffer(FileAccess.get_file_as_bytes(ZERO_FRAMES_DIR + name)) == OK,
			"Zero frame %s load failed" % name)
		img.convert(Image.FORMAT_RGBA8)
		var m := _scan_edge_metrics(img, BLACK_RGBA, empty_pal)
		var m_teal := _scan_edge_metrics(img, TEAL_KEY_RGBA, empty_pal)
		var corners_clear := img.get_pixel(0, 0).a8 == 0 \
			and img.get_pixel(img.get_width() - 1, 0).a8 == 0 \
			and img.get_pixel(0, img.get_height() - 1).a8 == 0 \
			and img.get_pixel(img.get_width() - 1, img.get_height() - 1).a8 == 0
		_check(m.opaque > 0 and m.forbidden == 0 and m_teal.forbidden == 0 and m.semi == 0 and m.composite_halo == 0 and corners_clear,
			"Zero %s edge/matte/halo/corner failure" % name)
		zero_checked += 1
		_mix(m.hash)

	var seen_zero_motions: Dictionary = {}
	for pair in [[7, 0], [7, 1], [7, 2], [29, 0], [29, 1]]:
		var motion_id := int(pair[0])
		var motion := ZeroLibrary.load_motion(motion_id, int(pair[1]))
		_check(motion != null and not motion.frames.is_empty(), "Zero ladder motion %s missing" % [pair])
		if motion == null or seen_zero_motions.has(motion_id):
			continue
		seen_zero_motions[motion_id] = true
		for tex: Texture2D in motion.frames:
			var img := tex.get_image()
			img.convert(Image.FORMAT_RGBA8)
			var m := _scan_edge_metrics(img, BLACK_RGBA, empty_pal)
			var m_teal := _scan_edge_metrics(img, TEAL_KEY_RGBA, empty_pal)
			_check(m.opaque > 0 and m.forbidden == 0 and m_teal.forbidden == 0 and m.semi == 0
				and m.composite_halo == 0 and m.border_opaque == 0,
				"Zero ladder motion %d frame edge/halo failure" % motion_id)
			zero_checked += 1
			_mix(m.hash)


func _test_counterexamples() -> void:
	var detected: Array[String] = []

	# 1. Pre-baked guard frame retains solid opaque black OAM matte boxes on bright background.
	var pre0 := Image.new()
	pre0.load_png_from_buffer(FileAccess.get_file_as_bytes(PREBAKED_GUARD_DIR + "frame_000.png"))
	pre0.convert(Image.FORMAT_RGBA8)
	var pre0_m := _scan_edge_metrics(pre0, BLACK_RGBA, PackedInt64Array())
	if int(pre0_m.forbidden) == 371:
		detected.append("prebaked_guard_black")
	_check(int(pre0_m.forbidden) == 371, "Counterexample prebaked_guard_black expected 371 got %d" % pre0_m.forbidden)

	# 2. Old post-flatten black-key shader punches 80 torso holes in walk frame 11.
	var pre11 := Image.new()
	pre11.load_png_from_buffer(FileAccess.get_file_as_bytes(PREBAKED_GUARD_DIR + "frame_011.png"))
	pre11.convert(Image.FORMAT_RGBA8)
	for y in pre11.get_height():
		for x in pre11.get_width():
			if pre11.get_pixel(x, y).to_rgba32() == BLACK_RGBA:
				pre11.set_pixel(x, y, Color.TRANSPARENT)
	var pre11_m := _scan_edge_metrics(pre11, BLACK_RGBA, PackedInt64Array())
	var lost_torso: int = int(EXPECTED_GUARD_OPAQUE[11]) - int(pre11_m.opaque)
	if lost_torso == 80:
		detected.append("post_flatten_guard_holes")
	_check(lost_torso == 80, "Counterexample post_flatten_guard_holes expected 80 got %d" % lost_torso)

	# 3. Over-aggressive dark key strips valid #4a5a39 outer outline on guard frame 0.
	var stripped := Guard._frames[0].get_image().duplicate() as Image
	for y in stripped.get_height():
		for x in stripped.get_width():
			if stripped.get_pixel(x, y).to_rgba32() == 0x4a5a39ff:
				stripped.set_pixel(x, y, Color.TRANSPARENT)
	var stripped_out := _count_guard_outlines(stripped)
	if int(stripped_out.dark_edge) < int(EXPECTED_GUARD_DARK_EDGE[0]):
		detected.append("outline_eaten")
	_check(int(stripped_out.dark_edge) < int(EXPECTED_GUARD_DARK_EDGE[0]), "Counterexample outline_eaten not detected")

	# 4. Old Hellbat 112x88 pivot (56,80) clips 299 pixels across frames 19, 20, and 42.
	var art := HellbatFrames.new()
	art.read()
	var lost_wings := 0
	for fidx in [19, 20, 42]:
		var new_m := _scan_edge_metrics(art.frames[fidx].get_image(), BLACK_RGBA, PackedInt64Array())
		var old_m := _scan_edge_metrics(_hellbat_old_frames[fidx].get_image(), BLACK_RGBA, PackedInt64Array())
		lost_wings += int(new_m.opaque) - int(old_m.opaque)
	if lost_wings == 299:
		detected.append("hellbat_old_clip")
	_check(lost_wings == 299, "Counterexample hellbat_old_clip expected 299 got %d" % lost_wings)

	# 5. Semi-transparent black halo pixel adjacent to Guard f00 outline fails light/dark composite check.
	var halo := Guard._frames[0].get_image().duplicate() as Image
	var halo_pos := Vector2i(-1, -1)
	for y in range(1, halo.get_height() - 1):
		for x in range(1, halo.get_width() - 1):
			if halo.get_pixel(x, y).a8 == 0 and halo.get_pixel(x + 1, y).a8 == 255:
				halo_pos = Vector2i(x, y)
				break
		if halo_pos.x >= 0:
			break
	_check(halo_pos.x >= 0, "Could not locate Guard f00 outline-adjacent pixel")
	halo.set_pixelv(halo_pos, Color8(0, 0, 0, 128))
	var halo_m := _scan_edge_metrics(halo, BLACK_RGBA, PackedInt64Array())
	if int(halo_m.semi) == 1 and int(halo_m.composite_halo) == 1:
		detected.append("matte_halo")
	_check(int(halo_m.semi) == 1 and int(halo_m.composite_halo) == 1,
		"Counterexample matte_halo expected semi=1 halo=1 got %d/%d" % [halo_m.semi, halo_m.composite_halo])

	print("SPRITE EDGE counterexamples detected: %s" % ", ".join(detected))


func _run() -> void:
	if not Factory.available():
		push_error("Restore factory assets before testing")
		quit(1)
		return
	await _test_guard()
	_test_hellbat()
	_test_door_and_zero()
	_test_counterexamples()
	print("SPRITE EDGE RESULT guard=%d hellbat=%d door=%d zero=%d checks=%d failures=%d restored_guard_px=%d restored_hellbat_px=%d trace=%d" % [
		Guard._frames.size(), hellbat_checked, door_checked, zero_checked, checks, failures, restored_guard_px, restored_hellbat_px, trace
	])
	quit(1 if failures else 0)
