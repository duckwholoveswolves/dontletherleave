class_name Entwickler
extends PanelContainer
## Entwickler-Panel (F2 im Spiel): Level-Werte und Eigenschaften des ausgewählten
## Gegenstands ändern. Verschieben passiert im Spielfeld per Klick (siehe main.gd).

signal speichern
signal neu_laden
signal spielen
signal neu(art: int)
signal loeschen

var level: Level
var item: Gegenstand
var _sperre := false

var _runden: SpinBox
var _worte: SpinBox
var _tempo_mutter: SpinBox
var _tempo_vater: SpinBox
var _tempo_maedchen: SpinBox
var _tempo_baby: SpinBox
var _auswahl: Label
var _titel: LineEdit
var _text: LineEdit
var _gx: SpinBox
var _gy: SpinBox
var _hoehe: SpinBox
var _steht_auf: SpinBox
var _blockiert: CheckBox
var _farbe: ColorPickerButton
var _item_box: VBoxContainer
var _moebel_box: VBoxContainer


func _zeile(parent: Control, text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(125, 0)
	h.add_child(l)
	parent.add_child(h)
	return h


func _spin(parent: Control, text: String, mn: float, mx: float, step: float) -> SpinBox:
	var h := _zeile(parent, text)
	var s := SpinBox.new()
	s.min_value = mn
	s.max_value = mx
	s.step = step
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(s)
	return s


func _knopf(parent: Control, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	parent.add_child(b)
	return b


func _kopf(parent: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	parent.add_child(l)


func _ready() -> void:
	custom_minimum_size = Vector2(330, 0)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)

	_kopf(v, "ENTWICKLERMODUS")
	_knopf(v, "Spielen (F2)").pressed.connect(func(): spielen.emit())

	_kopf(v, "Level")
	_runden = _spin(v, "Runden (0 = ohne)", 0, 30, 1)
	_worte = _spin(v, "Worte", 0, 30, 1)
	_tempo_mutter = _spin(v, "Tempo Mutter", 1, 10, 1)
	_tempo_vater = _spin(v, "Tempo Vater", 0, 10, 1)
	_tempo_maedchen = _spin(v, "Tempo Mädchen", 0, 10, 1)
	_tempo_baby = _spin(v, "Tempo Baby", 0, 10, 1)
	_runden.value_changed.connect(func(x: float): if not _sperre and level: level.zuege_bis_sieg = int(x))
	_worte.value_changed.connect(func(x: float): if not _sperre and level: level.worte = int(x))
	_tempo_mutter.value_changed.connect(func(x: float): if not _sperre and level: level.sie_tempo = int(x))
	_tempo_vater.value_changed.connect(func(x: float): if not _sperre and level: level.tempo_vater = int(x))
	_tempo_maedchen.value_changed.connect(func(x: float): if not _sperre and level: level.tempo_maedchen = int(x))
	_tempo_baby.value_changed.connect(func(x: float): if not _sperre and level: level.tempo_baby = int(x))

	_kopf(v, "Auswahl")
	_auswahl = Label.new()
	_auswahl.text = "Nichts ausgewählt"
	_auswahl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_auswahl)

	_item_box = VBoxContainer.new()
	v.add_child(_item_box)
	var h := _zeile(_item_box, "Titel")
	_titel = LineEdit.new()
	_titel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_titel)
	var h2 := _zeile(_item_box, "Text")
	_text = LineEdit.new()
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h2.add_child(_text)
	_steht_auf = _spin(_item_box, "Steht auf Höhe", 0, 2, 0.05)
	var h3 := _zeile(_item_box, "Farbe")
	_farbe = ColorPickerButton.new()
	_farbe.custom_minimum_size = Vector2(80, 28)
	_farbe.edit_alpha = false
	h3.add_child(_farbe)

	_moebel_box = VBoxContainer.new()
	_item_box.add_child(_moebel_box)
	_gx = _spin(_moebel_box, "Breite (Felder)", 1, 8, 1)
	_gy = _spin(_moebel_box, "Tiefe (Felder)", 1, 8, 1)
	_hoehe = _spin(_moebel_box, "Höhe", 0, 3, 0.05)
	_blockiert = CheckBox.new()
	_blockiert.text = "blockiert Felder"
	_moebel_box.add_child(_blockiert)

	_titel.text_changed.connect(func(t: String): if not _sperre and item: item.titel = t)
	_text.text_changed.connect(func(t: String): if not _sperre and item: item.text = t)
	_gx.value_changed.connect(func(x: float): if not _sperre and item: item.groesse = Vector2i(int(x), item.groesse.y))
	_gy.value_changed.connect(func(x: float): if not _sperre and item: item.groesse = Vector2i(item.groesse.x, int(x)))
	_hoehe.value_changed.connect(func(x: float): if not _sperre and item: item.hoehe = x)
	_steht_auf.value_changed.connect(func(x: float): if not _sperre and item: item.steht_auf = x)
	_blockiert.toggled.connect(func(b: bool): if not _sperre and item: item.blockiert = b)
	_farbe.color_changed.connect(func(c: Color): if not _sperre and item: item.farbe = c)

	_kopf(v, "Hinzufügen / Löschen")
	_knopf(v, "+ Möbel").pressed.connect(func(): neu.emit(Gegenstand.Art.MOEBEL))
	_knopf(v, "+ Erinnerung (hält sie auf)").pressed.connect(func(): neu.emit(Gegenstand.Art.ERINNERUNG))
	_knopf(v, "+ Foto/Beweis (Einsicht)").pressed.connect(func(): neu.emit(Gegenstand.Art.BEWEIS))
	_knopf(v, "+ Legostein (nur Kinder)").pressed.connect(func(): neu.emit(Gegenstand.Art.LEGO))
	_knopf(v, "+ Requisit (aufhebbar)").pressed.connect(func(): neu.emit(Gegenstand.Art.REQUISIT))
	_knopf(v, "Auswahl löschen").pressed.connect(func(): loeschen.emit())

	_kopf(v, "Level-Datei")
	_knopf(v, "Speichern").pressed.connect(func(): speichern.emit())
	_knopf(v, "Neu laden (verwirft Änderungen)").pressed.connect(func(): neu_laden.emit())
	binde(null, null)


func binde(lv: Level, it: Gegenstand) -> void:
	_sperre = true
	level = lv
	item = it
	if lv != null:
		_runden.value = lv.zuege_bis_sieg
		_worte.value = lv.worte
		_tempo_mutter.value = lv.sie_tempo
		_tempo_vater.value = lv.tempo_vater
		_tempo_maedchen.value = lv.tempo_maedchen
		_tempo_baby.value = lv.tempo_baby
	if it == null:
		_auswahl.text = "Nichts ausgewählt. Klick auf einen Gegenstand im Spielfeld."
		_item_box.visible = false
	else:
		_auswahl.text = "%s (%s)\nRechtsklick auf ein Feld verschiebt ihn dorthin, auch auf ein besetztes (Baby auf die Kommode, Mann auf den Teppich). Alternativ Shift+Klick." % [
			it.titel, Gegenstand.Art.keys()[it.art]]
		_item_box.visible = true
		_moebel_box.visible = it.art == Gegenstand.Art.MOEBEL
		_titel.text = it.titel
		_text.text = it.text
		_gx.value = it.groesse.x
		_gy.value = it.groesse.y
		_hoehe.value = it.hoehe
		_steht_auf.value = it.steht_auf
		_blockiert.button_pressed = it.blockiert
		_farbe.color = it.farbe
	_sperre = false
