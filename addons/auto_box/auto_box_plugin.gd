@tool
extends EditorPlugin

const PLUGIN_NAME = "Auto Collision Box"
var toolbar_button: Button
var dialog: ConfirmationDialog

func _enter_tree():
	# 添加工具栏按钮
	toolbar_button = Button.new()
	toolbar_button.text = "Auto Box"
	toolbar_button.tooltip_text = "Generate collision polygon for selected Sprite2D"
	toolbar_button.connect("pressed", Callable(self, "_on_toolbar_button_pressed"))
	add_control_to_container(EditorPlugin.CONTAINER_TOOLBAR, toolbar_button)

	# 加载对话框
	var dialog_script = load("res://addons/auto_box/auto_box_dialog.gd")
	if dialog_script:
		dialog = dialog_script.new()
		dialog.vertex_count_selected.connect(_on_vertex_count_selected)
		get_editor_interface().get_base_control().add_child(dialog)

func _exit_tree():
	# 清理资源
	if toolbar_button:
		remove_control_from_container(EditorPlugin.CONTAINER_TOOLBAR, toolbar_button)
		toolbar_button.queue_free()

func _on_toolbar_button_pressed():
	var selected_nodes = get_editor_interface().get_selection().get_selected_nodes()

	if selected_nodes.size() != 1:
		push_error("Please select exactly one Sprite2D node")
		return

	var selected_node = selected_nodes[0]
	if not selected_node is Sprite2D:
		push_error("Selected node must be a Sprite2D")
		return

	# 显示顶点数选择对话框
	if dialog:
		dialog.popup_centered()

func _on_vertex_count_selected(vertex_count: int):
	var selected_nodes = get_editor_interface().get_selection().get_selected_nodes()
	if selected_nodes.size() == 1 and selected_nodes[0] is Sprite2D:
		# 创建碰撞盒
		_generate_collision_box(selected_nodes[0], vertex_count)

func _generate_collision_box(sprite: Sprite2D, vertex_count: int = 8):
	# 优化版生成函数：集成覆盖率验证和性能优化
	var start_time = Time.get_ticks_msec()

	# 获取纹理
	var texture = sprite.texture
	if not texture:
		push_error("Sprite2D has no texture")
		return

	# 获取图像数据
	var image = texture.get_image()
	if not image:
		push_error("Failed to get image from texture")
		return

	# 分析图像边界
	var boundary_points = _analyze_image_bounds(image)
	if boundary_points.is_empty():
		push_error("No valid pixels found in image")
		return

	# 生成多边形
	var polygon_points = _generate_polygon(boundary_points, vertex_count)

	# 计算覆盖率
	var coverage_rate = _calculate_coverage_rate(polygon_points, boundary_points)

	# 创建CollisionPolygon2D
	var collision_polygon = CollisionPolygon2D.new()
	collision_polygon.polygon = polygon_points

	# 添加到Sprite2D节点下
	sprite.add_child(collision_polygon)
	collision_polygon.owner = get_editor_interface().get_edited_scene_root()

	var end_time = Time.get_ticks_msec()
	var processing_time = end_time - start_time

	print("Collision box generated successfully!")
	print("  - Vertices: %d" % vertex_count)
	print("  - Coverage: %.1f%%" % (coverage_rate * 100))
	print("  - Processing time: %d ms" % processing_time)
	print("  - Boundary points: %d" % boundary_points.size())

func _analyze_image_bounds(image: Image) -> PackedVector2Array:
	# 使用Marching Squares算法进行精确轮廓提取
	image.lock()

	# 将图像转换为二值矩阵
	var binary_grid = _image_to_binary_grid(image)

	# 应用Marching Squares算法
	var contours = _marching_squares(binary_grid)

	image.unlock()
	return contours

func _image_to_binary_grid(image: Image) -> Array:
	# 将图像转换为二值网格
	var width = image.get_width()
	var height = image.get_height()
	var grid = []

	for y in range(height):
		grid.append([])
		for x in range(width):
			var pixel = image.get_pixel(x, y)
			grid[y].append(1 if pixel.a > 0.1 else 0)

	return grid

func _marching_squares(grid: Array) -> PackedVector2Array:
	# Marching Squares算法实现
	var contours = PackedVector2Array()
	var height = grid.size()
	var width = grid[0].size() if height > 0 else 0

	# Marching Squares查找表
	var lookup_table = _get_marching_squares_lookup()

	for y in range(height - 1):
		for x in range(width - 1):
			# 获取2x2网格的像素值
			var square_case = _get_square_case(grid, x, y)

			# 根据查找表获取轮廓线段
			var segments = lookup_table[square_case]
			for segment in segments:
				# 将相对坐标转换为绝对坐标
				var start_point = Vector2(x + segment[0].x, y + segment[0].y)
				var end_point = Vector2(x + segment[1].x, y + segment[1].y)
				contours.append(start_point)
				contours.append(end_point)

	return _simplify_contours(contours)

func _get_square_case(grid: Array, x: int, y: int) -> int:
	# 计算2x2网格的情况编号
	var case = 0
	var height = grid.size()

	# 检查四个角点的像素值
	if grid[y][x] > 0: case |= 1        # 左上
	if grid[y][x + 1] > 0: case |= 2    # 右上
	if grid[y + 1][x + 1] > 0: case |= 4 # 右下
	if grid[y + 1][x] > 0: case |= 8    # 左下

	return case

func _get_marching_squares_lookup() -> Array:
	# Marching Squares查找表
	# 每个条目包含线段列表，每个线段由两个相对坐标点组成
	var lookup = []

	for i in range(16):
		lookup.append([])

	# 情况0: 全空
	lookup[0] = []

	# 情况1: 只有左上角
	lookup[1] = [[Vector2(0, 0.5), Vector2(0.5, 1)]]

	# 情况2: 只有右上角
	lookup[2] = [[Vector2(0.5, 1), Vector2(1, 0.5)]]

	# 情况3: 左上和右上
	lookup[3] = [[Vector2(0, 0.5), Vector2(1, 0.5)]]

	# 情况4: 只有右下角
	lookup[4] = [[Vector2(1, 0.5), Vector2(0.5, 0)]]

	# 情况5: 左上和右下
	lookup[5] = [[Vector2(0, 0.5), Vector2(0.5, 1)], [Vector2(0.5, 0), Vector2(1, 0.5)]]

	# 情况6: 右上和右下
	lookup[6] = [[Vector2(0.5, 1), Vector2(0.5, 0)]]

	# 情况7: 左上、右上、右下
	lookup[7] = [[Vector2(0, 0.5), Vector2(0.5, 1)], [Vector2(0.5, 0), Vector2(0, 0.5)]]

	# 情况8: 只有左下角
	lookup[8] = [[Vector2(0.5, 0), Vector2(0, 0.5)]]

	# 情况9: 左上和左下
	lookup[9] = [[Vector2(0.5, 1), Vector2(0.5, 0)]]

	# 情况10: 右上和左下
	lookup[10] = [[Vector2(0.5, 1), Vector2(1, 0.5)], [Vector2(0, 0.5), Vector2(0.5, 0)]]

	# 情况11: 左上、右上、左下
	lookup[11] = [[Vector2(0.5, 1), Vector2(1, 0.5)], [Vector2(1, 0.5), Vector2(0.5, 0)]]

	# 情况12: 右下和左下
	lookup[12] = [[Vector2(1, 0.5), Vector2(0, 0.5)]]

	# 情况13: 左上、右下、左下
	lookup[13] = [[Vector2(0, 0.5), Vector2(0.5, 1)], [Vector2(0.5, 1), Vector2(1, 0.5)]]

	# 情况14: 右上、右下、左下
	lookup[14] = [[Vector2(0.5, 1), Vector2(0, 0.5)], [Vector2(0, 0.5), Vector2(0.5, 0)]]

	# 情况15: 全满
	lookup[15] = []

	return lookup

func _simplify_contours(contours: PackedVector2Array) -> PackedVector2Array:
	# 连接和简化轮廓线段
	var simplified = PackedVector2Array()

	if contours.size() < 2:
		return contours

	# 简单的连接算法：按顺序连接相邻点
	var current_chain = [contours[0]]

	for i in range(1, contours.size(), 2):
		if i + 1 < contours.size():
			var start = contours[i]
			var end = contours[i + 1]

			# 检查是否与当前链的端点相连
			if _points_close(current_chain[-1], start):
				current_chain.append(end)
			else:
				# 开始新的链
				if current_chain.size() >= 2:
					simplified.append_array(current_chain)
				current_chain = [start, end]

	# 添加最后一条链
	if current_chain.size() >= 2:
		simplified.append_array(current_chain)

	return simplified

func _points_close(p1: Vector2, p2: Vector2, tolerance: float = 1.0) -> bool:
	return p1.distance_to(p2) <= tolerance

func _generate_polygon(boundary_points: PackedVector2Array, vertex_count: int) -> PackedVector2Array:
	# 🎯 集成数学优化算法
	if boundary_points.is_empty():
		return PackedVector2Array()

	# 如果边界点数已经符合要求，直接使用
	if boundary_points.size() <= vertex_count:
		return boundary_points

	# 🎯 优先尝试数学优化算法
	var mathematical_result = _try_mathematical_optimization(boundary_points, vertex_count)
	if not mathematical_result.is_empty():
		return mathematical_result

	# 🚨 后备：多轮优化策略
	print("⚠️  数学优化失败，使用传统多轮优化")
	var best_result = _multi_trial_optimization(boundary_points, vertex_count)
	return best_result

func _try_mathematical_optimization(boundary_points: PackedVector2Array, vertex_count: int) -> PackedVector2Array:
	"""
	🎯 尝试使用数学优化算法
	"""
	print("🎯 尝试数学优化算法...")

	# 加载GDScript数学优化器
	var optimizer_script = load("res://addons/auto_box/mathematical_optimizer.gd")
	if not optimizer_script:
		print("📋 无法加载数学优化器脚本")
		return PackedVector2Array()

	# 创建优化器实例并运行
	var optimizer = optimizer_script.new()
	var result = optimizer.optimize_polygon_coverage(boundary_points, vertex_count)

	if result and not result.is_empty():
		print("✅ 数学优化成功！")
		return result
	else:
		print("⚠️  数学优化返回空结果")
		return PackedVector2Array()

func _is_python_available() -> bool:
	"""
	检查Python环境是否可用
	"""
	# 这里可以添加Python可用性检查
	# 暂时假设Python可用
	return true

func _multi_trial_optimization(boundary_points: PackedVector2Array, vertex_count: int) -> PackedVector2Array:
	# 多次尝试 + 选择最优结果的策略
	var best_polygon = PackedVector2Array()
	var best_coverage = 0.0
	var trials = 5  # 尝试次数，可以根据需要调整

	for trial in range(trials):
		# 每次尝试使用不同的随机种子
		var random_seed = trial * 1000 + Time.get_ticks_msec() % 1000
		seed(random_seed)

		# 生成候选多边形
		var candidate = _generate_candidate_polygon(boundary_points, vertex_count, trial)

		# 计算覆盖率
		var coverage = _calculate_coverage_rate(candidate, boundary_points)

		# 保留最好的结果
		if coverage > best_coverage:
			best_coverage = coverage
			best_polygon = candidate

		# 如果已经达到很高覆盖率，可以提前停止
		if coverage >= 0.9:  # 90%覆盖率
			break

	return best_polygon

func _generate_candidate_polygon(boundary_points: PackedVector2Array, vertex_count: int, trial_index: int) -> PackedVector2Array:
	# 生成候选多边形，使用不同的策略
	var strategies = ["rdp_standard", "rdp_adaptive", "rdp_randomized"]
	var strategy = strategies[trial_index % strategies.size()]

	match strategy:
		"rdp_standard":
			# 标准RDP算法
			var epsilon = _calculate_optimal_epsilon(boundary_points, vertex_count)
			return _rdp_simplify(boundary_points, epsilon)

		"rdp_adaptive":
			# 自适应epsilon的RDP算法
			var epsilon = _calculate_adaptive_epsilon(boundary_points, vertex_count, trial_index)
			return _rdp_simplify(boundary_points, epsilon)

		"rdp_randomized":
			# 随机化RDP算法
			var epsilon = _calculate_randomized_epsilon(boundary_points, vertex_count)
			return _rdp_simplify(boundary_points, epsilon)

	return PackedVector2Array()

func _compute_convex_hull(points: PackedVector2Array) -> PackedVector2Array:
	# 使用Graham扫描算法计算凸包
	if points.size() < 3:
		return points

	# 找到最左下角的点作为起始点
	var start_point = points[0]
	var start_index = 0
	for i in range(1, points.size()):
		if points[i].x < start_point.x or (points[i].x == start_point.x and points[i].y < start_point.y):
			start_point = points[i]
			start_index = i

	# 按极角排序
	var points_with_polar = []
	for i in range(points.size()):
		if i == start_index:
			continue
		var direction = points[i] - start_point
		var angle = atan2(direction.y, direction.x)
		var distance = direction.length()
		points_with_polar.append({
			"point": points[i],
			"angle": angle,
			"distance": distance
		})

	points_with_polar.sort_custom(func(a, b):
		if abs(a.angle - b.angle) < 0.001:  # 角度相同时按距离排序
			return a.distance > b.distance
		return a.angle < b.angle
	)

	# 构建凸包
	var hull = PackedVector2Array()
	hull.append(start_point)

	for point_data in points_with_polar:
		while hull.size() >= 2 and _cross_product(hull[-2], hull[-1], point_data.point) <= 0:
			hull.remove_at(hull.size() - 1)
		hull.append(point_data.point)

	return hull

func _cross_product(o: Vector2, a: Vector2, b: Vector2) -> float:
	return (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)

func _simplify_with_coverage(hull: PackedVector2Array, original_points: PackedVector2Array, target_count: int) -> PackedVector2Array:
	# 修正策略：平衡覆盖率和顶点数的实用方法
	if hull.size() <= target_count:
		return hull

	# 策略1: 如果目标顶点数较少，使用均匀角度分布
	if target_count <= 6:
		return _uniform_angle_selection(hull, target_count)

	# 策略2: 保留最重要的轮廓特征点
	return _feature_preserving_simplification(hull, original_points, target_count)

func _uniform_angle_selection(hull: PackedVector2Array, target_count: int) -> PackedVector2Array:
	# 均匀角度选择：确保覆盖主要方向
	var centroid = Vector2.ZERO
	for point in hull:
		centroid += point
	centroid /= hull.size()

	var points_with_angles = []
	for point in hull:
		var direction = point - centroid
		var angle = atan2(direction.y, direction.x)
		points_with_angles.append({
			"point": point,
			"angle": angle
		})

	points_with_angles.sort_custom(func(a, b): return a.angle < b.angle)

	var result = PackedVector2Array()
	var angle_step = (2 * PI) / target_count

	for i in range(target_count):
		var target_angle = i * angle_step - PI
		var best_point = null
		var min_angle_diff = INF

		for point_data in points_with_angles:
			var angle_diff = abs(point_data.angle - target_angle)
			angle_diff = min(angle_diff, 2 * PI - angle_diff)

			if angle_diff < min_angle_diff:
				min_angle_diff = angle_diff
				best_point = point_data

		if best_point:
			result.append(best_point.point)

	return result

func _feature_preserving_simplification(hull: PackedVector2Array, original_points: PackedVector2Array, target_count: int) -> PackedVector2Array:
	# 保留重要特征的简化策略
	var result = PackedVector2Array()
	result.append(hull[0])  # 保留起点

	# 计算每个hull顶点的重要性（基于其对形状的贡献）
	var vertex_importance = []
	for i in range(1, hull.size() - 1):
		var importance = _calculate_vertex_importance(hull, i, original_points)
		vertex_importance.append({
			"index": i,
			"importance": importance
		})

	vertex_importance.sort_custom(func(a, b): return a.importance > b.importance)

	# 选择最重要的顶点
	var remaining_points = target_count - 2
	for i in range(min(remaining_points, vertex_importance.size())):
		var vertex_idx = vertex_importance[i].index
		result.append(hull[vertex_idx])

	result.append(hull[-1])  # 保留终点

	return result

func _calculate_vertex_importance(hull: PackedVector2Array, vertex_idx: int, original_points: PackedVector2Array) -> float:
	# 优化版重要性评分：多因子动态权重
	var prev_point = hull[vertex_idx - 1]
	var curr_point = hull[vertex_idx]
	var next_point = hull[vertex_idx + 1]

	# 分析形状复杂度
	var shape_complexity = _analyze_shape_complexity(original_points)
	var weights = _get_dynamic_weights(shape_complexity)

	# 因子1: 角度变化（锐度）
	var vec1 = curr_point - prev_point
	var vec2 = next_point - curr_point
	var angle = abs(vec1.angle_to(vec2))

	# 因子2: 像素密度（优化性能）
	var local_density = _calculate_optimized_density(curr_point, original_points)

	# 因子3: 边界复杂度（可选）
	var boundary_complexity = _calculate_boundary_complexity(hull, vertex_idx, original_points)

	# 因子4: 曲率变化（可选）
	var curvature = _calculate_curvature(hull, vertex_idx)

	# 综合评分：多因子加权
	var score = (angle * weights.angle_weight +
				local_density * weights.density_weight +
				boundary_complexity * weights.boundary_weight +
				curvature * weights.curvature_weight)

	return score

func _calculate_optimized_density(center: Vector2, points: PackedVector2Array) -> float:
	# 优化版密度计算：使用空间分区提高性能
	var density = 0.0
	var search_radius = 10.0
	var radius_squared = search_radius * search_radius

	# 多层半径优化：减少计算量
	var inner_radius = search_radius * 0.6
	var inner_radius_squared = inner_radius * inner_radius

	for point in points:
		var distance_squared = center.distance_squared_to(point)
		if distance_squared <= radius_squared:
			if distance_squared <= inner_radius_squared:
				density += 1.0  # 内圈权重更高
			else:
				density += 0.6  # 外圈权重较低

	return density

func _calculate_boundary_complexity(hull: PackedVector2Array, vertex_idx: int, original_points: PackedVector2Array) -> float:
	# 计算边界复杂度：该顶点附近的像素分布复杂度
	var curr_point = hull[vertex_idx]
	var complexity = 0.0
	var search_radius = 8.0

	var local_points = []
	for point in original_points:
		if point.distance_to(curr_point) <= search_radius:
			local_points.append(point)

	if local_points.size() < 3:
		return 0.0

	# 计算局部点集的离散度
	var centroid = Vector2.ZERO
	for point in local_points:
		centroid += point
	centroid /= local_points.size()

	var avg_distance = 0.0
	for point in local_points:
		avg_distance += point.distance_to(centroid)
	avg_distance /= local_points.size()

	for point in local_points:
		complexity += abs(point.distance_to(centroid) - avg_distance)

	return complexity / local_points.size()

func _calculate_curvature(hull: PackedVector2Array, vertex_idx: int) -> float:
	# 计算曲率：衡量形状的弯曲程度
	var prev_prev = hull[(vertex_idx - 2 + hull.size()) % hull.size()]
	var prev = hull[vertex_idx - 1]
	var curr = hull[vertex_idx]
	var next = hull[(vertex_idx + 1) % hull.size()]
	var next_next = hull[(vertex_idx + 2) % hull.size()]

	# 使用三点法计算曲率
	var vec1 = prev - prev_prev
	var vec2 = curr - prev
	var vec3 = next - curr
	var vec4 = next_next - next

	# 计算角度变化率
	var angle1 = vec1.angle_to(vec2)
	var angle2 = vec2.angle_to(vec3)
	var angle3 = vec3.angle_to(vec4)

	var curvature = abs(angle2 - angle1) + abs(angle3 - angle2)
	return curvature

func _point_to_line_distance(point: Vector2, line_start: Vector2, line_end: Vector2) -> float:
	var line_vec = line_end - line_start
	var point_vec = point - line_start
	var line_length = line_vec.length()

	if line_length == 0:
		return point_vec.length()

	var projection = point_vec.dot(line_vec) / (line_length * line_length)
	var closest_point = line_start + line_vec * clamp(projection, 0, 1)

	return (point - closest_point).length()

func _calculate_coverage_rate(polygon: PackedVector2Array, original_points: PackedVector2Array) -> float:
	# 计算多边形对原始像素点的覆盖率
	if original_points.is_empty():
		return 0.0

	var covered_count = 0
	for point in original_points:
		if Geometry2D.is_point_in_polygon(point, polygon):
			covered_count += 1

	return float(covered_count) / original_points.size()

func _analyze_shape_complexity(points: PackedVector2Array) -> Dictionary:
	# 分析形状复杂度，返回动态权重参数
	var complexity = {
		"vertex_count": points.size(),
		"average_density": 0.0,
		"shape_irregularity": 0.0,
		"angle_variation": 0.0
	}

	if points.size() < 3:
		return complexity

	# 计算平均密度
	var total_distance = 0.0
	for i in range(points.size()):
		var j = (i + 1) % points.size()
		total_distance += points[i].distance_to(points[j])
	complexity.average_density = points.size() / total_distance if total_distance > 0 else 0

	# 计算形状不规则度
	var centroid = Vector2.ZERO
	for point in points:
		centroid += point
	centroid /= points.size()

	var avg_distance = 0.0
	for point in points:
		avg_distance += point.distance_to(centroid)
	avg_distance /= points.size()

	var irregularity = 0.0
	for point in points:
		irregularity += abs(point.distance_to(centroid) - avg_distance)
	complexity.shape_irregularity = irregularity / points.size()

	# 计算角度变化
	var total_angle_change = 0.0
	for i in range(points.size()):
		var prev = points[(i - 1 + points.size()) % points.size()]
		var curr = points[i]
		var next = points[(i + 1) % points.size()]

		var vec1 = curr - prev
		var vec2 = next - curr
		var angle = abs(vec1.angle_to(vec2))
		total_angle_change += angle

	complexity.angle_variation = total_angle_change / points.size()

	return complexity

func _get_dynamic_weights(shape_complexity: Dictionary) -> Dictionary:
	# 根据形状复杂度动态调整权重
	var weights = {
		"angle_weight": 0.7,
		"density_weight": 0.3,
		"boundary_weight": 0.0,
		"curvature_weight": 0.0
	}

	# 高复杂度形状：增加角度权重，减少密度权重
	if shape_complexity.shape_irregularity > 20:
		weights.angle_weight = 0.8
		weights.density_weight = 0.2

	# 低复杂度形状：均衡权重
	elif shape_complexity.shape_irregularity < 10:
		weights.angle_weight = 0.6
		weights.density_weight = 0.4

	# 高角度变化：增加角度权重
	if shape_complexity.angle_variation > 1.0:
		weights.angle_weight += 0.1
		weights.density_weight -= 0.1

	return weights

func _calculate_optimal_epsilon(points: PackedVector2Array, target_count: int) -> float:
	# 根据目标顶点数计算最优的RDP epsilon值
	if points.size() <= target_count:
		return 0.0

	# 计算形状的平均尺寸
	var total_distance = 0.0
	for i in range(points.size()):
		var j = (i + 1) % points.size()
		total_distance += points[i].distance_to(points[j])

	var avg_distance = total_distance / points.size()

	# 根据目标顶点数计算epsilon
	# epsilon值越大，简化程度越高，顶点数越少
	var reduction_ratio = float(target_count) / points.size()
	var base_epsilon = avg_distance * (1.0 - reduction_ratio)

	# 根据形状复杂度调整epsilon
	var shape_complexity = _analyze_shape_complexity(points)
	if shape_complexity.shape_irregularity > 15:
		# 复杂形状：稍微降低epsilon以保留更多细节
		base_epsilon *= 0.8
	elif shape_complexity.shape_irregularity < 8:
		# 简单形状：可以增加epsilon以获得更简洁的结果
		base_epsilon *= 1.2

	return max(base_epsilon, 0.1)  # 确保最小epsilon值

func _rdp_simplify(points: PackedVector2Array, epsilon: float) -> PackedVector2Array:
	# Ramer-Douglas-Peucker算法实现
	if points.size() <= 2:
		return points

	# 找到距离最大点
	var max_distance = 0.0
	var max_index = 0

	for i in range(1, points.size() - 1):
		var distance = _point_to_line_distance(points[i], points[0], points[-1])
		if distance > max_distance:
			max_distance = distance
			max_index = i

	# 如果最大距离小于epsilon，移除所有中间点
	if max_distance < epsilon:
		return PackedVector2Array([points[0], points[-1]])

	# 递归简化两段线段
	var left_segment = points.slice(0, max_index + 1)
	var right_segment = points.slice(max_index)

	var simplified_left = _rdp_simplify(left_segment, epsilon)
	var simplified_right = _rdp_simplify(right_segment, epsilon)

	# 合并结果（去除重复的连接点）
	var result = PackedVector2Array()
	result.append_array(simplified_left)

	# 跳过重复的连接点
	for i in range(1, simplified_right.size()):
		result.append(simplified_right[i])

	return result

func _iterative_rdp_simplify(points: PackedVector2Array, target_count: int, max_iterations: int = 10) -> PackedVector2Array:
	# 迭代式RDP：通过调整epsilon来达到目标顶点数
	var current_points = points.duplicate()
	var epsilon = 0.1

	for iteration in range(max_iterations):
		current_points = _rdp_simplify(points, epsilon)

		if current_points.size() <= target_count:
			break

		# 如果顶点数还是太多，增加epsilon
		if current_points.size() > target_count * 1.5:
			epsilon *= 2.0  # 大幅增加epsilon
		else:
			epsilon *= 1.2  # 小幅增加epsilon

	return current_points

func _calculate_adaptive_epsilon(points: PackedVector2Array, target_count: int, trial_index: int) -> float:
	# 自适应epsilon计算：根据形状复杂度动态调整
	if points.size() <= target_count:
		return 0.0

	# 计算形状复杂度
	var shape_complexity = _analyze_shape_complexity(points)

	# 基础epsilon计算
	var total_distance = 0.0
	for i in range(points.size()):
		var j = (i + 1) % points.size()
		total_distance += points[i].distance_to(points[j])

	var avg_distance = total_distance / points.size()
	var reduction_ratio = float(target_count) / points.size()
	var base_epsilon = avg_distance * (1.0 - reduction_ratio)

	# 根据复杂度调整
	var complexity_factor = 1.0
	if shape_complexity.shape_irregularity > 20:
		complexity_factor = 0.7  # 复杂形状：稍微降低epsilon保留细节
	elif shape_complexity.shape_irregularity < 8:
		complexity_factor = 1.3  # 简单形状：可以增加epsilon获得更简洁结果

	# 加入随机因子，避免每次结果相同
	var random_factor = 0.8 + (trial_index % 5) * 0.1  # 0.8 ~ 1.2

	var final_epsilon = base_epsilon * complexity_factor * random_factor
	return max(final_epsilon, 0.1)

func _calculate_randomized_epsilon(points: PackedVector2Array, target_count: int) -> float:
	# 随机化epsilon计算：引入随机性探索不同解空间
	if points.size() <= target_count:
		return 0.0

	# 基础计算
	var total_distance = 0.0
	for i in range(points.size()):
		var j = (i + 1) % points.size()
		total_distance += points[i].distance_to(points[j])

	var avg_distance = total_distance / points.size()
	var reduction_ratio = float(target_count) / points.size()
	var base_epsilon = avg_distance * (1.0 - reduction_ratio)

	# 随机化因子：每次尝试不同的epsilon范围
	var random_variation = randf_range(0.5, 1.5)  # 50% ~ 150%的随机变化

	var final_epsilon = base_epsilon * random_variation
	return max(final_epsilon, 0.05)  # 最小epsilon设为0.05

func _enhanced_rdp_simplify(points: PackedVector2Array, epsilon: float) -> PackedVector2Array:
	# 增强版RDP：加入随机性避免局部最优
	if points.size() <= 2:
		return points

	var result = PackedVector2Array()
	result.append(points[0])

	var current_index = 0

	while current_index < points.size() - 2:
		var farthest_index = current_index + 1
		var max_distance = 0.0

		# 找到距离最大的点
		for i in range(current_index + 1, points.size()):
			var distance = _point_to_line_distance(points[i], points[current_index], points[points.size() - 1])
			if distance > max_distance:
				max_distance = distance
				farthest_index = i

		# 如果最大距离大于epsilon，保留这个点
		if max_distance > epsilon:
			result.append(points[farthest_index])
			current_index = farthest_index
		else:
			# 随机决定是否保留一个中间点，增加多样性
			if randf() < 0.3:  # 30%概率保留一个随机点
				var random_index = current_index + 1 + randi() % (points.size() - current_index - 1)
				if random_index < points.size() - 1:
					result.append(points[random_index])
			break

	result.append(points[points.size() - 1])
	return result
