# Auto Collision Box - Godot插件

自动为Sprite2D节点生成碰撞盒的Godot编辑器插件。

## 功能特点

- 自动分析Sprite2D纹理的像素边界
- 支持多种顶点数选择（4、6、8、12、16）
- 基于实际像素形状生成优化碰撞多边形
- 一键添加到Sprite2D节点下

## 安装使用

1. 将 `addons/auto_box/` 文件夹复制到你的Godot项目中
2. 在Godot编辑器中启用插件：项目 → 项目设置 → 插件 → 启用 "Auto Collision Box"
3. 在场景中创建一个Sprite2D节点并为其设置纹理
4. 选中Sprite2D节点
5. 点击编辑器工具栏中的 "Auto Box" 按钮
6. 选择期望的顶点数
7. 点击确认，插件将自动生成并添加CollisionPolygon2D节点

## 测试

打开 `test_scene.tscn` 文件，选中Sprite2D节点，然后使用插件生成碰撞盒。

## 技术实现

- **图像分析**：遍历像素检测非透明边界点
- **多边形生成**：基于质心角度分布进行顶点选择
- **编辑器集成**：使用Godot EditorPlugin API

## MVP版本限制

- 仅支持简单形状的边界检测
- 多边形简化算法较为基础
- 无实时预览功能
- 不支持撤销操作

后续版本将优化这些功能。
