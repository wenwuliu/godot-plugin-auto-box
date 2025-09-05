@tool
extends ConfirmationDialog

signal vertex_count_selected(vertex_count: int)

@onready var vertex_option_button: OptionButton = $VBoxContainer/VertexOptionButton

func _ready():
	title = "Auto Collision Box"
	size = Vector2(300, 120)

	# 创建UI元素
	var vbox = VBoxContainer.new()
	add_child(vbox)

	var label = Label.new()
	label.text = "选择碰撞盒顶点数:"
	vbox.add_child(label)

	vertex_option_button = OptionButton.new()
	vertex_option_button.add_item("4个顶点", 4)
	vertex_option_button.add_item("6个顶点", 6)
	vertex_option_button.add_item("8个顶点", 8)
	vertex_option_button.add_item("12个顶点", 12)
	vertex_option_button.add_item("16个顶点", 16)
	vertex_option_button.select(2)  # 默认选择8个顶点
	vbox.add_child(vertex_option_button)

	var separator = HSeparator.new()
	vbox.add_child(separator)

	var info_label = Label.new()
	info_label.text = "插件将自动分析Sprite2D的像素边界\n并生成相应顶点数的碰撞多边形"
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(info_label)

func get_selected_vertex_count() -> int:
	if vertex_option_button:
		return vertex_option_button.get_selected_id()
	return 8  # 默认值

func _on_confirmed():
	var vertex_count = get_selected_vertex_count()
	vertex_count_selected.emit(vertex_count)
