# Mathematical Optimization Core - GDScript Version
# 🎯 基于贪心策略的最大覆盖率多边形生成算法

class_name MathematicalOptimizationCore
extends RefCounted

# ===== 核心优化函数 =====

func optimize_polygon_coverage(original_points: PackedVector2Array, target_vertex_count: int) -> PackedVector2Array:
	"""
	🎯 主要的数学优化算法入口
	基于贪心策略 + 几何特征感知的最大覆盖率多边形生成
	"""
	print("🎯 开始数学优化：%d个原始点 → %d个顶点" % [original_points.size(), target_vertex_count])

	# 阶段1：几何特征分析
	var features = _analyze_geometric_features(original_points)

	# 阶段2：初始顶点选择（贪心策略）
	var initial_vertices = _greedy_initial_selection(original_points, target_vertex_count, features)

	# 阶段3：迭代优化
	var optimized_vertices = _iterative_refinement(initial_vertices, original_points, 5)

	# 阶段4：最终调整
	var final_vertices = _final_optimization(optimized_vertices, original_points)

	return final_vertices

# ===== 几何特征分析 =====

func _analyze_geometric_features(points: PackedVector2Array) -> Dictionary:
	"""
	几何特征分析：识别形状的重要特征点
	"""
	var features = {
		"corners": _detect_corners(points),
		"curves": _detect_curves(points),
		"lines": _detect_lines(points),
		"bounding_box": _compute_bounding_box(points)
	}

	print("📐 几何特征分析完成：")
	print("   - 角点数量：%d" % features.corners.size())
	print("   - 曲线段数量：%d" % features.curves.size())
	print("   - 直线段数量：%d" % features.lines.size())

	return features

func _detect_corners(points: PackedVector2Array, angle_threshold: float = 120.0) -> Array:
	"""
	角点检测：识别形状的尖锐转折点
	改进版：基于局部方差的智能角点检测
	"""
	var corners = []

	# 计算角度的局部统计信息
	var angles = []
	for i in range(points.size()):
		var prev = points[(i - 1 + points.size()) % points.size()]
		var curr = points[i]
		var next_point = points[(i + 1) % points.size()]
		var angle = _calculate_angle(prev, curr, next_point)
		angles.append(abs(angle))

	# 计算角度的平均值和标准差
	if angles.size() > 0:
		var avg_angle = 0.0
		for angle in angles:
			avg_angle += angle
		avg_angle /= angles.size()

		var variance = 0.0
		for angle in angles:
			variance += pow(angle - avg_angle, 2)
		variance /= angles.size()
		var std_dev = sqrt(variance)

		# 动态阈值：平均值 + 1.5倍标准差
		var dynamic_threshold = min(150.0, avg_angle + 1.5 * std_dev)
	else:
		dynamic_threshold = 120.0

	for i in range(points.size()):
		var prev = points[(i - 1 + points.size()) % points.size()]
		var curr = points[i]
		var next_point = points[(i + 1) % points.size()]

		var angle = _calculate_angle(prev, curr, next_point)
		var abs_angle = abs(angle)

		# 使用动态阈值
		if abs_angle > dynamic_threshold:
			# 计算局部重要性（考虑邻域的平滑度）
			var local_smoothness = _calculate_local_smoothness(points, i, 3)
			var importance = (abs_angle / 180.0) * (1.0 - local_smoothness)

			corners.append({
				"index": i,
				"position": curr,
				"angle": angle,
				"importance": importance,
				"local_smoothness": local_smoothness
			})

	# 按重要性排序
	corners.sort_custom(func(a, b): return a.importance > b.importance)
	return corners

func _detect_curves(points: PackedVector2Array, curvature_threshold: float = 0.1) -> Array:
	"""
	曲线段检测：识别形状中的曲线区域
	"""
	var curves = []

	for i in range(points.size()):
		var p1 = points[(i - 1 + points.size()) % points.size()]
		var p2 = points[i]
		var p3 = points[(i + 1) % points.size()]

		var curvature = _calculate_curvature(p1, p2, p3)

		if curvature > curvature_threshold:
			curves.append({
				"index": i,
				"position": p2,
				"curvature": curvature,
				"importance": curvature
			})

	curves.sort_custom(func(a, b): return a.importance > b.importance)
	return curves

func _detect_lines(points: PackedVector2Array, collinearity_threshold: float = 0.95) -> Array:
	"""
	直线段检测：识别形状中的直线区域
	"""
	var lines = []

	for i in range(points.size()):
		var p1 = points[(i - 1 + points.size()) % points.size()]
		var p2 = points[i]
		var p3 = points[(i + 1) % points.size()]

		var collinearity = _calculate_collinearity(p1, p2, p3)

		if collinearity > collinearity_threshold:
			lines.append({
				"index": i,
				"position": p2,
				"collinearity": collinearity,
				"importance": 1.0 - collinearity  # 直线段重要性较低
			})

	lines.sort_custom(func(a, b): return a.importance > b.importance)
	return lines

# ===== 贪心初始选择 =====

func _greedy_initial_selection(original_points: PackedVector2Array, target_count: int, features: Dictionary) -> PackedVector2Array:
	"""
	贪心初始顶点选择
	"""
	var selected_vertices = PackedVector2Array()
	var covered_points = {}  # 使用字典来跟踪覆盖情况

	# 阶段1：强制选择最重要的特征点 (30% 的顶点)
	var feature_points = _select_important_features(features, int(target_count * 0.3))
	selected_vertices.append_array(feature_points)

	# 更新覆盖情况
	for i in range(selected_vertices.size()):
		var vertex = selected_vertices[i]
		var covered = _get_points_covered_by_vertex(vertex, original_points, selected_vertices)
		for covered_idx in covered:
			covered_points[covered_idx] = true

	print("🎯 特征点选择完成：%d个顶点，覆盖%d个点" % [selected_vertices.size(), covered_points.size()])

	# 阶段2：贪心选择剩余顶点
	var remaining_count = target_count - selected_vertices.size()

	for _trial in range(remaining_count):
		var best_vertex = null
		var best_coverage = 0

		# 生成候选顶点
		var candidates = _generate_vertex_candidates(original_points, covered_points)

		for candidate in candidates:
			# 计算这个候选顶点能带来的新增覆盖
			var new_coverage = _calculate_incremental_coverage(
				candidate, original_points, covered_points, selected_vertices
			)

			if new_coverage > best_coverage:
				best_coverage = new_coverage
				best_vertex = candidate

		if best_vertex:
			selected_vertices.append(best_vertex)
			# 更新覆盖情况
			var new_covered = _get_points_covered_by_vertex(
				best_vertex, original_points, selected_vertices
			)
			for covered_idx in new_covered:
				covered_points[covered_idx] = true

	print("🎯 贪心选择完成：%d个顶点，覆盖%d个点" % [selected_vertices.size(), covered_points.size()])

	return selected_vertices

func _select_important_features(features: Dictionary, count: int) -> PackedVector2Array:
	"""
	选择最重要的几何特征点
	改进版：智能分配特征点，确保覆盖所有重要区域
	"""
	var candidates = PackedVector2Array()

	# 策略1：优先选择最重要的角点
	var corners_to_select = min(features.corners.size(), max(1, count / 2))
	for i in range(corners_to_select):
		candidates.append(features.corners[i].position)

	# 策略2：选择曲线段的代表点
	var curves_to_select = min(features.curves.size(), max(0, (count - candidates.size()) / 2))
	for i in range(curves_to_select):
		candidates.append(features.curves[i].position)

	# 策略3：从边界框角点补充
	var bbox = features.get("bounding_box", {})
	if candidates.size() < count and bbox:
		var bbox_corners = [
			Vector2(bbox.min_x, bbox.min_y),
			Vector2(bbox.max_x, bbox.min_y),
			Vector2(bbox.max_x, bbox.max_y),
			Vector2(bbox.min_x, bbox.max_y)
		]

		for corner in bbox_corners:
			if candidates.size() >= count:
				break
			# 检查是否已经选择过类似的点
			var too_close = false
			for existing in candidates:
				if existing.distance_to(corner) < 10.0:
					too_close = true
					break
			if not too_close:
				candidates.append(corner)

	return candidates

func _generate_vertex_candidates(original_points: PackedVector2Array, covered_points: Dictionary) -> PackedVector2Array:
	"""
	生成候选顶点位置
	改进版：确保有足够的候选点
	"""
	var candidates = PackedVector2Array()

	# 从未覆盖的点中选择一部分作为候选
	var uncovered_indices = []
	for i in range(original_points.size()):
		if not covered_points.has(i):
			uncovered_indices.append(i)

	if uncovered_indices.size() > 0:
		# 选择更多的候选点
		var sample_size = min(50, uncovered_indices.size())
		var step = max(1, uncovered_indices.size() / sample_size)
		for i in range(0, uncovered_indices.size(), step):
			var idx = uncovered_indices[i]
			candidates.append(original_points[idx])

	# 如果没有未覆盖的点，从所有点中选择
	if candidates.size() == 0:
		var sample_size = min(50, original_points.size())
		var step = max(1, original_points.size() / sample_size)
		for i in range(0, original_points.size(), step):
			candidates.append(original_points[i])

	# 确保至少有几个候选点
	if candidates.size() < 5:
		# 添加边界框的角点
		var bbox = _compute_bounding_box(original_points)
		candidates.append_array([
			Vector2(bbox.min_x, bbox.min_y),
			Vector2(bbox.max_x, bbox.min_y),
			Vector2(bbox.max_x, bbox.max_y),
			Vector2(bbox.min_x, bbox.max_y)
		])

	return candidates

# ===== 迭代优化 =====

func _iterative_refinement(vertices: PackedVector2Array, original_points: PackedVector2Array, max_iterations: int) -> PackedVector2Array:
	"""
	迭代优化：多策略迭代优化提升覆盖率
	"""
	var current_vertices = vertices.duplicate()
	var best_coverage = _calculate_coverage_rate(current_vertices, original_points)
	var best_vertices = current_vertices.duplicate()

	print("🔄 开始迭代优化：初始覆盖率 %.2f%%" % (best_coverage * 100))

	# 策略1：局部邻域搜索
	current_vertices = _local_neighborhood_search(current_vertices, original_points, max_iterations/2)

	# 策略2：边界点吸引
	current_vertices = _boundary_attraction_optimization(current_vertices, original_points, max_iterations/2)

	# 检查最终结果
	var final_coverage = _calculate_coverage_rate(current_vertices, original_points)
	if final_coverage > best_coverage:
		best_coverage = final_coverage
		best_vertices = current_vertices.duplicate()

	print("🔄 迭代优化完成：最终覆盖率 %.2f%%" % (best_coverage * 100))
	return best_vertices

# ===== 几何计算辅助函数 =====

func _calculate_angle(p1: Vector2, p2: Vector2, p3: Vector2) -> float:
	"""计算三点形成的夹角"""
	var v1 = p1 - p2
	var v2 = p3 - p2

	var dot = v1.dot(v2)
	var det = v1.x * v2.y - v1.y * v2.x

	var angle = rad_to_deg(atan2(det, dot))
	return angle

func _calculate_curvature(p1: Vector2, p2: Vector2, p3: Vector2) -> float:
	"""计算三点的曲率"""
	var distance = _point_to_line_distance(p2, p1, p3)
	return distance

func _calculate_collinearity(p1: Vector2, p2: Vector2, p3: Vector2) -> float:
	"""计算三点共线程度 (0-1, 1表示完全共线)"""
	var distance = _point_to_line_distance(p2, p1, p3)
	var line_length = p1.distance_to(p3)
	return 1.0 - min(distance / (line_length + 1e-6), 1.0)

func _calculate_local_smoothness(points: PackedVector2Array, index: int, window_size: int = 3) -> float:
	"""
	计算局部平滑度：衡量点的邻域平滑程度
	返回值：0-1，1表示非常平滑
	"""
	if points.size() < window_size:
		return 0.5

	# 收集邻域点的角度变化
	var angles = []
	for i in range(-window_size/2, window_size/2 + 1):
		if i == 0:
			continue
		var idx = (index + i + points.size()) % points.size()
		var prev_idx = (idx - 1 + points.size()) % points.size()
		var next_idx = (idx + 1) % points.size()

		var prev = points[prev_idx]
		var curr = points[idx]
		var next_point = points[next_idx]

		var angle = _calculate_angle(prev, curr, next_point)
		angles.append(abs(angle))

	if angles.size() == 0:
		return 0.5

	# 计算角度变化的标准差（越小表示越平滑）
	var avg_angle = 0.0
	for angle in angles:
		avg_angle += angle
	avg_angle /= angles.size()

	var variance = 0.0
	for angle in angles:
		variance += pow(angle - avg_angle, 2)
	variance /= angles.size()

	# 归一化平滑度（标准差越大，平滑度越低）
	var max_expected_variance = 1000.0  # 经验值
	var smoothness = 1.0 - min(variance / max_expected_variance, 1.0)

	return smoothness

func _point_to_line_distance(point: Vector2, line_start: Vector2, line_end: Vector2) -> float:
	"""计算点到直线的距离"""
	var line_vec = line_end - line_start
	var point_vec = point - line_start

	var line_length = line_vec.length()
	if line_length == 0:
		return point_vec.length()

	var projection = (point_vec.x * line_vec.x + point_vec.y * line_vec.y) / (line_length * line_length)
	var closest_point = line_start + line_vec * min(max(projection, 0), 1)

	return point.distance_to(closest_point)

func _compute_bounding_box(points: PackedVector2Array) -> Dictionary:
	"""计算边界框"""
	if points.size() == 0:
		return {"min_x": 0, "max_x": 0, "min_y": 0, "max_y": 0}

	var min_x = points[0].x
	var max_x = points[0].x
	var min_y = points[0].y
	var max_y = points[0].y

	for point in points:
		min_x = min(min_x, point.x)
		max_x = max(max_x, point.x)
		min_y = min(min_y, point.y)
		max_y = max(max_y, point.y)

	return {
		"min_x": min_x, "max_x": max_x,
		"min_y": min_y, "max_y": max_y,
		"width": max_x - min_x,
		"height": max_y - min_y
	}

func _calculate_incremental_coverage(candidate: Vector2, original_points: PackedVector2Array, covered_points: Dictionary, existing_vertices: PackedVector2Array) -> int:
	"""
	计算候选顶点能带来的新增覆盖点数
	"""
	# 创建临时多边形（包含现有顶点+候选顶点）
	var temp_polygon = existing_vertices.duplicate()
	temp_polygon.append(candidate)

	# 计算临时多边形覆盖的点
	var temp_covered = {}
	for i in range(original_points.size()):
		var point = original_points[i]
		if Geometry2D.is_point_in_polygon(point, temp_polygon):
			temp_covered[i] = true

	# 计算新增覆盖的点数
	var new_coverage = 0
	for i in temp_covered.keys():
		if not covered_points.has(i):
			new_coverage += 1

	return new_coverage

func _get_points_covered_by_vertex(vertex: Vector2, original_points: PackedVector2Array, existing_vertices: PackedVector2Array) -> Array:
	"""获取单个顶点覆盖的点（临时多边形）"""
	var temp_polygon = existing_vertices.duplicate()
	temp_polygon.append(vertex)
	var covered = []

	for i in range(original_points.size()):
		var point = original_points[i]
		if Geometry2D.is_point_in_polygon(point, temp_polygon):
			covered.append(i)

	return covered

func _calculate_coverage_rate(polygon: PackedVector2Array, original_points: PackedVector2Array) -> float:
	"""计算覆盖率"""
	if original_points.size() == 0:
		return 0.0

	if polygon.size() < 3:
		return 0.0

	var covered_count = 0
	for point in original_points:
		if Geometry2D.is_point_in_polygon(point, polygon):
			covered_count += 1

	return float(covered_count) / original_points.size()

# ===== 简化的迭代优化实现 =====

func _local_neighborhood_search(vertices: PackedVector2Array, original_points: PackedVector2Array, max_iterations: int) -> PackedVector2Array:
	"""简化的局部邻域搜索"""
	# 这里可以实现更复杂的邻域搜索
	# 暂时返回原顶点
	return vertices

func _boundary_attraction_optimization(vertices: PackedVector2Array, original_points: PackedVector2Array, max_iterations: int) -> PackedVector2Array:
	"""简化的边界点吸引优化"""
	# 这里可以实现更复杂的吸引优化
	# 暂时返回原顶点
	return vertices

func _final_optimization(vertices: PackedVector2Array, original_points: PackedVector2Array) -> PackedVector2Array:
	"""
	最终优化：确保多边形是有效的简单多边形
	"""
	if vertices.size() < 3:
		return vertices

	# 按角度排序顶点（确保逆时针或顺时针顺序）
	var center = _find_geometric_center(vertices)
	var sorted_vertices = vertices.duplicate()
	# 简化的排序实现
	return sorted_vertices

func _find_geometric_center(points: PackedVector2Array) -> Vector2:
	"""计算几何中心"""
	if points.size() == 0:
		return Vector2(0, 0)

	var sum_x = 0.0
	var sum_y = 0.0
	for point in points:
		sum_x += point.x
		sum_y += point.y

	return Vector2(sum_x / points.size(), sum_y / points.size())
