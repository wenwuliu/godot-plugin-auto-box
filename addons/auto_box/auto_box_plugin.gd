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

	# 创建CollisionPolygon2D
	var collision_polygon = CollisionPolygon2D.new()
	collision_polygon.polygon = polygon_points

	# 添加到Sprite2D节点下
	sprite.add_child(collision_polygon)
	collision_polygon.owner = get_editor_interface().get_edited_scene_root()

	print("Collision box generated successfully with %d vertices" % vertex_count)

func _analyze_image_bounds(image: Image) -> PackedVector2Array:
	# 收集所有非透明像素的边界点
	var boundary_points = PackedVector2Array()

	image.lock()

	# 找到所有非透明像素的轮廓点
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var pixel = image.get_pixel(x, y)
			if pixel.a > 0.1:  # 透明度阈值
				# 检查是否是边界像素（周围有透明像素）
				var is_boundary = false
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						if dx == 0 and dy == 0:
							continue
						var nx = x + dx
						var ny = y + dy
						if nx >= 0 and nx < image.get_width() and ny >= 0 and ny < image.get_height():
							var neighbor_pixel = image.get_pixel(nx, ny)
							if neighbor_pixel.a <= 0.1:
								is_boundary = true
								break
					if is_boundary:
						break

				if is_boundary:
					boundary_points.append(Vector2(x, y))

	image.unlock()

	return boundary_points

func _generate_polygon(boundary_points: PackedVector2Array, vertex_count: int) -> PackedVector2Array:
	# MVP版本：基于边界点生成简化多边形
	if boundary_points.is_empty():
		return PackedVector2Array()

	# 计算边界点的质心
	var centroid = Vector2.ZERO
	for point in boundary_points:
		centroid += point
	centroid /= boundary_points.size()

	# 计算每个边界点到质心的距离和角度
	var points_with_angles = []
	for point in boundary_points:
		var direction = point - centroid
		var angle = atan2(direction.y, direction.x)
		var distance = direction.length()
		points_with_angles.append({
			"point": point,
			"angle": angle,
			"distance": distance
		})

	# 按角度排序
	points_with_angles.sort_custom(func(a, b): return a.angle < b.angle)

	# 简化：选择等角度间隔的点
	var simplified_points = PackedVector2Array()
	var angle_step = (2 * PI) / vertex_count

	for i in range(vertex_count):
		var target_angle = i * angle_step - PI  # 从-PI开始
		var best_point = null
		var min_angle_diff = INF

		# 找到最接近目标角度的点
		for point_data in points_with_angles:
			var angle_diff = abs(point_data.angle - target_angle)
			angle_diff = min(angle_diff, 2 * PI - angle_diff)  # 处理角度环绕

			if angle_diff < min_angle_diff:
				min_angle_diff = angle_diff
				best_point = point_data

		if best_point:
			simplified_points.append(best_point.point)

	return simplified_points
