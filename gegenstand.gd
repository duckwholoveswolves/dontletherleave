@tool
class_name Gegenstand
extends Node3D
## Alles, was in einem Level steht. Im Godot-Editor einfach verschieben:
## Die Position rastet automatisch auf das 8x8-Feld ein.
## "Position" ist immer die linke obere Zelle des Gegenstands.

## BEWEIS: etwas, das der Vater aufheben und ihr zeigen kann (gewinnt das Level).
## REQUISIT: etwas, das der Vater aufheben kann (z. B. der Revolver auf dem Schrank).
## LEGO: Legosteine auf dem Boden. Nur Kinder (Mädchen) können darauf stehen bleiben.
enum Art { MOEBEL, ERINNERUNG, TUER, MUTTER, VATER, KOFFER, MAEDCHEN, BABY, BEWEIS, REQUISIT, LEGO }

@export var art: Art = Art.MOEBEL:
	set(v):
		art = v
		_neu_bauen()
@export var titel: String = "Möbelstück"
@export_multiline var text: String = ""
## Nur für Möbel: Grösse in Zellen (Breite, Tiefe).
@export var groesse: Vector2i = Vector2i(1, 1):
	set(v):
		groesse = Vector2i(maxi(v.x, 1), maxi(v.y, 1))
		_neu_bauen()
@export var hoehe: float = 0.5:
	set(v):
		hoehe = v
		_neu_bauen()
@export var farbe: Color = Color(0.45, 0.3, 0.18):
	set(v):
		farbe = v
		_neu_bauen()
## Möbel, die nicht blockieren, sind z. B. Teppiche.
@export var blockiert: bool = true
## Wie hoch der Gegenstand über dem Boden steht, z. B. 0.75 für ein Baby auf dem Wickeltisch.
@export var steht_auf: float = 0.0:
	set(v):
		steht_auf = v
		_neu_bauen()
## Optional: eigenes 3D-Modell statt der Platzhalter.
@export var modell: PackedScene:
	set(v):
		modell = v
		_neu_bauen()
## Skalierung des Modells (x, y, z), z. B. um ein Sofa auf 3x1 Felder anzupassen.
@export var modell_skalierung: Vector3 = Vector3.ONE:
	set(v):
		modell_skalierung = v
		_neu_bauen()
## Drehung des Modells um die senkrechte Achse in Grad.
@export var modell_drehung: float = 0.0:
	set(v):
		modell_drehung = v
		_neu_bauen()
## Optional: eigenes Bild für Figuren und Koffer (sonst das Standardbild der Art).
@export var bild: Texture2D:
	set(v):
		bild = v
		_neu_bauen()
## Höhe des Bildes im Spiel in Feldern (0 = Standardhöhe der Art).
@export var bild_hoehe: float = 0.0:
	set(v):
		bild_hoehe = v
		_neu_bauen()

var _letzte_zelle := Vector2i(-99, -99)


func _ready() -> void:
	set_process(Engine.is_editor_hint())
	_neu_bauen()


func _process(_delta: float) -> void:
	# Nur im Editor: auf das Raster einrasten.
	var c := Raster.world_to_cell(position)
	c = Vector2i(clampi(c.x, 0, Raster.N - 1), clampi(c.y, 0, Raster.N - 1))
	var ziel := Raster.cell_to_world(c)
	if not position.is_equal_approx(ziel):
		position = ziel
	if c != _letzte_zelle:
		_letzte_zelle = c
		if art == Art.TUER:
			_neu_bauen()


func zelle() -> Vector2i:
	return Raster.world_to_cell(position)


func felder() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var z := zelle()
	for x in groesse.x:
		for y in groesse.y:
			out.append(z + Vector2i(x, y))
	return out


func setze_schatten(an: bool) -> void:
	var s := get_node_or_null("Aussehen/Schatten")
	if s:
		(s as Node3D).visible = an


func _standard_bild() -> Array:
	match art:
		Art.VATER:
			return ["res://bilder/vater.png", 1.4]
		Art.MUTTER:
			return ["res://bilder/mutter.png", 1.05]
		Art.MAEDCHEN:
			return ["res://bilder/maedchen.png", 1.05]
		Art.BABY:
			return ["res://bilder/baby.png", 0.65]
		Art.KOFFER:
			return ["res://bilder/koffer.png", 0.5]
		Art.REQUISIT:
			return ["res://bilder/revolver.png", 0.3]
	return ["", 0.0]


func _neu_bauen() -> void:
	if not is_inside_tree():
		return
	var alt := get_node_or_null("Aussehen")
	if alt:
		remove_child(alt)
		alt.queue_free()
	var a := Node3D.new()
	a.name = "Aussehen"
	add_child(a)
	a.position = Vector3((groesse.x - 1) / 2.0, steht_auf, (groesse.y - 1) / 2.0)
	if modell:
		a.scale = modell_skalierung
		a.rotation_degrees.y = modell_drehung
		a.add_child(modell.instantiate())
		return
	match art:
		Art.MOEBEL:
			Raster.box(a, Vector3(groesse.x - 0.08, hoehe, groesse.y - 0.08), Vector3(0, hoehe / 2.0, 0), farbe)
		Art.ERINNERUNG, Art.BEWEIS:
			Raster.box(a, Vector3(0.38, 0.03, 0.30), Vector3(0, 0.015, 0), farbe)
			Raster.box(a, Vector3(0.32, 0.034, 0.24), Vector3(0, 0.02, 0), Color(0.85, 0.8, 0.6))
			var ring := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.9, 0.02, 0.9)
			ring.mesh = bm
			var ringfarbe := Color(1.0, 0.85, 0.3) if art == Art.ERINNERUNG else Color(0.5, 0.9, 1.0)
			ring.material_override = Raster.mat(ringfarbe, 0.3, true)
			ring.position = Vector3(0, 0.03, 0)
			a.add_child(ring)
		Art.TUER:
			_tuer_bauen(a)
		Art.LEGO:
			_lego_bauen(a)
		Art.MUTTER, Art.VATER, Art.KOFFER, Art.MAEDCHEN, Art.BABY, Art.REQUISIT:
			_sprite_bauen(a)


func _sprite_bauen(a: Node3D) -> void:
	var info := _standard_bild()
	var pfad: String = info[0]
	var h: float = bild_hoehe if bild_hoehe > 0.0 else float(info[1])
	var tex: Texture2D = bild
	if tex == null and pfad != "" and ResourceLoader.exists(pfad):
		tex = load(pfad) as Texture2D
	var liegend := art == Art.BABY and steht_auf > 0.0 and bild == null \
			and ResourceLoader.exists("res://bilder/baby_liegend.png")
	if liegend:
		tex = load("res://bilder/baby_liegend.png") as Texture2D

	# weicher Schatten unter den Füßen
	var schatten := MeshInstance3D.new()
	schatten.name = "Schatten"
	var cy := CylinderMesh.new()
	cy.top_radius = 0.26 if art != Art.KOFFER else 0.3
	cy.bottom_radius = cy.top_radius
	cy.height = 0.01
	schatten.mesh = cy
	schatten.material_override = Raster.mat(Color(0, 0, 0), 0.35, true)
	schatten.position = Vector3(0, 0.02, 0)
	schatten.visible = steht_auf <= 0.0
	a.add_child(schatten)

	if tex == null:
		# Ersatz, falls das Bild fehlt
		Raster.box(a, Vector3(0.4, h, 0.3), Vector3(0, h / 2.0, 0), Color(0.8, 0.3, 0.4))
		return
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.pixel_size = h / float(tex.get_height())
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sp.position = Vector3(0, h / 2.0, 0)
	if liegend:
		# Das Baby liegt waagerecht auf dem Möbel (Bild um 90 Grad gedreht, Kopf links).
		sp.pixel_size = h / float(tex.get_width())
		sp.position = Vector3(0, tex.get_height() * sp.pixel_size / 2.0 + 0.03, 0)
	a.add_child(sp)


func _lego_bauen(a: Node3D) -> void:
	# rot markiertes Feld mit ein paar bunten Steinen
	var feld := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.92, 0.02, 0.92)
	feld.mesh = bm
	feld.material_override = Raster.mat(Color(1.0, 0.3, 0.2), 0.28, true)
	feld.position = Vector3(0, 0.02, 0)
	a.add_child(feld)
	var rot := Color(0.85, 0.12, 0.1)
	var gelb := Color(0.95, 0.8, 0.1)
	var blau := Color(0.15, 0.35, 0.85)
	Raster.box(a, Vector3(0.34, 0.14, 0.2), Vector3(-0.16, 0.07, 0.12), rot)
	Raster.box(a, Vector3(0.07, 0.04, 0.07), Vector3(-0.26, 0.16, 0.12), rot)
	Raster.box(a, Vector3(0.07, 0.04, 0.07), Vector3(-0.06, 0.16, 0.12), rot)
	Raster.box(a, Vector3(0.2, 0.11, 0.2), Vector3(0.2, 0.055, -0.1), gelb)
	Raster.box(a, Vector3(0.07, 0.04, 0.07), Vector3(0.2, 0.13, -0.1), gelb)
	Raster.box(a, Vector3(0.3, 0.08, 0.14), Vector3(-0.08, 0.04, -0.3), blau)
	Raster.box(a, Vector3(0.07, 0.04, 0.07), Vector3(-0.15, 0.1, -0.3), blau)
	Raster.box(a, Vector3(0.07, 0.04, 0.07), Vector3(0.0, 0.1, -0.3), blau)


func _tuer_bauen(a: Node3D) -> void:
	var dunkel := farbe.darkened(0.35)
	Raster.box(a, Vector3(0.7, 0.02, 0.7), Vector3(0, 0.01, 0), Color(0.5, 0.2, 0.2))
	if zelle().x == 0 and zelle().y != 0:
		# Tür in der linken Wand
		Raster.box(a, Vector3(0.1, 1.7, 0.96), Vector3(-0.45, 0.85, 0), dunkel)
		Raster.box(a, Vector3(0.06, 1.58, 0.78), Vector3(-0.42, 0.79, 0), farbe)
		Raster.box(a, Vector3(0.06, 0.06, 0.06), Vector3(-0.37, 0.8, 0.28), Color(0.9, 0.75, 0.3))
	else:
		# Tür in der Rückwand
		Raster.box(a, Vector3(0.96, 1.7, 0.1), Vector3(0, 0.85, -0.45), dunkel)
		Raster.box(a, Vector3(0.78, 1.58, 0.06), Vector3(0, 0.79, -0.42), farbe)
		Raster.box(a, Vector3(0.06, 0.06, 0.06), Vector3(0.28, 0.8, -0.37), Color(0.9, 0.75, 0.3))
