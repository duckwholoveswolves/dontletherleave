@tool
class_name Level
extends Node3D
## Ein Level. Der Raum (Boden, Wände) wird automatisch gebaut.
## Alles andere sind Gegenstand-Knoten, die du als Kinder dieses Knotens
## im Godot-Editor platzierst. Pflicht: je ein Gegenstand der Art VATER, MUTTER, KOFFER
## und TUER. MAEDCHEN, BABY und BEWEIS sind optional.

@export var titel: String = "Wohnzimmer"
@export_multiline var einleitung: String = ""
## So viele Runden muss sie aufgehalten werden. 0 = keine Begrenzung (Sieg nur durch Einsicht).
@export var zuege_bis_sieg: int = 0
## Wie oft der Vater sie ansprechen darf (hält sie einen Zug auf).
@export var worte: int = 3
## Wie viele Felder die Mutter pro Zug läuft.
@export var sie_tempo: int = 5
## Wie viele Felder der Vater pro Zug läuft.
@export var tempo_vater: int = 4
@export var tempo_maedchen: int = 3
## 0 = das Baby kann sich nicht selbst bewegen.
@export var tempo_baby: int = 0
## Dialog zu Beginn des Levels, eine Zeile pro Sprechblase, z. B. "Mutter: Ich gehe."
## Sprecher: Mutter (Frau), Vater (Mann), Mädchen, Baby.
@export var dialog_anfang: Array[String] = []
## Text, der beim Zeigen auf sie erscheint.
@export var sie_text: String = "Sie hat ihre Sachen gepackt."


func _ready() -> void:
	_raum_bauen()


func _raum_bauen() -> void:
	var raum := Node3D.new()
	raum.name = "Raum"
	add_child(raum)
	for x in Raster.N:
		for y in Raster.N:
			var c := Vector2i(x, y)
			var col := Color(0.64, 0.46, 0.31) if (x + y) % 2 == 0 else Color(0.57, 0.40, 0.27)
			Raster.box(raum, Vector3(0.96, 0.2, 0.96), Raster.cell_to_world(c) + Vector3(0, -0.1, 0), col)
	var wand := Color(0.82, 0.78, 0.70)
	var n := float(Raster.N)
	Raster.box(raum, Vector3(n + 0.4, 1.9, 0.2), Vector3(0, 0.85, -n / 2.0 - 0.1), wand)
	Raster.box(raum, Vector3(0.2, 1.9, n + 0.4), Vector3(-n / 2.0 - 0.1, 0.85, 0), wand)
	# Fenster und Bild
	Raster.box(raum, Vector3(1.6, 0.9, 0.05), Vector3(2.2, 1.0, -3.97), Color(0.55, 0.72, 0.9))
	Raster.box(raum, Vector3(0.05, 0.7, 1.0), Vector3(-3.97, 1.0, -1.0), Color(0.75, 0.5, 0.3))


func gegenstaende() -> Array[Gegenstand]:
	var out: Array[Gegenstand] = []
	for k in get_children():
		var g := k as Gegenstand
		if g:
			out.append(g)
	return out
