# Configuració de plataforma

Després de `flutter create lleida_civic` i copiar `pubspec.yaml` i `lib/` a sobre,
cal afegir això als fitxers que genera Flutter. Sense això, la ubicació no funciona
(a iOS l'app es tanca en demanar permís).

## Android — `android/app/src/main/AndroidManifest.xml`

Dins de `<manifest>`, abans de `<application>`:

```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
```

`INTERNET` fa falta a la versió release per carregar el mapa i les dades d'OSM.

## iOS — `ios/Runner/Info.plist`

Dins del `<dict>` principal:

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>Fem servir la teva ubicació per mostrar-te al mapa i validar els avisos que reportes.</string>
```

### Càmera i galeria (fotos de les incidències)

També a `ios/Runner/Info.plist` (Android no necessita permisos extra per a `image_picker`):

```xml
<key>NSCameraUsageDescription</key>
<string>Fem servir la càmera per adjuntar fotos a les incidències que reportes.</string>
<key>NSPhotoLibraryUsageDescription</key>
<string>Pots triar una foto de la galeria per adjuntar-la a una incidència.</string>
```

Aquests canvis ja estan aplicats als fitxers d'aquest repositori.
