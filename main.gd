extends Node3D
## "Lass sie nicht gehen": Die Mutter holt erst ihren Koffer und läuft dann zur Tür.
## Ihr nächster Zug ist zu sehen. Du steuerst Vater, Mädchen und Baby und hältst sie auf.

const RICHTUNGEN := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const SCHREI_RADIUS := 3.0
const KEIN_FELD := Vector2i(-1, -1)


class Blase extends PanelContainer:
	var tail_rechts := false   # Spitze am rechten Rand (Figur steht rechts von der Blase)

	func _draw() -> void:
		var y := size.y - 20.0
		var pts := PackedVector2Array()
		if tail_rechts:
			var x := size.x
			pts = PackedVector2Array([Vector2(x - 2, y - 8), Vector2(x + 16, y + 12), Vector2(x - 2, y + 8)])
		else:
			pts = PackedVector2Array([Vector2(2, y - 8), Vector2(-16, y + 12), Vector2(2, y + 8)])
		draw_colored_polygon(pts, Color(1, 1, 1))


class FotoPlatzhalter extends Control:
	## Einfaches gezeichnetes Foto, solange dem Beweis kein eigenes Bild zugewiesen ist.
	var himmel := Color(0.5, 0.7, 0.9)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(0, 0, w, h), himmel.lightened(0.35))
		draw_circle(Vector2(w * 0.82, h * 0.2), h * 0.1, Color(1.0, 0.9, 0.5))
		draw_colored_polygon(PackedVector2Array([Vector2(0, h), Vector2(0, h * 0.62), Vector2(w * 0.3, h * 0.5),
				Vector2(w * 0.6, h * 0.66), Vector2(w * 0.85, h * 0.55), Vector2(w, h * 0.65), Vector2(w, h)]), Color(0.45, 0.65, 0.4))
		for fx: float in [0.4, 0.55]:
			var x: float = w * fx
			draw_circle(Vector2(x, h * 0.58), h * 0.045, Color(0.25, 0.2, 0.2))
			draw_rect(Rect2(x - h * 0.04, h * 0.63, h * 0.08, h * 0.2), Color(0.3, 0.3, 0.4 if fx < 0.5 else 0.5))


class Figur:
	var name := ""
	var node: Gegenstand
	var cell := Vector2i.ZERO
	var tempo := 0
	var move_left := 0
	var aktion_frei := true
	var bei_mutter := false   # Mädchen: klammert sich an ihre Beine
	var getragen := false     # Baby: Vater trägt es


## Alle Level in Reihenfolge (im Godot-Editor im Main-Knoten eintragen).
@export var levels: Array[PackedScene] = []

var cam: Camera3D
var level: Level
var level_nr := 0

var sie: Gegenstand
var sie_cell := Vector2i.ZERO
var tuer: Gegenstand
var tuer_cell := Vector2i.ZERO
var koffer: Gegenstand
var koffer_cell := Vector2i.ZERO
var koffer_genommen := false
var beweise := {}        # Vector2i -> Gegenstand (Foto o. Ä., das noch liegt)
var vater_beweis: Gegenstand   # Beweis, den der Vater gerade in der Hand hält
var requisiten := {}     # Vector2i -> Gegenstand (aufhebbar, z. B. Revolver)
var vater_requisit: Gegenstand
var lego := {}           # Vector2i -> Gegenstand (nur Kinder können hier stehen bleiben)
var sie_malus := 0       # dauerhaft abgezogenes Tempo durch Kommunikation
var koerper_zellen: Array[Vector2i] = []   # gesperrte Felder bis zu ihrem nächsten Zug
var koerper_anker: Node3D
var fertigkeiten := {"kommunikation": 1, "koerper": 1, "emotion": 1}

# Menü an der Figur
var menue: PanelContainer
var menue_box: VBoxContainer
var hint_label: Label
var titel_ebene: Control
var einmal_gezeigt := {}      # Titel-/Datumskarten, die schon liefen
var schnief_gezeigt := false
var vorschau := ""          # gewählte Aktion, die noch bestätigt werden muss
var vorschau_anker: Node3D
var absicht_sichtbar := false   # ihr nächster Zug (rot) ist vorerst ausgeblendet, F3 schaltet um

# Entwicklermodus (F2)
var dev := false
var dev_sel: Gegenstand
var dev_panel: Entwickler
var spiel_buttons: Array[Control] = []

# Dialoge (Sprechblasen)
var blasen_ebene: CanvasLayer
var dialog_id := 0
var dialog_laeuft := false
var dialog_skip := false

# Betrachtungsmodus (Foto ansehen, dann aufnehmen)
var betrachtung: Control
var betrachtung_inhalt: VBoxContainer
var betrachtung_offen := false
var betrachtet_cell := KEIN_FELD

var vater: Figur
var maedchen: Figur
var baby: Figur
var figuren: Array[Figur] = []
var gewaehlt: Figur

var worte := 0
var turn := 1
var sie_pause := 0
var busy := false
var ende := 0   # 0 = läuft, 1 = gewonnen, 2 = verloren

var obstacles := {}      # Vector2i -> Gegenstand (blockierende Möbel)
var erinnerungen := {}   # Vector2i -> Gegenstand
var reach_dist := {}
var reach_prev := {}
var reach_tiles := {}
var radius_tiles := {}
var intent_nodes: Array[Node] = []
var hover_cell := Vector2i(-1, -1)
var hover_mesh: MeshInstance3D
var select_mesh: MeshInstance3D

var hud_label: Label
var msg_label: Label
var info_label: Label


func _ready() -> void:
	_build_environment()
	_build_overlays()
	_build_hud()
	_level_laden(0)


# ---------------------------------------------------------------- Aufbau

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.08, 0.11)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.95, 0.9)
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	add_child(sun)

	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 10.5
	add_child(cam)
	cam.position = Vector3(14, 14, 14)
	cam.look_at(Vector3(0, 0.3, 0))
	cam.current = true


func _overlay(parent: Node, color: Color, alpha: float, s: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(s, 0.02, s)
	mi.mesh = bm
	mi.material_override = Raster.mat(color, alpha, true)
	parent.add_child(mi)
	return mi


func _kachel_pool(color: Color, alpha: float, dy: float) -> Dictionary:
	var pool := {}
	for x in Raster.N:
		for y in Raster.N:
			var c := Vector2i(x, y)
			var m := _overlay(self, color, alpha, 0.9)
			m.position = Raster.cell_to_world(c) + Vector3(0, dy, 0)
			m.visible = false
			pool[c] = m
	return pool


func _build_overlays() -> void:
	radius_tiles = _kachel_pool(Color(1.0, 0.6, 0.15), 0.4, 0.035)
	reach_tiles = _kachel_pool(Color(0.3, 0.6, 1.0), 0.45, 0.04)
	hover_mesh = _overlay(self, Color(1.0, 0.9, 0.3), 0.5, 0.98)
	hover_mesh.visible = false
	select_mesh = _overlay(self, Color(1.0, 1.0, 1.0), 0.6, 1.0)
	select_mesh.visible = false


func _label(parent: Node, size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	parent.add_child(l)
	return l


func _menue_zeile(text: String, taste: String, aktiv: bool, f: Callable, tip: String = "", markiert: bool = false) -> void:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text = "%s%s  [%s]" % ["▶ " if markiert else "", text, taste]
	b.tooltip_text = tip
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_constant_override("h_separation", 4)
	b.modulate = Color(1.0, 0.9, 0.5) if markiert else (Color(1, 1, 1) if aktiv else Color(0.6, 0.6, 0.66))
	b.pressed.connect(f)
	menue_box.add_child(b)


func _build_hud() -> void:
	blasen_ebene = CanvasLayer.new()
	add_child(blasen_ebene)
	var layer := CanvasLayer.new()
	add_child(layer)

	hud_label = _label(layer, 24)
	hud_label.position = Vector2(24, 16)

	msg_label = _label(layer, 22)
	msg_label.anchor_left = 0.0
	msg_label.anchor_right = 1.0
	msg_label.offset_left = 24
	msg_label.offset_right = -24
	msg_label.offset_top = 64
	msg_label.offset_bottom = 140
	msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	info_label = _label(layer, 22)
	info_label.anchor_left = 0.0
	info_label.anchor_right = 1.0
	info_label.anchor_top = 1.0
	info_label.anchor_bottom = 1.0
	info_label.offset_left = 24
	info_label.offset_right = -920
	info_label.offset_top = -70
	info_label.offset_bottom = -20

	hint_label = _label(layer, 18)
	hint_label.anchor_left = 1.0
	hint_label.anchor_right = 1.0
	hint_label.anchor_top = 1.0
	hint_label.anchor_bottom = 1.0
	hint_label.offset_left = -900
	hint_label.offset_right = -24
	hint_label.offset_top = -44
	hint_label.offset_bottom = -14
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint_label.text = "Leertaste: Zug beenden   ·   Klick: Figur wählen / laufen   ·   F2: Entwicklermodus   ·   F3: ihren Zug zeigen"

	# Menü an der gewählten Figur
	menue = PanelContainer.new()
	var ms := StyleBoxFlat.new()
	ms.bg_color = Color(0.1, 0.09, 0.12, 0.93)
	ms.border_color = Color(0.92, 0.8, 0.5)
	ms.set_border_width_all(2)
	ms.set_corner_radius_all(4)
	ms.set_content_margin_all(8)
	menue.add_theme_stylebox_override("panel", ms)
	menue.visible = false
	menue_box = VBoxContainer.new()
	menue_box.add_theme_constant_override("separation", 2)
	menue.add_child(menue_box)
	layer.add_child(menue)

	# Titelkarte
	var tebene := CanvasLayer.new()
	tebene.layer = 9
	add_child(tebene)
	titel_ebene = Control.new()
	titel_ebene.set_anchors_preset(Control.PRESET_FULL_RECT)
	titel_ebene.visible = false
	tebene.add_child(titel_ebene)

	_betrachtung_bauen()

	dev_panel = Entwickler.new()
	dev_panel.anchor_left = 1.0
	dev_panel.anchor_right = 1.0
	dev_panel.anchor_top = 0.0
	dev_panel.anchor_bottom = 1.0
	dev_panel.offset_left = -350
	dev_panel.offset_right = 0
	dev_panel.offset_top = 0
	dev_panel.offset_bottom = 0
	dev_panel.visible = false
	layer.add_child(dev_panel)
	dev_panel.spielen.connect(_dev_umschalten)
	dev_panel.speichern.connect(_dev_speichern)
	dev_panel.neu_laden.connect(_dev_neu_laden)
	dev_panel.neu.connect(_dev_neu)
	dev_panel.loeschen.connect(_dev_loeschen)


func _betrachtung_bauen() -> void:
	var ebene := CanvasLayer.new()
	ebene.layer = 10
	add_child(ebene)
	betrachtung = Control.new()
	betrachtung.set_anchors_preset(Control.PRESET_FULL_RECT)
	betrachtung.visible = false
	ebene.add_child(betrachtung)
	var dunkel := ColorRect.new()
	dunkel.color = Color(0, 0, 0, 0.72)
	dunkel.set_anchors_preset(Control.PRESET_FULL_RECT)
	betrachtung.add_child(dunkel)
	var mitte := CenterContainer.new()
	mitte.set_anchors_preset(Control.PRESET_FULL_RECT)
	betrachtung.add_child(mitte)
	betrachtung_inhalt = VBoxContainer.new()
	betrachtung_inhalt.add_theme_constant_override("separation", 14)
	mitte.add_child(betrachtung_inhalt)


func _betrachten(b: Gegenstand, c: Vector2i) -> void:
	for k in betrachtung_inhalt.get_children():
		betrachtung_inhalt.remove_child(k)
		k.queue_free()
	# Foto mit weißem Rand
	var rahmen := PanelContainer.new()
	var stil := StyleBoxFlat.new()
	stil.bg_color = Color(0.97, 0.96, 0.92)
	stil.set_content_margin_all(18)
	stil.set_corner_radius_all(3)
	rahmen.add_theme_stylebox_override("panel", stil)
	rahmen.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	betrachtung_inhalt.add_child(rahmen)
	if b.bild != null:
		var tr := TextureRect.new()
		tr.texture = b.bild
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(760, 430)
		rahmen.add_child(tr)
	else:
		var f := FotoPlatzhalter.new()
		f.himmel = b.farbe
		f.custom_minimum_size = Vector2(560, 370)
		rahmen.add_child(f)
	var t := _label(betrachtung_inhalt, 26)
	t.text = b.titel if b.text == "" else "%s\n%s" % [b.titel, b.text]
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var knoepfe := HBoxContainer.new()
	knoepfe.alignment = BoxContainer.ALIGNMENT_CENTER
	knoepfe.add_theme_constant_override("separation", 20)
	betrachtung_inhalt.add_child(knoepfe)
	var nehmen := Button.new()
	nehmen.text = "Aufnehmen (G)"
	nehmen.focus_mode = Control.FOCUS_NONE
	nehmen.custom_minimum_size = Vector2(220, 46)
	nehmen.pressed.connect(_betrachtung_aufnehmen)
	knoepfe.add_child(nehmen)
	var liegen := Button.new()
	liegen.text = "Liegen lassen (Esc)"
	liegen.focus_mode = Control.FOCUS_NONE
	liegen.custom_minimum_size = Vector2(220, 46)
	liegen.pressed.connect(_betrachtung_schliessen)
	knoepfe.add_child(liegen)
	betrachtet_cell = c
	betrachtung_offen = true
	betrachtung.visible = true


func _betrachtung_schliessen() -> void:
	betrachtung_offen = false
	betrachtung.visible = false
	betrachtet_cell = KEIN_FELD
	_msg("Du lässt es liegen.")
	_refresh()


func _betrachtung_aufnehmen() -> void:
	var c := betrachtet_cell
	betrachtung_offen = false
	betrachtung.visible = false
	betrachtet_cell = KEIN_FELD
	if not beweise.has(c):
		return
	var b: Gegenstand = beweise[c]
	beweise.erase(c)
	vater_beweis = b
	b.steht_auf = 0.0
	b.reparent(vater.node, false)
	b.position = Vector3(0.28, 0.75, 0.12)
	_msg("Du nimmst: %s. Zeig es ihr (G, direkt neben ihr)." % b.titel)
	_refresh()


func _msg(s: String) -> void:
	msg_label.text = s


# ---------------------------------------------------------------- Level

func _neue_figur(fname: String, g: Gegenstand, tempo: int) -> Figur:
	var f := Figur.new()
	f.name = fname
	f.node = g
	f.cell = g.zelle()
	f.tempo = tempo
	return f


func _level_laden(nr: int) -> void:
	if levels.is_empty():
		_msg("Im Main-Knoten sind keine Level eingetragen.")
		return
	level_nr = clampi(nr, 0, levels.size() - 1)
	if level != null:
		remove_child(level)
		level.queue_free()
		level = null
	_absicht_loeschen()
	obstacles.clear()
	erinnerungen.clear()
	figuren.clear()
	sie = null
	tuer = null
	koffer = null
	vater = null
	maedchen = null
	baby = null
	gewaehlt = null
	koffer_genommen = false

	level = levels[level_nr].instantiate() as Level
	add_child(level)
	if dev:
		_zustand_leeren()
		_update_overlays()
		dev_sel = null
		dev_panel.binde(level, null)
		_dev_markieren()
		_msg("Entwicklermodus: Linksklick wählt einen Gegenstand (nochmal klicken: nächster auf demselben Feld). Rechtsklick verschiebt ihn dorthin, auch auf besetzte Felder.")
	else:
		if _zustand_aufbauen():
			_dialog_abspielen(level.dialog_anfang)


func _zustand_leeren() -> void:
	dialog_id += 1
	dialog_laeuft = false
	_blasen_loeschen()
	_absicht_loeschen()
	obstacles.clear()
	erinnerungen.clear()
	beweise.clear()
	vater_beweis = null
	requisiten.clear()
	vater_requisit = null
	lego.clear()
	schnief_gezeigt = false
	sie_malus = 0
	koerper_zellen.clear()
	_koerper_loeschen()
	_vorschau_loeschen()
	figuren.clear()
	reach_dist.clear()
	reach_prev.clear()
	sie = null
	tuer = null
	koffer = null
	vater = null
	maedchen = null
	baby = null
	gewaehlt = null
	koffer_genommen = false
	sie_pause = 0
	busy = false
	ende = 0


func _zustand_aufbauen() -> bool:
	_zustand_leeren()
	for g in level.gegenstaende():
		match g.art:
			Gegenstand.Art.MOEBEL:
				if g.blockiert:
					for f in g.felder():
						obstacles[f] = g
			Gegenstand.Art.ERINNERUNG:
				erinnerungen[g.zelle()] = g
			Gegenstand.Art.BEWEIS:
				beweise[g.zelle()] = g
			Gegenstand.Art.REQUISIT:
				requisiten[g.zelle()] = g
			Gegenstand.Art.LEGO:
				lego[g.zelle()] = g
			Gegenstand.Art.TUER:
				tuer = g
			Gegenstand.Art.KOFFER:
				koffer = g
			Gegenstand.Art.MUTTER:
				sie = g
			Gegenstand.Art.VATER:
				vater = _neue_figur("Vater", g, level.tempo_vater)
			Gegenstand.Art.MAEDCHEN:
				maedchen = _neue_figur("Mädchen", g, level.tempo_maedchen)
			Gegenstand.Art.BABY:
				baby = _neue_figur("Baby", g, level.tempo_baby)
	if sie == null or vater == null or tuer == null or koffer == null:
		busy = true
		ende = 2
		_msg("Im Level fehlt ein Gegenstand der Art MUTTER, VATER, TUER oder KOFFER.")
		return false
	for f in [vater, maedchen, baby]:
		if f != null:
			figuren.append(f)

	sie_cell = sie.zelle()
	tuer_cell = tuer.zelle()
	koffer_cell = koffer.zelle()
	worte = level.worte
	turn = 1
	gewaehlt = vater
	_runde_starten()
	_msg(level.einleitung)
	_refresh()
	return true


func _runde_starten() -> void:
	for f in figuren:
		f.move_left = f.tempo
		f.aktion_frei = true


func _gewonnen(grund: String = "") -> void:
	ende = 1
	busy = false
	var t := "Sie bleibt. Diesmal." if grund == "" else grund
	if level_nr + 1 < levels.size():
		t += " (Leertaste: nächstes Level)"
	else:
		t += " Das war das letzte Level des Prototyps. (R: nochmal)"
	_msg(t)
	_refresh()


func _verloren() -> void:
	ende = 2
	busy = false
	_msg("Sie ist mit dem Koffer gegangen. (R: Level neu starten)")
	_refresh()


# ---------------------------------------------------------------- Hilfen

func _sie_tempo() -> int:
	var abzug := 1 if (maedchen != null and maedchen.bei_mutter) else 0
	return maxi(level.sie_tempo - abzug - sie_malus, 0)


func _pruefe_tempo() -> bool:
	# Tempo 0: Sie kommt nicht mehr vom Fleck, das Level ist gewonnen.
	if ende == 0 and sie != null and _sie_tempo() <= 0:
		_gewonnen("Sie kommt nicht mehr vom Fleck.")
		return true
	return false


func _darf_stehen(f: Figur, c: Vector2i) -> bool:
	# Auf Legosteinen können nur Kinder stehen bleiben.
	if lego.has(c) and f != maedchen and f != baby:
		return false
	return true


func _belegte_zellen(ausser: Figur) -> Dictionary:
	var d := {}
	for f in figuren:
		if f == ausser or f.getragen or f.bei_mutter:
			continue
		d[f.cell] = true
	return d


func _figur_an(c: Vector2i) -> Figur:
	for f in figuren:
		if f.getragen or f.bei_mutter:
			continue
		if f.cell == c:
			return f
	return null


func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


func _frei_fuer_figur(c: Vector2i, belegt: Dictionary) -> bool:
	if not Raster.in_bounds(c) or obstacles.has(c) or belegt.has(c):
		return false
	if c == sie_cell or c == tuer_cell:
		return false
	if c == koffer_cell and not koffer_genommen:
		return false
	return true


func _freies_nachbarfeld(c: Vector2i) -> Vector2i:
	var belegt := _belegte_zellen(null)
	for r: Vector2i in RICHTUNGEN:
		var nb: Vector2i = c + r
		if _frei_fuer_figur(nb, belegt):
			return nb
	return KEIN_FELD


# ---------------------------------------------------------------- Ihr Weg

func _pfad_von(start: Vector2i, ziel: Vector2i) -> Array[Vector2i]:
	# Kürzester Weg. Möbel und Figuren blockieren, Tür und Koffer nur als Ziel.
	var belegt := _belegte_zellen(null)
	var prev := {}
	var queue: Array[Vector2i] = [start]
	prev[start] = start
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		if c == ziel:
			break
		for r: Vector2i in RICHTUNGEN:
			var nb: Vector2i = c + r
			if not Raster.in_bounds(nb) or prev.has(nb) or obstacles.has(nb):
				continue
			if belegt.has(nb):
				continue
			if koerper_zellen.has(nb):
				continue
			if nb == tuer_cell and nb != ziel:
				continue
			if nb == koffer_cell and not koffer_genommen and nb != ziel:
				continue
			prev[nb] = c
			queue.append(nb)
	var pfad: Array[Vector2i] = []
	if not prev.has(ziel):
		return pfad
	var cur: Vector2i = ziel
	while cur != start:
		pfad.push_front(cur)
		cur = prev[cur]
	return pfad


func _plane_zug() -> Dictionary:
	# Simuliert ihren nächsten Zug, ohne etwas zu verändern.
	var pos := sie_cell
	var hat := koffer_genommen
	var zellen: Array[Vector2i] = []
	var holt := false
	var tuer_erreicht := false
	for i in _sie_tempo():
		var ziel := tuer_cell if hat else koffer_cell
		var pfad := _pfad_von(pos, ziel)
		if pfad.is_empty():
			break
		pos = pfad[0]
		zellen.append(pos)
		if not hat and pos == koffer_cell:
			hat = true
			holt = true
		if hat and pos == tuer_cell:
			tuer_erreicht = true
			break
		if erinnerungen.has(pos):
			break
	# Auf Legosteinen bleibt sie nicht stehen: der Zug endet davor.
	var gekuerzt := false
	while not zellen.is_empty() and lego.has(zellen[zellen.size() - 1]):
		zellen.pop_back()
		gekuerzt = true
	if gekuerzt:
		holt = not koffer_genommen and zellen.has(koffer_cell)
		tuer_erreicht = false
	return {"zellen": zellen, "koffer": holt, "tuer": tuer_erreicht, "lego": gekuerzt}


func _absicht_loeschen() -> void:
	for n in intent_nodes:
		n.queue_free()
	intent_nodes.clear()


func _label3d(parent: Node, text: String, pos: Vector3, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 40
	l.pixel_size = 0.01
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.modulate = color
	l.outline_size = 12
	l.outline_modulate = Color(0.4, 0.0, 0.0)
	l.position = pos
	parent.add_child(l)
	return l


func _zeige_absicht() -> void:
	_absicht_loeschen()
	if not absicht_sichtbar:
		return
	if ende != 0 or busy:
		return
	var anker := Node3D.new()
	add_child(anker)
	intent_nodes.append(anker)
	var ueber_ihr := Raster.cell_to_world(sie_cell) + Vector3(0, 1.8, 0)

	if sie_pause > 0:
		_label3d(anker, "hält inne", ueber_ihr, Color(1, 0.9, 0.7))
		return
	var plan := _plane_zug()
	var zellen: Array[Vector2i] = plan["zellen"]
	if zellen.is_empty():
		var grund := "bleibt vor den Legosteinen stehen" if plan["lego"] else "kommt nicht durch"
		_label3d(anker, grund, ueber_ihr, Color(1, 0.9, 0.7))
		return

	for c in zellen:
		var f := _overlay(anker, Color(1.0, 0.2, 0.2), 0.55, 0.9)
		f.position = Raster.cell_to_world(c) + Vector3(0, 0.045, 0)
	var ziel: Vector2i = zellen[zellen.size() - 1]

	# Schemen dort, wo sie nach diesem Zug stehen wird
	var geist := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.22
	cap.height = 0.8
	geist.mesh = cap
	geist.material_override = Raster.mat(Color(1.0, 0.3, 0.4), 0.45, true)
	geist.position = Raster.cell_to_world(ziel) + Vector3(0, 0.4, 0)
	anker.add_child(geist)
	var text := "geht hierhin"
	if plan["lego"]:
		text = "Legosteine! bleibt davor stehen"
	if plan["tuer"]:
		text = "Tür!"
	elif plan["koffer"]:
		text = "holt den Koffer"
	_label3d(anker, text, Raster.cell_to_world(ziel) + Vector3(0, 1.8, 0), Color(1, 0.85, 0.85))


# ---------------------------------------------------------------- Deine Bewegung

func _frei_stehend(f: Figur) -> bool:
	return f != null and not f.getragen and not f.bei_mutter


func _compute_reach() -> void:
	reach_dist.clear()
	reach_prev.clear()
	if busy or ende != 0 or not _frei_stehend(gewaehlt):
		return
	var start := gewaehlt.cell
	var belegt := _belegte_zellen(gewaehlt)
	reach_dist[start] = 0
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		var d: int = reach_dist[c]
		if d >= gewaehlt.move_left:
			continue
		for r: Vector2i in RICHTUNGEN:
			var nb: Vector2i = c + r
			if reach_dist.has(nb) or not _frei_fuer_figur(nb, belegt):
				continue
			reach_dist[nb] = d + 1
			reach_prev[nb] = c
			queue.append(nb)


func _update_overlays() -> void:
	for c in reach_tiles:
		var m: MeshInstance3D = reach_tiles[c]
		m.visible = reach_dist.has(c) and gewaehlt != null and c != gewaehlt.cell and _darf_stehen(gewaehlt, c)
	var radius_an := ende == 0 and not busy and gewaehlt != null and gewaehlt == baby and _frei_stehend(baby)
	for c: Vector2i in radius_tiles:
		var m: MeshInstance3D = radius_tiles[c]
		m.visible = radius_an and Vector2(c - baby.cell).length() <= SCHREI_RADIUS
	select_mesh.visible = ende == 0 and not busy and _frei_stehend(gewaehlt)
	select_mesh.scale = Vector3.ONE
	if select_mesh.visible:
		select_mesh.position = Raster.cell_to_world(gewaehlt.cell) + Vector3(0, 0.03, 0)


func _refresh() -> void:
	_compute_reach()
	_update_overlays()
	_zeige_absicht()
	_menue_aktualisieren()
	if level != null and gewaehlt != null:
		hud_label.text = "Level %d: %s     %s     %s: Bewegung %d     Worte: %d     Ihr Tempo: %d" % [
			level_nr + 1, level.titel, _runden_text(),
			gewaehlt.name, gewaehlt.move_left, worte, _sie_tempo()]
	_update_info()


func _runden_text() -> String:
	if level.zuege_bis_sieg > 0:
		return "Runde %d / %d" % [mini(turn, level.zuege_bis_sieg), level.zuege_bis_sieg]
	return "Runde %d" % turn


func _update_info() -> void:
	var c := hover_cell
	if dev:
		hover_mesh.visible = Raster.in_bounds(c)
		if hover_mesh.visible:
			hover_mesh.position = Raster.cell_to_world(c) + Vector3(0, 0.05, 0)
			var namen := PackedStringArray()
			for g in level.gegenstaende():
				if g.felder().has(c):
					namen.append(g.titel)
			info_label.text = "%d / %d: %s" % [c.x, c.y, ", ".join(namen) if not namen.is_empty() else "leeres Feld"]
		else:
			info_label.text = ""
		return
	hover_mesh.visible = Raster.in_bounds(c) and ende == 0
	if not Raster.in_bounds(c) or level == null or sie == null:
		info_label.text = ""
		return
	hover_mesh.position = Raster.cell_to_world(c) + Vector3(0, 0.05, 0)
	var t := "Boden"
	var f := _figur_an(c)
	if f != null:
		t = f.name
		if f == baby:
			t += " - schreit im Umkreis von 3 Feldern (S)"
			if baby.tempo <= 0:
				t += ", kann sich nicht bewegen"
		elif f == maedchen:
			t += " - kann sich an die Beine der Mutter heften (F)"
		elif f == vater:
			t += " - Kommunikation, Körper, Emotion; kann das Baby tragen"
	elif c == sie_cell:
		t = "Sie - %s" % level.sie_text
	elif c == tuer_cell:
		t = "%s - hier will sie raus" % tuer.titel
	elif c == koffer_cell and not koffer_genommen:
		t = "Ihr Koffer - den holt sie zuerst"
	elif lego.has(c):
		t = "Legosteine - hier können nur Kinder stehen bleiben"
	elif requisiten.has(c):
		var rq: Gegenstand = requisiten[c]
		t = "%s - %s (G: nehmen, wenn du daneben stehst)" % [rq.titel, rq.text]
	elif beweise.has(c):
		var bw: Gegenstand = beweise[c]
		t = "%s - %s (G: nehmen, wenn du daneben stehst)" % [bw.titel, bw.text]
	elif erinnerungen.has(c):
		var e: Gegenstand = erinnerungen[c]
		t = "%s - %s (hält sie auf)" % [e.titel, e.text]
	elif obstacles.has(c):
		var o: Gegenstand = obstacles[c]
		t = o.titel
		if o.text != "":
			t += " - " + o.text
	info_label.text = t


func _mouse_cell(pos: Vector2) -> Vector2i:
	var from := cam.project_ray_origin(pos)
	var dir := cam.project_ray_normal(pos)
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(from, dir)
	if hit == null:
		return KEIN_FELD
	return Raster.world_to_cell(hit as Vector3)


func _waehle(f: Figur) -> void:
	if f == null or busy or ende != 0:
		return
	_vorschau_loeschen()
	if f.getragen:
		_msg("Das Baby wird gerade getragen.")
		return
	if f.bei_mutter:
		_msg("Das Mädchen hängt an ihren Beinen. (F: loslassen)")
		return
	gewaehlt = f
	_msg("")
	_refresh()
	if f.tempo <= 0:
		_msg("%s kann sich nicht bewegen." % f.name)


func _try_move(c: Vector2i) -> void:
	if busy or ende != 0 or not Raster.in_bounds(c):
		return
	if vorschau == "koffer":
		_koffer_ziel_klick(c)
		return
	_vorschau_loeschen()
	var f := _figur_an(c)
	if f != null:
		_waehle(f)
		return
	if not _frei_stehend(gewaehlt):
		return
	if gewaehlt.tempo <= 0:
		_msg("%s kann sich nicht bewegen." % gewaehlt.name)
		return
	if not reach_dist.has(c):
		if obstacles.has(c):
			var o: Gegenstand = obstacles[c]
			_msg("Da steht: %s." % o.titel)
		elif c == sie_cell:
			_msg("Du kannst nicht durch sie hindurch.")
		elif c == tuer_cell:
			_msg("Die Tür gehört nicht dir.")
		elif c == koffer_cell and not koffer_genommen:
			_msg("Der Koffer steht im Weg.")
		else:
			_msg("Zu weit weg für diesen Zug.")
		return

	if not _darf_stehen(gewaehlt, c):
		_msg("Auf Legosteinen können nur Kinder stehen bleiben.")
		return
	var figur := gewaehlt
	var path: Array[Vector2i] = []
	var cur: Vector2i = c
	while cur != figur.cell:
		path.push_front(cur)
		cur = reach_prev[cur]
	figur.move_left -= int(reach_dist[c])
	busy = true
	_msg("")
	_compute_reach()
	_update_overlays()
	_absicht_loeschen()

	var tw := create_tween()
	for step in path:
		tw.tween_property(figur.node, "position", Raster.cell_to_world(step), 0.13)
	tw.tween_callback(_on_move_done.bind(figur, c))


func _on_move_done(f: Figur, c: Vector2i) -> void:
	f.cell = c
	if f == vater and baby != null and baby.getragen:
		baby.cell = c
	busy = false
	_refresh()


# ---------------------------------------------------------------- Aktionen

func _vater_aktion_ok() -> bool:
	if busy or ende != 0 or dev or dialog_laeuft or betrachtung_offen:
		return false
	if not vater.aktion_frei:
		_msg("Der Vater hat in dieser Runde schon eine Fertigkeit eingesetzt.")
		return false
	return true


func _neben_ihr() -> bool:
	return _manhattan(vater.cell, sie_cell) == 1


func _stoss_ziel() -> Vector2i:
	# Wohin sie gestoßen würde (direkt weg vom Vater), oder KEIN_FELD.
	if not _neben_ihr():
		return KEIN_FELD
	var r := sie_cell - vater.cell
	var belegt := _belegte_zellen(null)
	var ziel := sie_cell
	for i in int(fertigkeiten["emotion"]):
		var nxt := ziel + r
		if not Raster.in_bounds(nxt) or obstacles.has(nxt) or belegt.has(nxt) or lego.has(nxt):
			break
		if nxt == tuer_cell or (nxt == koffer_cell and not koffer_genommen):
			break
		ziel = nxt
	return ziel if ziel != sie_cell else KEIN_FELD


func _kommunikation() -> void:
	if not _vater_aktion_ok():
		return
	if worte <= 0:
		_msg("Dir fallen keine Worte mehr ein.")
		return
	if not _neben_ihr():
		_msg("Du musst direkt neben ihr stehen, um auf sie einzureden.")
		return
	worte -= 1
	vater.aktion_frei = false
	await _sag(vater.node, "Aber was sollen wir denn jetzt machen?")
	sie_malus += int(fertigkeiten["kommunikation"])
	_msg("Du redest auf sie ein. Sie wird langsamer (Tempo %d)." % _sie_tempo())
	var tw := create_tween()
	tw.tween_property(sie, "scale", Vector3(1.1, 0.9, 1.1), 0.08)
	tw.tween_property(sie, "scale", Vector3.ONE, 0.15)
	if _pruefe_tempo():
		return
	_refresh()


func _koerper_loeschen() -> void:
	if koerper_anker != null and is_instance_valid(koerper_anker):
		koerper_anker.queue_free()
	koerper_anker = null


func _koerper_felder() -> Array[Vector2i]:
	# Quer zur Richtung Vater -> Mutter: sein Feld und die Felder neben ihm.
	var d := sie_cell - vater.cell
	var quer := Vector2i(0, 1) if absi(d.x) >= absi(d.y) else Vector2i(1, 0)
	var n := int(fertigkeiten["koerper"])
	var felder: Array[Vector2i] = []
	for i in range(-n, n + 1):
		var c := vater.cell + quer * i
		if Raster.in_bounds(c):
			felder.append(c)
	return felder


func _koerper() -> void:
	if not _vater_aktion_ok():
		return
	koerper_zellen = _koerper_felder()
	vater.aktion_frei = false
	_koerper_loeschen()
	koerper_anker = Node3D.new()
	add_child(koerper_anker)
	for c in koerper_zellen:
		var m := _overlay(koerper_anker, Color(1.0, 0.7, 0.1), 0.55, 0.9)
		m.position = Raster.cell_to_world(c) + Vector3(0, 0.05, 0)
	_msg("Du stellst dich ihr in den Weg und sperrst %d Felder bis zu ihrem nächsten Zug." % koerper_zellen.size())
	_refresh()


func _grund(name: String) -> String:
	if not vater.aktion_frei:
		return "Der Vater hat in dieser Runde schon eine Fertigkeit eingesetzt."
	match name:
		"kommunikation":
			if worte <= 0:
				return "Dir fallen keine Worte mehr ein."
			if not _neben_ihr():
				return "Du musst direkt neben ihr stehen, um auf sie einzureden."
		"emotion":
			if _stoss_ziel() == KEIN_FELD:
				return "Du musst direkt neben ihr stehen, und hinter ihr muss Platz sein (frei, kein Legostein)."
	return ""


func _vorschau_loeschen() -> void:
	vorschau = ""
	if vorschau_anker != null and is_instance_valid(vorschau_anker):
		vorschau_anker.queue_free()
	vorschau_anker = null


func _vorschau_kachel(c: Vector2i, farbe: Color) -> void:
	var m := _overlay(vorschau_anker, farbe, 0.62, 0.92)
	m.position = Raster.cell_to_world(c) + Vector3(0, 0.06, 0)


func _vorschau_zeigen() -> void:
	if vorschau_anker != null and is_instance_valid(vorschau_anker):
		vorschau_anker.queue_free()
	vorschau_anker = Node3D.new()
	add_child(vorschau_anker)
	match vorschau:
		"koerper":
			for c in _koerper_felder():
				_vorschau_kachel(c, Color(1.0, 0.7, 0.1))
		"emotion":
			_vorschau_kachel(_stoss_ziel(), Color(1.0, 0.3, 0.3))
		"kommunikation":
			_vorschau_kachel(sie_cell, Color(0.4, 0.8, 1.0))
		"koffer":
			for c in _koffer_ziele():
				_vorschau_kachel(c, Color(0.4, 0.8, 1.0))


func _aktion_waehlen(name: String) -> void:
	if busy or ende != 0 or dev or dialog_laeuft or betrachtung_offen:
		return
	if name == vorschau:
		# zweites Auswählen = bestätigen
		_vorschau_loeschen()
		match name:
			"kommunikation":
				_kommunikation()
			"koerper":
				_koerper()
			"emotion":
				_emotion()
		return
	var grund := _grund(name)
	if grund != "":
		_msg(grund)
		return
	_vorschau_loeschen()
	vorschau = name
	_vorschau_zeigen()
	var was := {"kommunikation": "Kommunizieren", "koerper": "Blockieren", "emotion": "Emotion"}
	_msg("%s: so sieht es aus. Nochmal wählen bestätigt, Esc bricht ab." % was[name])
	_refresh()


func _koffer_ziele() -> Array[Vector2i]:
	var ziele: Array[Vector2i] = []
	if koffer == null or koffer_genommen:
		return ziele
	var belegt := _belegte_zellen(null)
	for r: Vector2i in RICHTUNGEN:
		var c: Vector2i = koffer_cell + r
		if Raster.in_bounds(c) and not obstacles.has(c) and not belegt.has(c) and c != sie_cell and c != tuer_cell:
			ziele.append(c)
	return ziele


func _koffer_moeglich() -> bool:
	return maedchen != null and not maedchen.bei_mutter and maedchen.aktion_frei and not koffer_genommen \
			and _manhattan(maedchen.cell, koffer_cell) == 1 and not _koffer_ziele().is_empty()


func _koffer_waehlen() -> void:
	if busy or ende != 0 or dev or dialog_laeuft or betrachtung_offen or maedchen == null:
		return
	if vorschau == "koffer":
		_vorschau_loeschen()
		_msg("")
		_refresh()
		return
	if koffer_genommen:
		_msg("Sie hat den Koffer schon.")
		return
	if not maedchen.aktion_frei:
		_msg("Das Mädchen hat in dieser Runde schon etwas getan.")
		return
	if maedchen.bei_mutter:
		_msg("Das Mädchen klammert sich gerade an sie.")
		return
	if _manhattan(maedchen.cell, koffer_cell) != 1:
		_msg("Das Mädchen muss direkt neben dem Koffer stehen.")
		return
	if _koffer_ziele().is_empty():
		_msg("Der Koffer kann nirgends hin.")
		return
	_vorschau_loeschen()
	vorschau = "koffer"
	_vorschau_zeigen()
	_msg("Klick auf ein markiertes Feld, um den Koffer dorthin zu schieben. Esc bricht ab.")
	_refresh()


func _koffer_ziel_klick(c: Vector2i) -> void:
	if not _koffer_ziele().has(c):
		_vorschau_loeschen()
		_msg("Abgebrochen.")
		_refresh()
		return
	_vorschau_loeschen()
	maedchen.aktion_frei = false
	busy = true
	_absicht_loeschen()
	_msg("Das Mädchen schleppt den Koffer ein Feld weiter.")
	var tw := create_tween()
	tw.tween_property(koffer, "position", Raster.cell_to_world(c), 0.3)
	await tw.finished
	koffer_cell = c
	busy = false
	_refresh()


func _emotion() -> void:
	if not _vater_aktion_ok():
		return
	var z := _stoss_ziel()
	if z == KEIN_FELD:
		_msg("Du musst direkt neben ihr stehen, und hinter ihr muss Platz sein (frei, kein Legostein).")
		return
	vater.aktion_frei = false
	busy = true
	_absicht_loeschen()
	await _sag(vater.node, "Verstehst du nicht unter welchem Stress ich stehe!")
	_msg("Du weinst vor Wut. Sie stolpert zurück.")
	var tw := create_tween()
	tw.tween_property(sie, "position", Raster.cell_to_world(z), 0.25)
	await tw.finished
	sie_cell = z
	if maedchen != null and maedchen.bei_mutter:
		maedchen.cell = z
	await _pruefe_schnief()
	busy = false
	_refresh()


func _zug_zum_baby() -> Vector2i:
	# Das Nachbarfeld von ihr, das dem Baby am nächsten liegt (kürzester Weg), oder KEIN_FELD.
	var dist := {baby.cell: 0}
	var queue: Array[Vector2i] = [baby.cell]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for r: Vector2i in RICHTUNGEN:
			var nb: Vector2i = c + r
			if not Raster.in_bounds(nb) or dist.has(nb) or obstacles.has(nb):
				continue
			dist[nb] = int(dist[c]) + 1
			queue.append(nb)
	var jetzt: int = int(dist.get(sie_cell, 999))
	var belegt := _belegte_zellen(null)
	var bestes := KEIN_FELD
	var beste_dist := jetzt
	for r: Vector2i in RICHTUNGEN:
		var nb: Vector2i = sie_cell + r
		if not dist.has(nb) or not Raster.in_bounds(nb) or obstacles.has(nb) or belegt.has(nb):
			continue
		if nb == tuer_cell or (nb == koffer_cell and not koffer_genommen) or lego.has(nb) or koerper_zellen.has(nb):
			continue
		if int(dist[nb]) < beste_dist:
			beste_dist = int(dist[nb])
			bestes = nb
	return bestes


func _baby_schreien() -> void:
	if busy or ende != 0 or baby == null or dev or dialog_laeuft or betrachtung_offen:
		return
	if not baby.aktion_frei:
		_msg("Das Baby hat in dieser Runde schon geschrien.")
		return
	var abstand := Vector2(baby.cell - sie_cell).length()
	if abstand > SCHREI_RADIUS:
		_msg("Sie ist zu weit weg und hört das Baby nicht (Radius 3).")
		return
	baby.aktion_frei = false
	var tw := create_tween()
	tw.tween_property(baby.node, "scale", Vector3(1.25, 1.25, 1.25), 0.1)
	tw.tween_property(baby.node, "scale", Vector3.ONE, 0.2)
	await _sag(baby.node, "Wääääähh!", true)
	var ziel := _zug_zum_baby()
	if ziel == KEIN_FELD:
		_msg("Das Baby schreit. Sie kommt nicht näher heran.")
		_refresh()
		return
	busy = true
	_absicht_loeschen()
	_msg("Das Baby schreit! Sie macht einen Schritt auf es zu.")
	var tw2 := create_tween()
	tw2.tween_property(sie, "position", Raster.cell_to_world(ziel), 0.25)
	await tw2.finished
	sie_cell = ziel
	if maedchen != null and maedchen.bei_mutter:
		maedchen.cell = ziel
	await _pruefe_schnief()
	busy = false
	_refresh()


func _baby_nehmen_absetzen() -> void:
	if busy or ende != 0 or baby == null:
		return
	if baby.getragen:
		var ziel := _freies_nachbarfeld(vater.cell)
		if ziel == KEIN_FELD:
			_msg("Hier ist kein Platz, um das Baby abzusetzen.")
			return
		baby.getragen = false
		baby.node.reparent(level, true)
		baby.cell = ziel
		baby.node.position = Raster.cell_to_world(ziel)
		baby.node.setze_schatten(true)
		_msg("Du setzt das Baby ab.")
	else:
		if _manhattan(vater.cell, baby.cell) != 1:
			_msg("Du musst direkt neben dem Baby stehen.")
			return
		baby.getragen = true
		baby.node.reparent(vater.node, false)
		baby.node.steht_auf = 0.0
		baby.node.position = Vector3(0.3, 0.6, 0.12)
		baby.node.setze_schatten(false)
		baby.cell = vater.cell
		if gewaehlt == baby:
			gewaehlt = vater
		_msg("Du nimmst das Baby auf den Arm.")
	_refresh()


func _maedchen_festhalten() -> void:
	if busy or ende != 0 or maedchen == null:
		return
	if maedchen.bei_mutter:
		var ziel := _freies_nachbarfeld(sie_cell)
		if ziel == KEIN_FELD:
			_msg("Hier ist kein Platz, damit das Mädchen loslassen kann.")
			return
		maedchen.bei_mutter = false
		maedchen.node.reparent(level, true)
		maedchen.cell = ziel
		maedchen.node.position = Raster.cell_to_world(ziel)
		maedchen.node.setze_schatten(true)
		_msg("Das Mädchen lässt los.")
	else:
		if not maedchen.aktion_frei:
			_msg("Das Mädchen hat es in dieser Runde schon versucht.")
			return
		if _manhattan(maedchen.cell, sie_cell) != 1:
			_msg("Das Mädchen muss direkt neben ihr stehen.")
			return
		maedchen.aktion_frei = false
		await _sag(maedchen.node, "Geh nicht!")
		maedchen.bei_mutter = true
		maedchen.cell = sie_cell
		maedchen.node.reparent(sie, false)
		maedchen.node.position = Vector3(-0.3, 0.0, 0.2)
		maedchen.node.setze_schatten(false)
		if gewaehlt == maedchen:
			gewaehlt = vater
		_msg("Das Mädchen klammert sich an ihre Beine. Sie wird langsamer.")
		if _pruefe_tempo():
			return
	_refresh()


# ---------------------------------------------------------------- Ihr Zug

func _end_turn() -> void:
	if busy or ende != 0 or dialog_laeuft or betrachtung_offen:
		return
	busy = true
	_compute_reach()
	_update_overlays()
	_absicht_loeschen()
	_vorschau_loeschen()
	_menue_aktualisieren()
	_msg("")

	if sie_pause > 0:
		sie_pause -= 1
		_msg("Sie hält inne.")
	else:
		var plan := _plane_zug()
		var zellen: Array[Vector2i] = plan["zellen"]
		if zellen.is_empty():
			_msg("Sie bleibt vor den Legosteinen stehen." if plan["lego"] else "Sie kommt nicht durch.")
		for c in zellen:
			var tw := create_tween()
			tw.tween_property(sie, "position", Raster.cell_to_world(c), 0.22)
			await tw.finished
			sie_cell = c
			if maedchen != null and maedchen.bei_mutter:
				maedchen.cell = c
			await _pruefe_schnief()
			if not koffer_genommen and c == koffer_cell:
				koffer_genommen = true
				koffer.reparent(sie, false)
				koffer.position = Vector3(0.4, 0.0, 0.1)
				koffer.setze_schatten(false)
				_msg("Sie nimmt ihren Koffer.")
				await _sag(sie, "Ich kann einfach nicht mehr.")
			if koffer_genommen and c == tuer_cell:
				koerper_zellen.clear()
				_koerper_loeschen()
				_verloren()
				return
			if erinnerungen.has(c):
				var e: Gegenstand = erinnerungen[c]
				erinnerungen.erase(c)
				e.visible = false
				sie_pause = 1
				_msg("%s - sie bleibt stehen und sieht es sich an." % e.titel)
				break
		if not zellen.is_empty() and plan["lego"]:
			_msg("Vor den Legosteinen bleibt sie stehen.")

	koerper_zellen.clear()
	_koerper_loeschen()
	turn += 1
	if level.zuege_bis_sieg > 0 and turn > level.zuege_bis_sieg:
		_gewonnen()
		return
	_runde_starten()
	busy = false
	_refresh()


func _process(_delta: float) -> void:
	if dev:
		_dev_markieren()
	if menue != null and menue.visible:
		if _menue_erlaubt():
			_menue_position()
		else:
			menue.visible = false


# ---------------------------------------------------------------- Beweis

func _beweis_in_naehe() -> Vector2i:
	for c: Vector2i in beweise:
		if _manhattan(vater.cell, c) <= 1:
			return c
	return KEIN_FELD


func _requisit_in_naehe() -> Vector2i:
	for c: Vector2i in requisiten:
		if _manhattan(vater.cell, c) <= 1:
			return c
	return KEIN_FELD


func _aufheben_zeigen() -> void:
	if busy or ende != 0 or dev or dialog_laeuft or betrachtung_offen:
		return
	if vater_beweis != null:
		if not _neben_ihr():
			_msg("Du musst direkt neben ihr stehen, um es ihr zu zeigen.")
			return
		_beweis_zeigen()
		return
	var bc := _beweis_in_naehe()
	if bc != KEIN_FELD:
		_betrachten(beweise[bc], bc)
		return
	var rc := _requisit_in_naehe()
	if rc != KEIN_FELD and vater_requisit == null:
		var r: Gegenstand = requisiten[rc]
		requisiten.erase(rc)
		vater_requisit = r
		r.steht_auf = 0.0
		r.reparent(vater.node, false)
		r.position = Vector3(0.3, 0.55, 0.15)
		r.setze_schatten(false)
		_msg("Du nimmst: %s." % r.titel)
		_refresh()
		return
	_msg("Hier liegt nichts, was du nehmen könntest. Stell dich direkt daneben.")


func _beweis_zeigen() -> void:
	var b := vater_beweis
	vater_beweis = null
	b.visible = false
	sie_malus += 1
	var t := "Du zeigst ihr: %s." % b.titel
	if b.text != "":
		t += " " + b.text
	t += " Sie wird langsamer (Tempo %d)." % _sie_tempo()
	_msg(t)
	if _pruefe_tempo():
		return
	_refresh()


# ---------------------------------------------------------------- Menü an der Figur

func _menue_erlaubt() -> bool:
	return not dev and not busy and ende == 0 and not dialog_laeuft and not betrachtung_offen \
			and gewaehlt != null and _frei_stehend(gewaehlt)


func _menue_aktualisieren() -> void:
	if menue == null:
		return
	var sichtbar := _menue_erlaubt()
	menue.visible = sichtbar
	if not sichtbar:
		return
	for k in menue_box.get_children():
		menue_box.remove_child(k)
		k.queue_free()
	var kopf := Label.new()
	kopf.text = gewaehlt.name
	kopf.add_theme_font_size_override("font_size", 16)
	kopf.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	menue_box.add_child(kopf)
	if gewaehlt == vater:
		var frei := vater.aktion_frei
		var kn := int(fertigkeiten["kommunikation"])
		var kk := int(fertigkeiten["koerper"])
		var ke := int(fertigkeiten["emotion"])
		_menue_zeile("Kommunizieren", "E", frei and worte > 0 and _neben_ihr(), _aktion_waehlen.bind("kommunikation"),
				"Auf sie einreden (Level %d): Tempo −%d. Worte: %d" % [kn, kn, worte], vorschau == "kommunikation")
		_menue_zeile("Blockieren", "K", frei, _aktion_waehlen.bind("koerper"),
				"In den Weg stellen (Level %d): sperrt %d Felder" % [kk, 2 * kk + 1], vorschau == "koerper")
		_menue_zeile("Emotion", "W", frei and _stoss_ziel() != KEIN_FELD, _aktion_waehlen.bind("emotion"),
				"Wutweinen (Level %d): stößt sie %d Feld weg" % [ke, ke], vorschau == "emotion")
		var baby_text := "Absetzen" if (baby != null and baby.getragen) else "Tragen"
		_menue_zeile(baby_text, "B", baby != null and (baby.getragen or _manhattan(vater.cell, baby.cell) == 1),
				_baby_nehmen_absetzen, "Das Baby nehmen oder absetzen")
		var g_text := "Aufheben"
		var g_tip := "Nichts in Reichweite"
		var g_aktiv := false
		if vater_beweis != null:
			g_text = "Zeigen"
			g_tip = "%s zeigen (direkt neben ihr): Tempo −1" % vater_beweis.titel
			g_aktiv = _neben_ihr()
		elif _beweis_in_naehe() != KEIN_FELD:
			g_text = "Ansehen"
			g_tip = "Betrachten, dann aufnehmen"
			g_aktiv = true
		elif _requisit_in_naehe() != KEIN_FELD and vater_requisit == null:
			var rq: Gegenstand = requisiten[_requisit_in_naehe()]
			g_tip = "%s aufheben" % rq.titel
			g_aktiv = true
		_menue_zeile(g_text, "G", g_aktiv, _aufheben_zeigen, g_tip)
	elif gewaehlt == maedchen:
		var halten := maedchen.bei_mutter
		_menue_zeile("Loslassen" if halten else "Festklammern", "F",
				halten or _manhattan(maedchen.cell, sie_cell) == 1, _maedchen_festhalten,
				"An ihre Beine klammern: Tempo −1")
		_menue_zeile("Koffer", "X", _koffer_moeglich(), _koffer_waehlen,
				"Den Koffer ein Feld weiterschieben (einmal pro Runde)", vorschau == "koffer")
	elif gewaehlt == baby:
		_menue_zeile("Schreien", "S", baby.aktion_frei and Vector2(baby.cell - sie_cell).length() <= SCHREI_RADIUS,
				_baby_schreien, "Sie macht einen Schritt auf das Baby zu (Radius 3)")
	_menue_position()


func _menue_position() -> void:
	if menue == null or not menue.visible or gewaehlt == null:
		return
	var p := cam.unproject_position(gewaehlt.node.global_position + Vector3(0, 0.9, 0))
	var gr := menue.get_combined_minimum_size()
	var vp := get_viewport().get_visible_rect().size
	var x := p.x + 60.0
	if x + gr.x > vp.x - 10.0:
		x = p.x - 60.0 - gr.x
	var y := clampf(p.y - gr.y * 0.5, 8.0, maxf(vp.y - gr.y - 8.0, 8.0))
	menue.position = Vector2(maxf(x, 8.0), y)


# ---------------------------------------------------------------- Dialoge

func _sprecher(name: String) -> Gegenstand:
	match name.strip_edges().to_lower():
		"mutter", "frau", "sie":
			return sie
		"vater", "mann", "er":
			return vater.node if vater != null else null
		"mädchen", "maedchen":
			return maedchen.node if maedchen != null else null
		"baby":
			return baby.node if baby != null else null
	return null


func _blasen_loeschen() -> void:
	if blasen_ebene == null:
		return
	for k in blasen_ebene.get_children():
		k.queue_free()


func _blase_zeigen(sprecher: Gegenstand, text: String, kursiv: bool = false) -> void:
	_blasen_loeschen()
	var b := Blase.new()
	var stil := StyleBoxFlat.new()
	stil.bg_color = Color(1, 1, 1)
	stil.set_corner_radius_all(16)
	stil.set_content_margin_all(12)
	b.add_theme_stylebox_override("panel", stil)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(0.1, 0.1, 0.12))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(240, 0)
	if kursiv:
		var fv := FontVariation.new()
		fv.base_font = ThemeDB.fallback_font
		fv.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.22, 1), Vector2.ZERO)
		l.add_theme_font_override("font", fv)
	var vb := VBoxContainer.new()
	b.add_child(vb)
	vb.add_child(l)
	var h := Label.new()
	h.text = "Leertaste"
	h.add_theme_font_size_override("font_size", 13)
	h.add_theme_color_override("font_color", Color(0.5, 0.5, 0.55))
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vb.add_child(h)
	b.modulate = Color(1, 1, 1, 0)
	blasen_ebene.add_child(b)
	await get_tree().process_frame
	if not is_instance_valid(b):
		return
	if not is_instance_valid(sprecher) or not sprecher.is_inside_tree():
		b.queue_free()
		return
	var kopf_h := 1.2
	var info: Array = sprecher._standard_bild()
	if float(info[1]) > 0.0:
		kopf_h = float(info[1]) * 0.9
	var p := cam.unproject_position(sprecher.global_position + Vector3(0, kopf_h + sprecher.steht_auf, 0))
	var breite := get_viewport().get_visible_rect().size.x - 330.0
	var rechts := p.x + 28.0 + b.size.x <= breite
	b.tail_rechts = not rechts
	var x := p.x + 28.0 if rechts else p.x - 28.0 - b.size.x
	b.position = Vector2(maxf(x, 8.0), maxf(p.y - b.size.y + 8.0, 8.0))
	b.queue_redraw()
	b.modulate = Color(1, 1, 1, 1)


func _sag(sp: Gegenstand, text: String, kursiv: bool = false) -> void:
	# Eine Sprechblase im Spiel; weiter mit der Leertaste.
	if sp == null:
		return
	var id := dialog_id
	var war_busy := busy
	dialog_laeuft = true
	busy = true
	_menue_aktualisieren()
	_absicht_loeschen()
	_blase_zeigen(sp, text, kursiv)
	dialog_skip = false
	while not dialog_skip:
		await get_tree().process_frame
		if id != dialog_id:
			return
	_blasen_loeschen()
	dialog_laeuft = false
	busy = war_busy


func _pruefe_schnief() -> void:
	# Kommt sie dem Baby nahe, schnieft sie (einmal pro Level).
	if schnief_gezeigt or baby == null or sie == null:
		return
	if _manhattan(sie_cell, baby.cell) <= 2:
		schnief_gezeigt = true
		await _sag(sie, "Schnief", true)


func _titel_zeigen(text: String, schwarz: bool = false) -> void:
	_blasen_loeschen()
	for k in titel_ebene.get_children():
		titel_ebene.remove_child(k)
		k.queue_free()
	var dunkel := ColorRect.new()
	dunkel.color = Color(0, 0, 0, 1.0 if schwarz else 0.82)
	dunkel.set_anchors_preset(Control.PRESET_FULL_RECT)
	titel_ebene.add_child(dunkel)
	var l := Label.new()
	l.text = text
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 56 if schwarz else 84)
	l.add_theme_color_override("font_color", Color(0.97, 0.93, 0.85))
	titel_ebene.add_child(l)
	var h := Label.new()
	h.text = "Leertaste"
	h.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	h.offset_top = -70
	h.offset_left = -100
	h.offset_right = 100
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_size_override("font_size", 18)
	h.add_theme_color_override("font_color", Color(0.6, 0.6, 0.65))
	titel_ebene.add_child(h)
	titel_ebene.visible = true
	if schwarz:
		# sofort schwarz, nur der Text blendet ein
		titel_ebene.modulate = Color(1, 1, 1, 1)
		l.modulate = Color(1, 1, 1, 0)
		h.modulate = Color(1, 1, 1, 0)
		var tw := create_tween()
		tw.tween_property(l, "modulate:a", 1.0, 1.2)
		tw.tween_property(h, "modulate:a", 1.0, 0.6)
	else:
		titel_ebene.modulate = Color(1, 1, 1, 0)
		var tw2 := create_tween()
		tw2.tween_property(titel_ebene, "modulate:a", 1.0, 1.2)


func _schwarz_ausblenden() -> void:
	var tw := create_tween()
	tw.tween_property(titel_ebene, "modulate:a", 0.0, 1.2)
	await tw.finished
	titel_ebene.visible = false
	titel_ebene.modulate = Color(1, 1, 1, 1)


func _titel_schliessen() -> void:
	if titel_ebene != null:
		titel_ebene.visible = false


func _dialog_abspielen(zeilen: Array[String]) -> void:
	if zeilen.is_empty():
		return
	var id := dialog_id
	dialog_laeuft = true
	busy = true
	_absicht_loeschen()
	_update_overlays()
	_menue_aktualisieren()
	for z in zeilen:
		var teile := z.split(":", true, 1)
		if teile.size() < 2:
			continue
		var wer := teile[0].strip_edges()
		var text := teile[1].strip_edges()
		if text == "":
			continue
		var art := wer.to_lower()
		var schwarz := art == "schwarz"
		if art == "titel" or schwarz:
			var key := "%d|%s|%s" % [level_nr, art, text]
			if einmal_gezeigt.has(key):
				continue
			einmal_gezeigt[key] = true
			_titel_zeigen(text, schwarz)
		else:
			var sp := _sprecher(wer)
			if sp == null:
				continue
			_blase_zeigen(sp, text)
		dialog_skip = false
		while not dialog_skip:
			await get_tree().process_frame
			if id != dialog_id:
				return
		if schwarz:
			await _schwarz_ausblenden()
			if id != dialog_id:
				return
		else:
			_titel_schliessen()
	if id != dialog_id:
		return
	_blasen_loeschen()
	_titel_schliessen()
	dialog_laeuft = false
	busy = false
	_refresh()


# ---------------------------------------------------------------- Entwicklermodus

func _fehlendes() -> String:
	var n := {}
	for g in level.gegenstaende():
		n[g.art] = int(n.get(g.art, 0)) + 1
	for a in [Gegenstand.Art.MUTTER, Gegenstand.Art.VATER, Gegenstand.Art.TUER, Gegenstand.Art.KOFFER]:
		if int(n.get(a, 0)) != 1:
			return "%s: genau einer nötig (gefunden: %d)." % [Gegenstand.Art.keys()[a], int(n.get(a, 0))]
	for a in [Gegenstand.Art.MAEDCHEN, Gegenstand.Art.BABY, Gegenstand.Art.BEWEIS]:
		if int(n.get(a, 0)) > 1 and a != Gegenstand.Art.BEWEIS:
			return "%s: höchstens einer erlaubt." % Gegenstand.Art.keys()[a]
	return ""


func _dev_umschalten() -> void:
	if busy or betrachtung_offen or levels.is_empty():
		return
	if not dev:
		dev = true
		for b in spiel_buttons:
			b.visible = false
		dev_panel.visible = true
		_level_laden(level_nr)
	else:
		var fehlt := _fehlendes()
		if fehlt != "":
			_msg("Zurück ins Spiel geht erst, wenn das Level vollständig ist. " + fehlt)
			return
		dev = false
		dev_sel = null
		dev_panel.visible = false
		for b in spiel_buttons:
			b.visible = true
		_zustand_aufbauen()


func _dev_markieren() -> void:
	if dev_sel == null or not is_instance_valid(dev_sel):
		select_mesh.visible = false
		return
	var g := dev_sel
	select_mesh.visible = true
	select_mesh.scale = Vector3(g.groesse.x, 1, g.groesse.y)
	select_mesh.position = Raster.cell_to_world(g.zelle()) + Vector3((g.groesse.x - 1) / 2.0, 0.03, (g.groesse.y - 1) / 2.0)


func _dev_klick(c: Vector2i, shift: bool) -> void:
	if not Raster.in_bounds(c):
		return
	var hier: Array[Gegenstand] = []
	for g in level.gegenstaende():
		if g.felder().has(c):
			hier.append(g)
	if dev_sel != null and (hier.is_empty() or shift):
		_dev_verschieben(c)
		return
	if hier.is_empty():
		return
	var i := hier.find(dev_sel)
	dev_sel = hier[(i + 1) % hier.size()] if i >= 0 else hier[0]
	dev_panel.binde(level, dev_sel)
	_dev_markieren()


func _dev_verschieben(c: Vector2i) -> void:
	var g := dev_sel
	var ziel := Vector2i(clampi(c.x, 0, Raster.N - g.groesse.x), clampi(c.y, 0, Raster.N - g.groesse.y))
	if g.art == Gegenstand.Art.TUER and ziel.x != 0 and ziel.y != 0:
		_msg("Die Tür muss an der linken oder hinteren Wand liegen (Spalte 0 oder Zeile 0).")
		return
	g.position = Raster.cell_to_world(ziel)
	if g.art == Gegenstand.Art.TUER:
		g._neu_bauen()
	if g.art == Gegenstand.Art.BABY or g.art == Gegenstand.Art.BEWEIS or g.art == Gegenstand.Art.REQUISIT:
		# Baby und Foto liegen oben auf dem Möbel, auf das sie gestellt werden.
		var h := 0.0
		for o in level.gegenstaende():
			if o != g and o.art == Gegenstand.Art.MOEBEL and o.blockiert and o.felder().has(ziel):
				h = maxf(h, o.hoehe)
		g.steht_auf = h
		dev_panel.binde(level, g)
	_msg("%s steht jetzt auf %d / %d." % [g.titel, ziel.x, ziel.y])


func _dev_neu(art: int) -> void:
	if not dev:
		return
	var n := Gegenstand.new()
	n.art = art
	match art:
		Gegenstand.Art.MOEBEL:
			n.titel = "Möbelstück"
		Gegenstand.Art.ERINNERUNG:
			n.titel = "Erinnerung"
			n.text = "Sie bleibt stehen und sieht es sich an."
			n.farbe = Color(0.3, 0.5, 0.7)
		Gegenstand.Art.LEGO:
			n.titel = "Legosteine"
		Gegenstand.Art.REQUISIT:
			n.titel = "Gegenstand"
			n.text = "Der Vater kann es aufheben."
		Gegenstand.Art.BEWEIS:
			n.titel = "Foto"
			n.text = "Ihr erster gemeinsamer Urlaub."
			n.farbe = Color(0.3, 0.5, 0.7)
	n.position = Raster.cell_to_world(Vector2i(3, 3))
	level.add_child(n, true)
	n.owner = level
	dev_sel = n
	dev_panel.binde(level, n)
	_msg("%s angelegt auf 3 / 3. Klick auf ein leeres Feld verschiebt ihn." % n.titel)


func _dev_loeschen() -> void:
	if dev_sel == null:
		return
	var a := dev_sel.art
	var loeschbar := [Gegenstand.Art.MOEBEL, Gegenstand.Art.ERINNERUNG, Gegenstand.Art.BEWEIS, Gegenstand.Art.REQUISIT, Gegenstand.Art.LEGO]
	if not loeschbar.has(a):
		_msg("Mutter, Vater, Mädchen, Baby, Koffer und Tür kann man nicht löschen, nur verschieben.")
		return
	var g := dev_sel
	dev_sel = null
	level.remove_child(g)
	g.queue_free()
	dev_panel.binde(level, null)
	_msg("Gelöscht.")


func _dev_speichern() -> void:
	if not dev:
		return
	var pfad := levels[level_nr].resource_path
	var ps := PackedScene.new()
	var err := ps.pack(level)
	if err == OK:
		err = ResourceSaver.save(ps, pfad)
	if err != OK:
		_msg("Speichern fehlgeschlagen (Fehler %d): %s" % [err, pfad])
		return
	levels[level_nr] = ResourceLoader.load(pfad, "", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	_msg("Gespeichert: %s" % pfad)


func _dev_neu_laden() -> void:
	if not dev:
		return
	_level_laden(level_nr)


func _unhandled_input(event: InputEvent) -> void:
	if betrachtung_offen:
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			match (event as InputEventKey).keycode:
				KEY_G, KEY_ENTER, KEY_SPACE:
					_betrachtung_aufnehmen()
				KEY_ESCAPE:
					_betrachtung_schliessen()
		return
	if dialog_laeuft:
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			if (event as InputEventKey).keycode == KEY_SPACE or (event as InputEventKey).keycode == KEY_ENTER:
				dialog_skip = true
		return
	if event is InputEventMouseMotion:
		hover_cell = _mouse_cell((event as InputEventMouseMotion).position)
		_update_info()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if dev:
				_dev_klick(_mouse_cell(mb.position), mb.shift_pressed)
			else:
				_try_move(_mouse_cell(mb.position))
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and dev:
			if dev_sel == null:
				_msg("Erst mit Linksklick einen Gegenstand wählen.")
			else:
				var rc := _mouse_cell(mb.position)
				if Raster.in_bounds(rc):
					_dev_verschieben(rc)
	elif event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		if k.keycode == KEY_F2:
			if not OS.has_feature("web"):
				_dev_umschalten()
			return
		if k.keycode == KEY_F3 and not dev:
			absicht_sichtbar = not absicht_sichtbar
			_refresh()
			return
		if dev:
			return
		match k.keycode:
			KEY_SPACE, KEY_ENTER:
				if ende == 1 and level_nr + 1 < levels.size():
					_level_laden(level_nr + 1)
				else:
					_end_turn()
			KEY_E:
				_aktion_waehlen("kommunikation")
			KEY_K:
				_aktion_waehlen("koerper")
			KEY_W:
				_aktion_waehlen("emotion")
			KEY_X:
				_koffer_waehlen()
			KEY_ESCAPE:
				if vorschau != "":
					_vorschau_loeschen()
					_msg("")
					_refresh()
			KEY_B:
				_baby_nehmen_absetzen()
			KEY_S:
				_baby_schreien()
			KEY_F:
				_maedchen_festhalten()
			KEY_G:
				_aufheben_zeigen()
			KEY_1:
				_waehle(vater)
			KEY_2:
				_waehle(maedchen)
			KEY_3:
				_waehle(baby)
			KEY_R:
				if not busy:
					_level_laden(level_nr)
