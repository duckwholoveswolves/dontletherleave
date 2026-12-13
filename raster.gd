class_name Raster
extends RefCounted
## Gemeinsame Rasterfunktionen. Das Feld ist 8x8, jede Zelle ist 1x1 gross.
## Zelle (0,0) liegt hinten links, x läuft nach rechts, y nach vorne.

const N := 8


static func cell_to_world(c: Vector2i) -> Vector3:
	return Vector3(c.x - (N - 1) / 2.0, 0.0, c.y - (N - 1) / 2.0)


static func world_to_cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x + N / 2.0), floori(p.z + N / 2.0))


static func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.x < N and c.y >= 0 and c.y < N


static func mat(color: Color, alpha: float = 1.0, unshaded: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func box(parent: Node, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat(color)
	mi.position = pos
	parent.add_child(mi)
	return mi
