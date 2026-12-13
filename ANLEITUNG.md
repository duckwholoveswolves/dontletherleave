# Lass sie nicht gehen - Anleitung

## Starten
Projekt `raster` im Godot-Projektmanager importieren, F5. Das Spiel startet `main.tscn`.
Beim ersten Öffnen importiert Godot die neuen 3D-Modelle in `modelle/` automatisch.

## Spielidee
Die Mutter holt erst ihren Koffer und läuft dann zur Tür. Du steuerst Vater, Mädchen und Baby und hältst sie auf.
Das Level endet, wenn sie bleibt (ihr Tempo fällt auf 0, oder die Runden des Levels sind um) oder geht.

## Steuerung
- Klick auf eine Figur (oder 1 = Vater, 2 = Mädchen, 3 = Baby): auswählen. Neben der Figur erscheint ein kleines Menü mit ihren Möglichkeiten (Klick oder Taste).
- Klick auf ein blaues Feld: die ausgewählte Figur läuft dorthin
- Leertaste: Runde beenden, dann läuft die Mutter
- F3: ihren geplanten Zug (rot) ein- und ausblenden (standardmäßig aus)
- F2: Entwicklermodus, R: Level neu starten

### Menü des Vaters
Die drei Fertigkeiten zeigen erst eine Vorschau (markierte Felder). Dieselbe Taste oder derselbe Klick nochmal bestätigt, Esc bricht ab. Pro Runde kann der Vater nur eine einsetzen.
- Kommunizieren (E, Level 1): auf sie einreden, direkt neben ihr. Ihr Tempo sinkt dauerhaft um 1. Kostet ein "Wort" (pro Level begrenzt).
- Blockieren (K, Level 1): in den Weg stellen. Sperrt sein Feld und die beiden daneben (quer zur Richtung zu ihr) bis zu ihrem nächsten Zug.
- Emotion (W, Level 1): Wutweinen, direkt neben ihr. Stößt sie ein Feld weg von ihm (nur wenn das Feld dahinter frei ist).
- Tragen / Absetzen (B): Baby nehmen oder absetzen (direkt daneben)
- Aufheben / Ansehen / Zeigen (G): Gegenstand aufheben (z. B. den Revolver), Beweis ansehen und aufnehmen (z. B. das Foto, im Betrachtungsmodus: G = Aufnehmen, Esc = Liegen lassen). Ein aufgenommenes Foto ihr zeigen (direkt neben ihr): ihr Tempo sinkt um 1.
Die Level der Fertigkeiten (`fertigkeiten` in `main.gd`) sind später ausbaubar.

### Mädchen und Baby
- Festklammern / Loslassen (F): das Mädchen klammert sich an ihre Beine (direkt neben ihr): ihr Tempo sinkt um 1.
- Koffer (X): das Mädchen (direkt neben dem Koffer) schiebt ihn ein Feld weiter, einmal pro Runde. Zuerst erscheinen die möglichen Felder, ein Klick auf eins setzt den Koffer dorthin.
- Schreien (S): das Baby schreit (Mutter im Umkreis von 3 Feldern): sie macht einen Schritt auf das Baby zu. Das Baby kann sich nicht bewegen und liegt auf der Kommode.

## Regeln
- Mutter: 5 Felder pro Runde (pro Level einstellbar), erst Koffer, dann Tür. Möbel und Figuren blockieren sie.
- Fällt ihr Tempo auf 0, ist das Level gewonnen.
- Legosteine (rotes Feld mit bunten Steinen): Hier können nur Kinder (das Mädchen) stehen bleiben. Vater und Mutter dürfen darüber laufen, aber nicht darauf stehen bleiben. Ihr Zug endet dann davor.
- Koffer und Tür sind für euch gesperrt.
- Erinnerungen (gelber Rahmen): tritt sie darauf, bleibt sie stehen und hält eine Runde inne.
- Level 1 hat kein Rundenlimit. Verloren: sie erreicht mit dem Koffer die Tür.

## Dialoge und Titel
Im Level-Knoten gibt es die Liste `dialog_anfang`: eine Zeile pro Sprechblase im Format `Sprecher: Text`.
Sprecher sind Mutter (oder Frau), Vater (oder Mann), Mädchen, Baby. Die Zeile `TITEL: Text` blendet eine Titelkarte ein, `SCHWARZ: Text` beginnt das Level über Schwarz (z. B. ein Datum) und blendet dann zur Szene auf. Beide laufen pro Level nur einmal je Spielstart.
Weiter geht es jeweils mit der Leertaste. Level 1: "12. Juni 1973." über Schwarz, "Mutter: Ich gehe.", "Vater: Das kannst du uns nicht antun.", dann der Titel "Lass sie nicht gehen".
Während des Spiels gibt es Sprechblasen zu Ereignissen (ebenfalls mit Leertaste weiter): Mädchen klammert sich ("Geh nicht!"), Baby schreit ("Wääääähh!"), Emotion ("Verstehst du nicht unter welchem Stress ich stehe!"), Kommunizieren ("Aber was sollen wir denn jetzt machen?"), sie nimmt den Koffer ("Ich kann einfach nicht mehr."), sie kommt dem Baby nahe ("Schnief", einmal pro Level). Die Texte stehen in `main.gd` (Funktion `_sag`).

## Entwicklermodus (F2)
Das Level wird frisch geladen, rechts erscheint das Panel.
- Linksklick wählt einen Gegenstand (liegen mehrere auf einem Feld, wählt jeder weitere Klick den nächsten).
- Rechtsklick verschiebt die Auswahl dorthin, auch auf besetzte Felder (z. B. Baby auf die Kommode). Alternativ Shift+Linksklick.
  Baby, Foto und Requisit setzen sich dabei automatisch oben auf das Möbel ("Steht auf Höhe"). Die Tür liegt immer an der linken oder hinteren Wand.
- Im Panel: Level-Werte (Runden, Worte, Tempo), Titel, Text, Farbe, "Steht auf Höhe", bei Möbeln Größe, Höhe und "blockiert".
- + Möbel, + Erinnerung, + Foto, + Legostein, + Requisit legen neue Gegenstände an, "Auswahl löschen" entfernt sie.
- "Speichern" schreibt das Level in seine .tscn-Datei, "Neu laden" verwirft Änderungen.
- F2 nochmal: zurück ins Spiel (nur wenn je ein Vater, Mutter, Koffer und Tür vorhanden sind).

## Ein Level im Editor bearbeiten
1. `levels/level_01.tscn` doppelklicken.
2. Alles im Level sind Knoten vom Typ Gegenstand (Skript `gegenstand.gd`). Die Position rastet automatisch auf das 8x8-Feld ein.
3. Im Inspektor: Art (Möbel, Erinnerung, Tür, Mutter, Vater, Koffer, Mädchen, Baby, Beweis, Requisit, Lego), Titel, Text,
   Größe in Feldern, Höhe, "Steht auf" (Höhe über dem Boden), Farbe, "blockiert", Bild und Bildhöhe,
   und für 3D-Modelle: Modell (z. B. aus `modelle/`), Modell Skalierung (x, y, z) und Modell Drehung (Grad).
4. Pflicht pro Level: je ein Gegenstand der Art Mutter, Vater, Koffer und Tür. Mädchen, Baby, Beweis, Requisit, Lego sind optional.
5. Level-Werte (Wurzelknoten): Titel, Einleitungstext, Dialog, Runden (0 = ohne Limit), Worte, Tempo von Mutter, Vater, Mädchen, Baby.
6. Dem Beweis (Foto) wird unter "Bild" das Foto zugewiesen (Level 1: `bilder/foto.jpg`), sonst zeigt der Betrachtungsmodus ein gezeichnetes Platzhalterfoto.

## Assets
3D-Modelle (KayKit): Sofa, Couchtisch, Fernsehschrank, Kommode (Wickeltisch), Teppich, Kaktus und die Flasche liegen in `modelle/`.
Weitere Modelle stehen im Ordner `assets/` des Elternprojekts und lassen sich einfach nach `modelle/` kopieren und im Inspektor als "Modell" zuweisen.

## Neues Level hinzufügen
`levels/level_02.tscn` duplizieren, umbenennen, bearbeiten, dann in `main.tscn` beim Knoten Main unter "Levels" ans Ende der Liste ziehen.

## Bilder
Die freigestellten Figuren liegen in `bilder/` (vater, mutter, maedchen, baby, koffer, revolver, junge). `junge.png` ist noch nicht im Spiel.
