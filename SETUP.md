# XCTracker – Setup

XCTracker ist eine Flutter-App für Gleitschirm-/Drachenflieger, die den
Kerngedanken von **igc2kmz** (Flugaufzeichnungen auswerten & visualisieren)
auf's Handy bringt – plus Live-Aufzeichnung, Variometer und XC-Scoring.

## Funktionsumfang

- **Live-Tracking**: GPS-Aufzeichnung während des Fluges, Export als IGC-Datei
- **IGC-Analyse** (Tab "Analyse"): bestehende `.igc`-Dateien importieren,
  auswerten (Distanz, Höhenprofil, Steig-/Sinkwerte, XC-Score) und als
  **KMZ** exportieren/teilen (öffnet in Google Earth) – das ist die direkte
  Entsprechung zu igc2kmz
- **Variometer**: akustisches/visuelles Vario-Instrument, Thermik-Erkennung
- **XC-Scoring**: freie Distanz, Strecke & Rückkehr, flaches & FAI-Dreieck
  (vereinfachte Annäherung an die FAI/DHV-Regeln, siehe
  `lib/services/xc_calculator.dart`)
- **Karte**: Live-Track, Lufträume (openAIP), XC-Dreieck
- **Externe Geräte**: Bluetooth-LE-Anbindung an Skytraxx/BlueFlyVario/Flytec
  & Co. über NMEA (GGA + LK8EX1)
- **Live-Tracking-Upload**: periodische Positionsübertragung an einen
  konfigurierbaren Server (z.B. LiveTrack24 – Payload-Format ggf. anpassen)

## Projektstruktur

```
lib/
  main.dart
  models/          # Flight, FlightPoint, XcResult, Airspace
  services/        # GPS, BLE, Airspace, XC-Berechnung, IGC-Import/-Export, KMZ
  screens/         # Karte, Flug, Vario, XC, Analyse, Einstellungen
android/
  app/src/main/AndroidManifest.xml   # Berechtigungen (GPS, Bluetooth, ...)
```

Die Android-Plattformdateien (Gradle-Wrapper, `MainActivity.kt`, Icons, ...)
sind **nicht** eingecheckt – sie werden beim Build automatisch erzeugt
(siehe unten), damit hier kein von Hand nachgebauter Gradle-Wrapper
gepflegt werden muss.

## Lokal bauen

```bash
flutter create --platforms=android --org com.xctracker .   # einmalig: Android-Grundgerüst erzeugen
flutter pub get
flutter run                                                  # oder: flutter build apk --release
```

`flutter create .` überschreibt keine bereits vorhandenen Dateien (z.B.
unser `AndroidManifest.xml`), sondern ergänzt nur die fehlenden
Plattformdateien. Der GitHub-Actions-Workflow (`.github/workflows/main.yml`)
macht genau das automatisch und lädt danach eine fertige APK als Artefakt
hoch.

## Bekannte Einschränkungen / nächste Schritte

- Live-Tracking läuft nur im Vordergrund (kein natives
  Foreground-Service für Hintergrund-Aufzeichnung implementiert).
- Der Live-Tracking-Upload nutzt ein generisches HTTP-Format – für einen
  konkreten Anbieter (LiveTrack24 o.ä.) muss das Payload-Format in
  `lib/services/live_tracking_service.dart` an dessen echte API angepasst
  werden.
- Die XC-Wertung ist eine Näherung (Stichproben-basiert), keine vollständige
  Online-Contest-Optimierung.
- Akustische Vario-Alarme (Paket `audioplayers` ist bereits in der
  `pubspec.yaml` vorbereitet) sind noch nicht angebunden.
