#!/usr/bin/env python3
"""
数学优化核心算法
基于贪心策略的最大覆盖多边形生成
"""

import math
from typing import List, Tuple, Dict, Set

# 独立的数据结构定义
class Vector2:
    def __init__(self, x: float, y: float):
        self.x = x
        self.y = y

    def distance_to(self, other) -> float:
        return ((self.x - other.x)**2 + (self.y - other.y)**2)**0.5

    def __repr__(self):
        return f"Vector2({self.x}, {self.y})"

class MockGeometry2D:
    @staticmethod
    def is_point_in_polygon(point: Vector2, polygon: list) -> bool:
        if len(polygon) < 3:
            return False

        # 射线法判断点是否在多边形内
        inside = False
        j = len(polygon) - 1

        for i in range(len(polygon)):
            pi = polygon[i]
            pj = polygon[j]

            # 处理边界情况：点在边上
            if (point.x == pi.x and point.y == pi.y) or (point.x == pj.x and point.y == pj.y):
                return True  # 点在多边形边界上，算作内部

            # 检查射线是否与边相交
            if ((pi.y > point.y) != (pj.y > point.y)) and \
               (point.x < (pj.x - pi.x) * (point.y - pi.y) / (pj.y - pi.y) + pi.x):
                inside = not inside

            j = i

        return inside

class MathematicalOptimizationCore:
    """
    数学优化核心：最大化覆盖率的多边形生成算法

    问题建模：
    - 目标函数：maximize coverage_rate(polygon, original_points)
    - 约束条件：polygon.vertices_count == target_count
    - 优化策略：贪心算法 + 几何启发式
    """

    def __init__(self):
        self.coverage_cache = {}  # 缓存覆盖率计算结果

    def optimize_polygon_coverage(self,
                                original_points: List[Vector2],
                                target_vertex_count: int,
                                max_iterations: int = 10) -> List[Vector2]:
        """
        主要优化函数：生成最大覆盖率的多边形

        Args:
            original_points: 原始边界点集合
            target_vertex_count: 目标顶点数量
            max_iterations: 最大迭代次数

        Returns:
            优化后的顶点列表
        """

        print(f"🎯 开始数学优化：{len(original_points)}个原始点 → {target_vertex_count}个顶点")

        # 阶段1：几何特征分析
        features = self._analyze_geometric_features(original_points)

        # 设置原始点引用，用于特征点选择
        self._original_points = original_points

        # 阶段2：初始顶点选择（贪心策略）
        initial_vertices = self._greedy_initial_selection(original_points,
                                                        target_vertex_count,
                                                        features)

        # 阶段3：迭代优化
        optimized_vertices = self._iterative_refinement(initial_vertices,
                                                      original_points,
                                                      max_iterations)

        # 阶段4：最终调整
        final_vertices = self._final_optimization(optimized_vertices, original_points)

        return final_vertices

    def _analyze_geometric_features(self, points: List[Vector2]) -> Dict:
        """
        几何特征分析：识别形状的重要特征点

        Returns:
            包含角点、曲线段、直线段等特征的字典
        """
        features = {
            'corners': self._detect_corners(points),
            'curves': self._detect_curves(points),
            'lines': self._detect_lines(points),
            'density_map': self._compute_density_map(points),
            'bounding_box': self._compute_bounding_box(points)
        }

        print(f"📐 几何特征分析完成：")
        print(f"   - 角点数量：{len(features['corners'])}")
        print(f"   - 曲线段数量：{len(features['curves'])}")
        print(f"   - 直线段数量：{len(features['lines'])}")

        return features

    def _detect_corners(self, points: List[Vector2], angle_threshold: float = 120.0) -> List[Dict]:
        """
        角点检测：识别形状的尖锐转折点

        修复版：更保守的角点检测策略
        """
        corners = []

        # 计算角度的局部统计信息
        angles = []
        for i in range(len(points)):
            prev = points[(i - 1) % len(points)]
            curr = points[i]
            next_point = points[(i + 1) % len(points)]
            angle = self._calculate_angle(prev, curr, next_point)
            angles.append(abs(angle))

        # 计算角度的平均值和标准差
        if angles:
            avg_angle = sum(angles) / len(angles)
            variance = sum((a - avg_angle) ** 2 for a in angles) / len(angles)
            std_dev = variance ** 0.5

            # 更保守的动态阈值：平均值 + 2倍标准差
            dynamic_threshold = min(160.0, avg_angle + 2.0 * std_dev)

            # 确保阈值不低于90度（太低的阈值会检测到太多角点）
            dynamic_threshold = max(dynamic_threshold, 90.0)
        else:
            dynamic_threshold = 120.0

        print(f"    角点检测阈值: {dynamic_threshold:.1f}度 (平均角度: {avg_angle:.1f}度, 标准差: {std_dev:.1f}度)")

        for i in range(len(points)):
            prev = points[(i - 1) % len(points)]
            curr = points[i]
            next_point = points[(i + 1) % len(points)]

            angle = self._calculate_angle(prev, curr, next_point)
            abs_angle = abs(angle)

            # 使用更严格的阈值
            if abs_angle > dynamic_threshold:
                # 计算局部重要性（考虑邻域的平滑度）
                local_smoothness = self._calculate_local_smoothness(points, i, window_size=3)
                importance = (abs_angle / 180.0) * (1.0 - local_smoothness)

                corners.append({
                    'index': i,
                    'position': curr,
                    'angle': angle,
                    'importance': importance,
                    'local_smoothness': local_smoothness
                })

        # 按重要性排序
        corners.sort(key=lambda x: x['importance'], reverse=True)
        return corners

    def _detect_curves(self, points: List[Vector2], curvature_threshold: float = 0.1) -> List[Dict]:
        """
        曲线段检测：识别形状中的曲线区域

        数学原理：
        - 计算局部曲率
        - 曲率大于阈值认为是曲线段
        """
        curves = []

        for i in range(len(points)):
            # 计算三个连续点的曲率
            p1 = points[(i - 1) % len(points)]
            p2 = points[i]
            p3 = points[(i + 1) % len(points)]

            curvature = self._calculate_curvature(p1, p2, p3)

            if curvature > curvature_threshold:
                curves.append({
                    'index': i,
                    'position': p2,
                    'curvature': curvature,
                    'importance': curvature
                })

        curves.sort(key=lambda x: x['importance'], reverse=True)
        return curves

    def _detect_lines(self, points: List[Vector2], collinearity_threshold: float = 0.95) -> List[Dict]:
        """
        直线段检测：识别形状中的直线区域

        数学原理：
        - 计算三点共线程度
        - 共线程度大于阈值认为是直线段
        """
        lines = []

        for i in range(len(points)):
            p1 = points[(i - 1) % len(points)]
            p2 = points[i]
            p3 = points[(i + 1) % len(points)]

            collinearity = self._calculate_collinearity(p1, p2, p3)

            if collinearity > collinearity_threshold:
                lines.append({
                    'index': i,
                    'position': p2,
                    'collinearity': collinearity,
                    'importance': 1.0 - collinearity  # 直线段重要性较低
                })

        lines.sort(key=lambda x: x['importance'], reverse=True)
        return lines

    def _greedy_initial_selection(self,
                                original_points: List[Vector2],
                                target_count: int,
                                features: Dict) -> List[Vector2]:
        """
        贪心初始顶点选择

        策略：
        1. 强制选择最重要的几何特征点
        2. 贪心选择能覆盖最多新点的顶点位置
        """

        selected_vertices = []
        covered_points = set()

        # 阶段1：强制选择最重要的特征点 (30% 的顶点)
        feature_points = self._select_important_features(features, int(target_count * 0.3))
        selected_vertices.extend(feature_points)

        # 更新覆盖情况
        for vertex in selected_vertices:
            covered = self._get_points_covered_by_vertex(vertex, original_points, selected_vertices)
            covered_points.update(covered)

        print(f"🎯 特征点选择完成：{len(selected_vertices)}个顶点，覆盖{len(covered_points)}个点")

        # 阶段2：贪心选择剩余顶点
        remaining_count = target_count - len(selected_vertices)

        for _ in range(remaining_count):
            best_vertex = None
            best_coverage = 0

            # 尝试不同的候选顶点位置
            candidates = self._generate_vertex_candidates(original_points, covered_points)

            for candidate in candidates:
                # 计算这个候选顶点能带来的新增覆盖
                new_coverage = self._calculate_incremental_coverage(
                    candidate, original_points, covered_points, selected_vertices
                )

                if new_coverage > best_coverage:
                    best_coverage = new_coverage
                    best_vertex = candidate

            if best_vertex:
                selected_vertices.append(best_vertex)
                # 更新覆盖情况
                new_covered = self._get_points_covered_by_vertex(
                    best_vertex, original_points, selected_vertices
                )
                covered_points.update(new_covered)

        print(f"🎯 贪心选择完成：{len(selected_vertices)}个顶点，覆盖{len(covered_points)}个点")

        return selected_vertices

    def _select_important_features(self, features: Dict, count: int) -> List[Vector2]:
        """
        选择最重要的几何特征点

        修复版：确保至少选择指定数量的顶点
        """
        candidates = []

        # 策略1：优先选择最重要的角点
        corners_to_select = min(len(features['corners']), max(1, count // 2))
        print(f"    选择{corners_to_select}个角点特征")
        for corner in features['corners'][:corners_to_select]:
            candidates.append(corner['position'])

        # 策略2：选择曲线段的代表点
        curves_to_select = min(len(features['curves']), max(0, (count - len(candidates)) // 2))
        print(f"    选择{curves_to_select}个曲线特征")
        for curve in features['curves'][:curves_to_select]:
            candidates.append(curve['position'])

        # 策略3：从边界框角点补充
        bbox = features.get('bounding_box', {})
        if len(candidates) < count and bbox:
            bbox_corners = [
                Vector2(bbox['min_x'], bbox['min_y']),
                Vector2(bbox['max_x'], bbox['min_y']),
                Vector2(bbox['max_x'], bbox['max_y']),
                Vector2(bbox['min_x'], bbox['max_y'])
            ]

            print(f"    从边界框补充顶点")
            for corner in bbox_corners:
                if len(candidates) >= count:
                    break
                # 检查是否已经选择过类似的点
                too_close = False
                for c in candidates:
                    if c.distance_to(corner) < 10.0:
                        too_close = True
                        break
                if not too_close:
                    candidates.append(corner)

        # 策略4：从原始点中均匀选择剩余点
        if len(candidates) < count and hasattr(self, '_original_points') and self._original_points:
            remaining_count = count - len(candidates)
            step = max(1, len(self._original_points) // remaining_count)
            print(f"    从原始点均匀选择{remaining_count}个顶点 (步长:{step})")

            for i in range(0, len(self._original_points), step):
                if len(candidates) >= count:
                    break
                point = self._original_points[i]
                # 检查是否已经选择过附近的点
                too_close = False
                for c in candidates:
                    if c.distance_to(point) < 5.0:
                        too_close = True
                        break
                if not too_close:
                    candidates.append(point)

        # 确保至少有指定数量的点
        while len(candidates) < count and hasattr(self, '_original_points') and self._original_points:
            # 从原始点中随机选择
            for point in self._original_points:
                if len(candidates) >= count:
                    break
                too_close = False
                for c in candidates:
                    if c.distance_to(point) < 3.0:
                        too_close = True
                        break
                if not too_close:
                    candidates.append(point)

        print(f"    最终选择的特征点数量: {len(candidates)}")
        return candidates[:count]

    def _generate_vertex_candidates(self,
                                  original_points: List[Vector2],
                                  covered_points: Set[int]) -> List[Vector2]:
        """
        生成候选顶点位置

        改进版：确保有足够的候选点
        """
        candidates = []

        # 从未覆盖的点中选择一部分作为候选
        uncovered_indices = [i for i in range(len(original_points)) if i not in covered_points]

        if uncovered_indices:
            # 选择更多的候选点
            sample_size = min(50, len(uncovered_indices))  # 从20增加到50
            step = max(1, len(uncovered_indices) // sample_size)
            for i in range(0, len(uncovered_indices), step):
                idx = uncovered_indices[i]
                candidates.append(original_points[idx])

        # 如果没有未覆盖的点，从所有点中选择
        if not candidates:
            sample_size = min(50, len(original_points))
            step = max(1, len(original_points) // sample_size)
            for i in range(0, len(original_points), step):
                candidates.append(original_points[i])

        # 确保至少有几个候选点
        if len(candidates) < 5:
            # 添加几何中心
            center = self._find_geometric_center(original_points)
            if center:
                candidates.append(center)

            # 添加边界框的角点
            bbox = self._compute_bounding_box(original_points)
            candidates.extend([
                Vector2(bbox['min_x'], bbox['min_y']),
                Vector2(bbox['max_x'], bbox['min_y']),
                Vector2(bbox['max_x'], bbox['max_y']),
                Vector2(bbox['min_x'], bbox['max_y'])
            ])

        return candidates

    def _calculate_incremental_coverage(self,
                                      candidate: Vector2,
                                      original_points: List[Vector2],
                                      covered_points: Set[int],
                                      existing_vertices: List[Vector2]) -> int:
        """
        计算候选顶点能带来的新增覆盖点数

        这是贪心算法的核心：选择能覆盖最多新点的顶点
        """
        # 创建临时多边形（包含现有顶点+候选顶点）
        temp_polygon = existing_vertices + [candidate]

        # 计算临时多边形覆盖的点
        temp_covered = set()
        for i, point in enumerate(original_points):
            if MockGeometry2D.is_point_in_polygon(point, temp_polygon):
                temp_covered.add(i)

        # 计算新增覆盖的点数
        new_coverage = len(temp_covered - covered_points)

        return new_coverage

    def _iterative_refinement(self,
                            vertices: List[Vector2],
                            original_points: List[Vector2],
                            max_iterations: int) -> List[Vector2]:
        """
        迭代优化：多策略迭代优化提升覆盖率
        """
        current_vertices = vertices.copy()

        # 确保顶点数量至少为3个才能构成多边形
        target_count = len(vertices)
        if len(current_vertices) < 3:
            print(f"    顶点数不足({len(current_vertices)})，无法构成多边形，跳过迭代优化")
            return current_vertices

        best_coverage = self._calculate_coverage_rate(current_vertices, original_points)
        best_vertices = current_vertices.copy()

        print(".2f")

        # 策略1：局部邻域搜索
        current_vertices = self._local_neighborhood_search(
            current_vertices, original_points, max_iterations//2
        )

        # 策略2：边界点吸引
        current_vertices = self._boundary_attraction_optimization(
            current_vertices, original_points, max_iterations//2
        )

        # 检查最终结果
        final_coverage = self._calculate_coverage_rate(current_vertices, original_points)
        if final_coverage > best_coverage:
            best_coverage = final_coverage
            best_vertices = current_vertices.copy()

        print(".2f")
        return best_vertices

    def _local_neighborhood_search(self,
                                 vertices: List[Vector2],
                                 original_points: List[Vector2],
                                 max_iterations: int) -> List[Vector2]:
        """
        局部邻域搜索：微调顶点位置
        """
        current_vertices = vertices.copy()
        best_coverage = self._calculate_coverage_rate(current_vertices, original_points)

        for iteration in range(max_iterations):
            improved = False

            for i, vertex in enumerate(current_vertices):
                # 生成智能邻域点
                neighbors = self._generate_smart_neighbors(vertex, original_points, current_vertices)

                for neighbor in neighbors:
                    temp_vertices = current_vertices.copy()
                    temp_vertices[i] = neighbor

                    new_coverage = self._calculate_coverage_rate(temp_vertices, original_points)

                    if new_coverage > best_coverage:
                        best_coverage = new_coverage
                        current_vertices = temp_vertices.copy()
                        improved = True

            if not improved:
                break

        return current_vertices

    def _boundary_attraction_optimization(self,
                                        vertices: List[Vector2],
                                        original_points: List[Vector2],
                                        max_iterations: int) -> List[Vector2]:
        """
        边界点吸引优化：向未覆盖的边界点移动
        """
        current_vertices = vertices.copy()

        for iteration in range(max_iterations):
            # 找到未覆盖的边界点
            uncovered_points = self._find_uncovered_boundary_points(
                current_vertices, original_points
            )

            if not uncovered_points:
                break  # 所有点都已覆盖

            # 计算每个顶点的吸引力和排斥力
            forces = []
            for vertex in current_vertices:
                attraction = self._calculate_attraction_force(vertex, uncovered_points)
                repulsion = self._calculate_repulsion_force(vertex, current_vertices)
                net_force = Vector2(
                    attraction.x + repulsion.x,
                    attraction.y + repulsion.y
                )
                forces.append(net_force)

            # 应用力更新顶点位置
            new_vertices = []
            for i, vertex in enumerate(current_vertices):
                # 限制移动距离
                force = forces[i]
                max_move = 5.0  # 最大移动距离
                move_distance = min(max_move, force.distance_to(Vector2(0, 0)))

                if move_distance > 0.1:  # 最小移动阈值
                    direction = Vector2(force.x / force.distance_to(Vector2(0, 0)),
                                      force.y / force.distance_to(Vector2(0, 0)))
                    new_vertex = Vector2(
                        vertex.x + direction.x * move_distance,
                        vertex.y + direction.y * move_distance
                    )
                    new_vertices.append(new_vertex)
                else:
                    new_vertices.append(vertex)

            current_vertices = new_vertices

        return current_vertices

    def _generate_smart_neighbors(self,
                                vertex: Vector2,
                                original_points: List[Vector2],
                                existing_vertices: List[Vector2]) -> List[Vector2]:
        """
        生成智能邻域点：基于几何特征的邻域搜索
        """
        neighbors = []
        step_sizes = [1.0, 2.0, 3.0]  # 不同的步长

        # 基础8方向移动
        for step in step_sizes:
            for dx in [-step, 0, step]:
                for dy in [-step, 0, step]:
                    if dx == 0 and dy == 0:
                        continue
                    neighbor = Vector2(vertex.x + dx, vertex.y + dy)

                    # 检查是否与其他顶点太近
                    too_close = any(n.distance_to(neighbor) < step * 0.5 for n in existing_vertices if n != vertex)
                    if not too_close:
                        neighbors.append(neighbor)

        # 向最近的未覆盖点移动
        uncovered = self._find_uncovered_boundary_points(existing_vertices, original_points)
        if uncovered:
            nearest_uncovered = min(uncovered, key=lambda p: vertex.distance_to(p))
            direction = Vector2(
                nearest_uncovered.x - vertex.x,
                nearest_uncovered.y - vertex.y
            )
            distance = direction.distance_to(Vector2(0, 0))
            if distance > 0:
                direction = Vector2(direction.x / distance, direction.y / distance)
                for factor in [0.3, 0.6, 1.0]:
                    neighbor = Vector2(
                        vertex.x + direction.x * factor * 5.0,
                        vertex.y + direction.y * factor * 5.0
                    )
                    neighbors.append(neighbor)

        return neighbors[:20]  # 限制邻域大小

    def _find_uncovered_boundary_points(self,
                                      vertices: List[Vector2],
                                      original_points: List[Vector2]) -> List[Vector2]:
        """
        找到未被当前多边形覆盖的边界点
        """
        uncovered = []
        for point in original_points:
            if not MockGeometry2D.is_point_in_polygon(point, vertices):
                uncovered.append(point)
        return uncovered

    def _calculate_attraction_force(self,
                                  vertex: Vector2,
                                  uncovered_points: List[Vector2]) -> Vector2:
        """
        计算吸引力的合力（指向未覆盖点）
        """
        if not uncovered_points:
            return Vector2(0, 0)

        total_force = Vector2(0, 0)
        for point in uncovered_points:
            direction = Vector2(point.x - vertex.x, point.y - vertex.y)
            distance = direction.distance_to(Vector2(0, 0))

            if distance > 0:
                # 吸引力与距离成反比
                force_magnitude = 1.0 / (distance + 1.0)
                force = Vector2(
                    direction.x / distance * force_magnitude,
                    direction.y / distance * force_magnitude
                )
                total_force = Vector2(
                    total_force.x + force.x,
                    total_force.y + force.y
                )

        return total_force

    def _calculate_repulsion_force(self,
                                 vertex: Vector2,
                                 all_vertices: List[Vector2]) -> Vector2:
        """
        计算排斥力的合力（远离其他顶点）
        """
        total_force = Vector2(0, 0)
        for other_vertex in all_vertices:
            if other_vertex == vertex:
                continue

            direction = Vector2(vertex.x - other_vertex.x, vertex.y - other_vertex.y)
            distance = direction.distance_to(Vector2(0, 0))

            if distance > 0:
                # 排斥力与距离平方成反比
                force_magnitude = 0.5 / (distance * distance + 1.0)
                force = Vector2(
                    direction.x / distance * force_magnitude,
                    direction.y / distance * force_magnitude
                )
                total_force = Vector2(
                    total_force.x + force.x,
                    total_force.y + force.y
                )

        return total_force

    def _final_optimization(self, vertices: List[Vector2], original_points: List[Vector2]) -> List[Vector2]:
        """
        最终优化：确保多边形是有效的简单多边形
        """
        # 按角度排序顶点（确保逆时针或顺时针顺序）
        center = self._find_geometric_center(vertices)
        sorted_vertices = sorted(vertices,
                               key=lambda v: math.atan2(v.y - center.y, v.x - center.x))

        return sorted_vertices

    # ===== 几何计算辅助函数 =====

    def _calculate_angle(self, p1: Vector2, p2: Vector2, p3: Vector2) -> float:
        """计算三点形成的夹角"""
        v1 = Vector2(p1.x - p2.x, p1.y - p2.y)
        v2 = Vector2(p3.x - p2.x, p3.y - p2.y)

        dot = v1.x * v2.x + v1.y * v2.y
        det = v1.x * v2.y - v1.y * v2.x

        angle = math.degrees(math.atan2(det, dot))
        return angle

    def _calculate_curvature(self, p1: Vector2, p2: Vector2, p3: Vector2) -> float:
        """计算三点的曲率"""
        # 使用简单的方法：计算偏离直线的程度
        distance = self._point_to_line_distance(p2, p1, p3)
        return distance

    def _calculate_collinearity(self, p1: Vector2, p2: Vector2, p3: Vector2) -> float:
        """计算三点共线程度 (0-1, 1表示完全共线)"""
        distance = self._point_to_line_distance(p2, p1, p3)
        line_length = p1.distance_to(p3)
        return 1.0 - min(distance / (line_length + 1e-6), 1.0)

    def _calculate_local_smoothness(self, points: List[Vector2], index: int, window_size: int = 3) -> float:
        """
        计算局部平滑度：衡量点的邻域平滑程度
        返回值：0-1，1表示非常平滑
        """
        if len(points) < window_size:
            return 0.5

        # 收集邻域点的角度变化
        angles = []
        for i in range(-window_size//2, window_size//2 + 1):
            if i == 0:
                continue
            idx = (index + i) % len(points)
            prev_idx = (idx - 1) % len(points)
            next_idx = (idx + 1) % len(points)

            prev = points[prev_idx]
            curr = points[idx]
            next_point = points[next_idx]

            angle = self._calculate_angle(prev, curr, next_point)
            angles.append(abs(angle))

        if not angles:
            return 0.5

        # 计算角度变化的标准差（越小表示越平滑）
        avg_angle = sum(angles) / len(angles)
        variance = sum((a - avg_angle) ** 2 for a in angles) / len(angles)

        # 归一化平滑度（标准差越大，平滑度越低）
        max_expected_variance = 1000.0  # 经验值
        smoothness = 1.0 - min(variance / max_expected_variance, 1.0)

        return smoothness

    def _point_to_line_distance(self, point: Vector2, line_start: Vector2, line_end: Vector2) -> float:
        """计算点到直线的距离"""
        line_vec = Vector2(line_end.x - line_start.x, line_end.y - line_start.y)
        point_vec = Vector2(point.x - line_start.x, point.y - line_start.y)

        line_length = line_vec.distance_to(Vector2(0, 0))
        if line_length == 0:
            return point_vec.distance_to(Vector2(0, 0))

        projection = (point_vec.x * line_vec.x + point_vec.y * line_vec.y) / (line_length * line_length)
        closest_point = Vector2(
            line_start.x + line_vec.x * min(max(projection, 0), 1),
            line_start.y + line_vec.y * min(max(projection, 0), 1)
        )

        return point.distance_to(closest_point)

    def _find_geometric_center(self, points: List[Vector2]) -> Vector2:
        """计算几何中心"""
        if not points:
            return Vector2(0, 0)

        sum_x = sum(p.x for p in points)
        sum_y = sum(p.y for p in points)

        return Vector2(sum_x / len(points), sum_y / len(points))

    def _compute_density_map(self, points: List[Vector2]) -> Dict:
        """计算点密度分布"""
        # 简化的密度计算
        return {'high_density_regions': []}

    def _compute_bounding_box(self, points: List[Vector2]) -> Dict:
        """计算边界框"""
        if not points:
            return {'min_x': 0, 'max_x': 0, 'min_y': 0, 'max_y': 0}

        min_x = min(p.x for p in points)
        max_x = max(p.x for p in points)
        min_y = min(p.y for p in points)
        max_y = max(p.y for p in points)

        return {
            'min_x': min_x, 'max_x': max_x,
            'min_y': min_y, 'max_y': max_y,
            'width': max_x - min_x,
            'height': max_y - min_y
        }

    def _select_from_high_density(self, density_map: Dict) -> Vector2:
        """从高密度区域选择点"""
        # 简化的实现
        return None

    def _get_points_covered_by_vertex(self,
                                    vertex: Vector2,
                                    original_points: List[Vector2],
                                    existing_vertices: List[Vector2]) -> Set[int]:
        """获取单个顶点覆盖的点（临时多边形）"""
        temp_polygon = existing_vertices + [vertex]
        covered = set()

        for i, point in enumerate(original_points):
            if MockGeometry2D.is_point_in_polygon(point, temp_polygon):
                covered.add(i)

        return covered

    def _generate_vertex_neighbors(self, vertex: Vector2, original_points: List[Vector2]) -> List[Vector2]:
        """生成顶点的邻域点用于局部搜索"""
        neighbors = []
        step = 2.0  # 移动步长

        # 生成8个方向的邻域点
        for dx in [-step, 0, step]:
            for dy in [-step, 0, step]:
                if dx == 0 and dy == 0:
                    continue
                neighbor = Vector2(vertex.x + dx, vertex.y + dy)
                neighbors.append(neighbor)

        return neighbors

    def _calculate_coverage_rate(self, polygon: List[Vector2], original_points: List[Vector2]) -> float:
        """计算覆盖率"""
        if not original_points:
            return 0.0

        if len(polygon) < 3:
            print(f"    多边形顶点数不足: {len(polygon)} < 3")
            return 0.0

        covered_count = 0
        for point in original_points:
            if MockGeometry2D.is_point_in_polygon(point, polygon):
                covered_count += 1

        coverage = covered_count / len(original_points)
        return coverage

# 独立测试函数
def demo_mathematical_optimization():
    """演示数学优化算法的基本功能"""
    print("🎯 数学优化算法核心演示")
    print("=" * 50)

    # 创建简单的测试数据
    optimizer = MathematicalOptimizationCore()

    # 创建一个简单的矩形边界点
    boundary_points = [
        Vector2(0, 0), Vector2(10, 0), Vector2(10, 10), Vector2(0, 10),
        Vector2(1, 1), Vector2(9, 1), Vector2(9, 9), Vector2(1, 9)
    ]

    print(f"测试边界点数量: {len(boundary_points)}")
    print(f"边界点坐标: {[(p.x, p.y) for p in boundary_points[:4]]}")

    # 测试不同顶点数的优化
    for vertex_count in [4, 6, 8]:
        print(f"\n🎯 目标顶点数: {vertex_count}")

        import time
        start_time = time.time()
        result = optimizer.optimize_polygon_coverage(boundary_points, vertex_count)
        end_time = time.time()

        print(f"优化结果顶点数: {len(result)}")
        print(f"优化后顶点: {[(round(p.x, 1), round(p.y, 1)) for p in result]}")
        print(".2f")

if __name__ == "__main__":
    demo_mathematical_optimization()
