extends RefCounted

const Rules := preload("res://scripts/runtime/route_rules.gd")
const VIEW := Vector2i(Rules.WIDTH, Rules.HEIGHT)

# Pass one box per guard. Distinct guards with identical boxes still count.
static func peak(bounds: Rect2i, boxes: Array) -> Dictionary:
	var best := {"count": 0, "at": bounds.position}
	# Integer camera origins giving positive-area overlap, including the last
	# allowed origin. Merely touching a box edge does not count.
	var origins := Rect2i(bounds.position, bounds.size - VIEW + Vector2i.ONE)
	if not origins.has_area(): return best
	var ranges: Array[Rect2i] = []
	var starts := {}
	for box: Rect2 in boxes:
		if not box.has_area(): continue
		var first := Vector2i(box.position.floor()) - VIEW + Vector2i.ONE
		var stop := Vector2i(box.end.ceil())
		var span := origins.intersection(Rect2i(first, stop - first))
		if span.has_area():
			ranges.append(span)
			starts[span.position.x] = true
	# Counts only increase where a guard enters. At each such X, sweep the
	# vertical spans of active guards, combining tied arrivals and departures.
	var xs := starts.keys()
	xs.sort()
	for x: int in xs:
		var events := {}
		for span in ranges:
			if x < span.position.x or x >= span.end.x: continue
			events[span.position.y] = events.get(span.position.y, 0) + 1
			events[span.end.y] = events.get(span.end.y, 0) - 1
		var ys := events.keys()
		ys.sort()
		var count := 0
		for y: int in ys:
			count += events[y]
			if count > best.count:
				best = {"count": count, "at": Vector2i(x, y)}
	return best
