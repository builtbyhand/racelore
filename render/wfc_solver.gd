class_name WfcSolver
extends RefCounted

# 3-Pass Wave Function Collapse on a 6m grid with fixed-seed backtracking.

enum CellType {
	BLOCKED = 0,
	GREEN = 1,
	LANE_EW = 2,
	LANE_NS = 3,
	LANE_CROSS = 4,
	SQUARE = 5,
	PLOT = 6,
}

# Direction offsets: 0=N(0,-1), 1=E(1,0), 2=S(0,1), 3=W(-1,0)
const DIRS: Array[Vector2i] = [
	Vector2i(0, -1),
	Vector2i(1, 0),
	Vector2i(0, 1),
	Vector2i(-1, 0),
]
const OPP: Array[int] = [2, 3, 0, 1]

# Edge sockets per CellType: [N, E, S, W]
# 0 = grass/open, 1 = road, 2 = plaza, 3 = plot
const SOCKETS: Dictionary = {
	CellType.BLOCKED: [0, 0, 0, 0],
	CellType.GREEN: [0, 0, 0, 0],
	CellType.LANE_EW: [0, 1, 0, 1],
	CellType.LANE_NS: [1, 0, 1, 0],
	CellType.LANE_CROSS: [1, 1, 1, 1],
	CellType.SQUARE: [2, 2, 2, 2],
	CellType.PLOT: [3, 3, 3, 3],
}


static func _sockets_compatible(sa: int, sb: int) -> bool:
	if sa == sb:
		return true
	# Road (1) can touch plaza (2) or plot (3) or open (0)
	if sa == 1 and (sb == 2 or sb == 3 or sb == 0):
		return true
	if sb == 1 and (sa == 2 or sa == 3 or sa == 0):
		return true
	# Plaza (2) can touch plot (3) or open (0)
	if sa == 2 and (sb == 3 or sb == 0):
		return true
	if sb == 2 and (sa == 3 or sa == 0):
		return true
	# Plot (3) can touch open (0)
	if (sa == 3 and sb == 0) or (sb == 3 and sa == 0):
		return true
	return false


static func solve_grid(w: int, h: int, blocked_mask: PackedByteArray, seed_val: int, max_floors_cap: int, track_id: String) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var total: int = w * h

	# Pass 1: Lanes, Plots, Squares, Green with backtracking WFC
	var domains: Array[Array] = []
	domains.resize(total)
	for i: int in total:
		if blocked_mask[i] == 1:
			domains[i] = [CellType.BLOCKED]
		else:
			domains[i] = [
				CellType.GREEN,
				CellType.LANE_EW,
				CellType.LANE_NS,
				CellType.LANE_CROSS,
				CellType.SQUARE,
				CellType.PLOT,
			]

	# Seed a central plaza & cross lane if unblocked to anchor the settlement
	var cx: int = w / 2
	var cy: int = h / 2
	var cidx: int = cy * w + cx
	if blocked_mask[cidx] == 0:
		domains[cidx] = [CellType.SQUARE]
	var lidx: int = cy * w + maxi(0, cx - 1)
	if blocked_mask[lidx] == 0:
		domains[lidx] = [CellType.LANE_CROSS]

	var solved_types: PackedInt32Array = _run_wfc_pass1(w, h, domains, rng)

	# Pass 2: Building footprints & heights (1..4 floors, 6..18m + taller landmarks) via WFC
	var floors := PackedInt32Array()
	floors.resize(total)
	var floor_domains: Array[Array] = []
	floor_domains.resize(total)
	for i: int in total:
		if solved_types[i] != CellType.PLOT:
			floor_domains[i] = [0]
		else:
			var track_cap: int = mini(3, max_floors_cap) if (track_id == "meadow" or track_id == "frostbite") else mini(4, max_floors_cap)
			var fd: Array = []
			for f: int in range(1, track_cap + 1):
				fd.append(f)
			if track_id == "ember" and max_floors_cap >= 4 and rng.randf() < 0.16:
				fd.append(5) # Taller dockyard silo/tower (~22m)
			floor_domains[i] = fd

	floors = _run_wfc_heights(w, h, floor_domains, rng)

	# Pass 3: Block roles & architectural details (shops, houses, lofts, balconies, awnings, roof gardens, chimneys, signs, bridges)
	var cells: Array[Dictionary] = []
	cells.resize(total)
	for y: int in h:
		for x: int in w:
			var idx: int = y * w + x
			var ct: int = solved_types[idx]
			var fl: int = floors[idx]
			var face_dir: int = _find_street_dir(w, h, x, y, solved_types)
			var role: String = _pick_role(track_id, ct, fl, face_dir, rng)
			var has_bridge: bool = false
			var bridge_dir: int = -1
			if fl >= 2 and (ct == CellType.PLOT):
				# Check if opposite side across a lane has another >=2 floor building
				for d: int in 4:
					var lx: int = x + DIRS[d].x
					var ly: int = y + DIRS[d].y
					var bx: int = x + DIRS[d].x * 2
					var by: int = y + DIRS[d].y * 2
					if lx >= 0 and lx < w and ly >= 0 and ly < h and bx >= 0 and bx < w and by >= 0 and by < h:
						var lt: int = solved_types[ly * w + lx]
						var bf: int = floors[by * w + bx]
						if (lt == CellType.LANE_EW or lt == CellType.LANE_NS) and bf >= 2 and d < 2 and rng.randf() < 0.35:
							has_bridge = true
							bridge_dir = d
							break

			cells[idx] = {
				"x": x,
				"y": y,
				"type": ct,
				"floors": fl,
				"face_dir": face_dir,
				"role": role,
				"balcony": fl >= 2 and role != "SILO" and role != "CONTAINER_STACK" and rng.randf() < 0.55,
				"awning": fl >= 1 and (role == "SHOP" or role == "MARKET" or role == "CHALET") and face_dir >= 0 and rng.randf() < 0.70,
				"roof_garden": fl >= 2 and (role == "LOFT" or role == "OFFICE") and rng.randf() < 0.45,
				"chimney": (role == "COTTAGE" or role == "CHALET") and rng.randf() < 0.65,
				"sign": (role == "SHOP" or role == "MARKET" or role == "OFFICE") and face_dir >= 0 and rng.randf() < 0.65,
				"bridge": has_bridge,
				"bridge_dir": bridge_dir,
			}
	return cells


static func _run_wfc_pass1(w: int, h: int, init_domains: Array[Array], rng: RandomNumberGenerator) -> PackedInt32Array:
	var total: int = w * h
	var stack: Array = []
	var domains: Array = _clone_domains(init_domains)
	_propagate_pass1(w, h, domains)

	var safety: int = 0
	while safety < 4000:
		safety += 1
		var best_idx: int = -1
		var best_len: int = 999
		for i: int in total:
			var dl: int = domains[i].size()
			if dl == 0:
				best_idx = -2
				break
			if dl > 1 and dl < best_len:
				best_len = dl
				best_idx = i
		if best_idx == -1:
			break
		if best_idx == -2:
			if stack.is_empty():
				break
			var snap: Dictionary = stack.pop_back()
			domains = snap["domains"]
			var fail_cell: int = snap["cell"]
			var fail_val: int = snap["val"]
			domains[fail_cell].erase(fail_val)
			_propagate_pass1(w, h, domains)
			continue

		var choice: int = _weighted_pick_type(domains[best_idx], rng)
		var saved := _clone_domains(domains)
		stack.append({"domains": saved, "cell": best_idx, "val": choice})
		domains[best_idx] = [choice]
		if not _propagate_pass1(w, h, domains):
			var snap2: Dictionary = stack.pop_back()
			domains = snap2["domains"]
			domains[best_idx].erase(choice)
			_propagate_pass1(w, h, domains)

	var out := PackedInt32Array()
	out.resize(total)
	for i: int in total:
		out[i] = domains[i][0] if not domains[i].is_empty() else CellType.GREEN
	return out


static func _propagate_pass1(w: int, h: int, domains: Array) -> bool:
	var queue: Array[int] = []
	for i: int in w * h:
		queue.append(i)
	while not queue.is_empty():
		var idx: int = queue.pop_front()
		var x: int = idx % w
		var y: int = idx / w
		var d_a: Array = domains[idx]
		if d_a.is_empty():
			return false
		for dir_i: int in 4:
			var nx: int = x + DIRS[dir_i].x
			var ny: int = y + DIRS[dir_i].y
			if nx < 0 or nx >= w or ny < 0 or ny >= h:
				continue
			var nidx: int = ny * w + nx
			var d_b: Array = domains[nidx]
			var new_b: Array = []
			for vb: int in d_b:
				var sb: int = SOCKETS[vb][OPP[dir_i]]
				var ok: bool = false
				for va: int in d_a:
					var sa: int = SOCKETS[va][dir_i]
					if _sockets_compatible(sa, sb):
						# Prevent solid 2x2 plaza blobs larger than 2x2 or dead-end lane walls
						if va == CellType.LANE_EW and dir_i == 1 and vb == CellType.GREEN:
							continue
						ok = true
						break
				if ok:
					new_b.append(vb)
			if new_b.size() < d_b.size():
				domains[nidx] = new_b
				if new_b.is_empty():
					return false
				queue.append(nidx)
	return true


static func _run_wfc_heights(w: int, h: int, init_domains: Array[Array], rng: RandomNumberGenerator) -> PackedInt32Array:
	var total: int = w * h
	var domains: Array = _clone_domains(init_domains)
	var safety: int = 0
	while safety < 2000:
		safety += 1
		var best_idx: int = -1
		var best_len: int = 999
		for i: int in total:
			var dl: int = domains[i].size()
			if dl > 1 and dl < best_len:
				best_len = dl
				best_idx = i
		if best_idx == -1:
			break
		var pick: int = domains[best_idx][rng.randi() % domains[best_idx].size()]
		domains[best_idx] = [pick]
		var x: int = best_idx % w
		var y: int = best_idx / w
		for d: Vector2i in DIRS:
			var nx: int = x + d.x
			var ny: int = y + d.y
			if nx >= 0 and nx < w and ny >= 0 and ny < h:
				var nidx: int = ny * w + nx
				if domains[nidx].size() > 1:
					var filt: Array = []
					for v: int in domains[nidx]:
						if absi(v - pick) <= 2:
							filt.append(v)
					if not filt.is_empty():
						domains[nidx] = filt

	var out := PackedInt32Array()
	out.resize(total)
	for i: int in total:
		out[i] = domains[i][0] if not domains[i].is_empty() else 0
	return out


static func _clone_domains(src: Array) -> Array:
	var out: Array = []
	out.resize(src.size())
	for i: int in src.size():
		out[i] = src[i].duplicate()
	return out


static func _weighted_pick_type(opts: Array, rng: RandomNumberGenerator) -> int:
	var weights: Dictionary = {
		CellType.GREEN: 2.0,
		CellType.LANE_EW: 1.4,
		CellType.LANE_NS: 1.4,
		CellType.LANE_CROSS: 0.7,
		CellType.SQUARE: 1.0,
		CellType.PLOT: 4.5,
	}
	var total_w: float = 0.0
	for v: int in opts:
		total_w += float(weights.get(v, 1.0))
	var r: float = rng.randf() * total_w
	for v: int in opts:
		r -= float(weights.get(v, 1.0))
		if r <= 0.0:
			return v
	return opts[0]


static func _find_street_dir(w: int, h: int, x: int, y: int, types: PackedInt32Array) -> int:
	for dir_i: int in 4:
		var nx: int = x + DIRS[dir_i].x
		var ny: int = y + DIRS[dir_i].y
		if nx >= 0 and nx < w and ny >= 0 and ny < h:
			var t: int = types[ny * w + nx]
			if t == CellType.LANE_EW or t == CellType.LANE_NS or t == CellType.LANE_CROSS or t == CellType.SQUARE:
				return dir_i
	return 2


static func _pick_role(track_id: String, ct: int, fl: int, _face_dir: int, rng: RandomNumberGenerator) -> String:
	if ct != CellType.PLOT or fl <= 0:
		return "EMPTY"
	var r: float = rng.randf()
	if track_id == "frostbite":
		if fl >= 4:
			return "LODGE_WING"
		if r < 0.45:
			return "CHALET"
		if r < 0.75:
			return "SHOP"
		return "LOFT"
	elif track_id == "ember":
		if fl >= 4:
			return "SILO" if r < 0.45 else "OFFICE"
		if r < 0.35:
			return "WAREHOUSE"
		if r < 0.68:
			return "CONTAINER_STACK"
		return "OFFICE"
	else:
		if fl >= 4:
			return "LOFT"
		if r < 0.48:
			return "COTTAGE"
		if r < 0.76:
			return "SHOP"
		return "MARKET"
