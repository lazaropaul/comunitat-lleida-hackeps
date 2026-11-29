# Feed social (parte de Mireia)

El feed es la parte de red social de la app: incidencias del barrio, estadísticas compartidas estilo Strava, resumen mensual estilo Wrapped y toda la gamificación (puntos, niveles, rachas, retos, rankings). Por qué cada mecanismo: [psicologia-engagement.md](psicologia-engagement.md).

Vive dentro de la app de Miriam (`lleida_map/`). Una sola app Flutter con tres pestañas: **Mapa · Comunitat · Perfil**.

## Cómo arrancarlo

```
cd lleida_map
flutter pub get
flutter run -d chrome
flutter test
```

## Estructura

```
lleida_map/lib/
  main.dart                 Idiomas + AppShell (cambio mínimo sobre el de Miriam)
  app_shell.dart            Pestañas Mapa / Barri / Perfil
  core/locale_controller.dart   Idioma elegido o del dispositivo
  l10n/                     Textos ca / es / en (ARB)
  features/feed/
    feed.dart               Importar solo este archivo desde fuera
    models/                 Post, UserProfile, PerspectiveImpact, MonthlyWrap...
    gamification/           Puntos, bonus, niveles
    data/
      feed_repository.dart            Interfaz con el backend
      demo_feed_repository.dart       Incidencias reales del mapa + datos de ejemplo
      gamified_incident_repository.dart   Da puntos cuando el mapa reporta o confirma
      mock_perspectives.dart          Sustituto de la IA de perspectivas
    state/feed_controller.dart
    screens/  widgets/
lleida_map/test/feed_test.dart
```

## Idiomas

- Catalán, castellano e inglés (`lib/l10n/app_*.arb`). La plantilla es `app_ca.arb`.
- Se usa el idioma del móvil o del navegador. Si no es ninguno de los tres, inglés. Si no se puede saber, catalán.
- En Perfil hay un selector de idioma (icono de traducir) que guarda la elección.
- Para añadir un texto: ponerlo en los tres ARB y usar `context.l10n.miTexto` (importando `l10n/l10n.dart`). `flutter run` regenera las clases solo.

## Integración con Miriam (mapa)

- El feed usa sus modelos `Incident` e `IncidentType` y su `IncidentRepository`. No hay modelo de incidencia duplicado.
- "Jo també ho he vist" en el feed llama a su `setVote(..., Vote.suport)`. Es el mismo dato que el apoyo del mapa.
- El mapa recibe un `GamifiedIncidentRepository` que envuelve el suyo: reportar o apoyar desde el mapa suma puntos y refresca el feed sin tocar `map_screen.dart`.
- La identidad es su `UserIdentity`.
- Ideas para el mapa: botones "He reciclado aquí" en un contenedor y "He cogido el bus aquí" en una parada que llamen a `feedController.registerAction(CivicActionType.recycle / publicTransport)`. Ahora mismo se hace desde el botón "Registra" del feed.
- "Ver en el mapa" cambia a la pestaña del mapa. Si el mapa expone una forma de centrarse en un punto, se puede conectar en `app_shell.dart`.

## Passos (caminar en lloc del cotxe)

- `state/step_tracker.dart` llegeix el podòmetre del mòbil (paquet `pedometer`, permís d'activitat física a Android i `NSMotionUsageDescription` a iOS).
- El sensor dona els passos des que es va encendre el mòbil: es guarda el valor del principi del dia i un historial per dia (`shared_preferences`). Aguanta reinicis del mòbil.
- `models/walk_savings.dart` calcula què t'estalvies: 0,75 m per passa, 0,15 kg de CO₂ i 0,10 € de gasolina per km de cotxe.
- Cada 2.000 passos suma punts (`CivicActionType.walk`, 5 punts).
- La targeta surt al feed (avui) i al perfil (avui i mes). Al web i a l'escriptori no hi ha sensor: es veuen dades d'exemple marcades com a tals.

## QR de parades i comerços

- A "Registra", "He agafat el bus" i "He comprat al comerç del barri" obren l'escàner (`screens/qr_scan_screen.dart`, paquet `mobile_scanner`, funciona també al web amb la webcam).
- Format del QR: `lleida:bus:<id>:<nom>` o `lleida:comerc:<id>:<nom>` (`models/qr_place.dart`). Amb QR vàlid els punts base es doblen; sense QR es pot registrar igualment amb els punts normals.
- Lector QR genèric: icona de QR a dalt del feed i "Escaneja un QR" a "Registra". Reconeix sol si és parada, comerç o val.
- Contra les trampes (`state/qr_verifier.dart`): el QR no porta la ubicació, la sap el registre de llocs (`QrPlace.registry`, al backend serà una taula). Cal ser a menys de 150 m i el mateix lloc només compta un cop cada 2 h (bus) o 20 h (comerç). Així una foto del QR no serveix des de casa.
- Per a la demo hi ha el botó "Simula l'escaneig": fa com si escanejessis estant al lloc. NFC queda per més endavant: el mateix text es pot gravar en una etiqueta NFC.
- Backend: la validació (distància i temps entre usos) s'hauria de repetir al servidor, amb `POST /qr/validate {code, lat, lon}`.

## Premis als comerços

- Perfil → "Bescanvia punts als comerços" (`screens/rewards_screen.dart`). Premis d'exemple a `DemoFeedRepository`.
- Es gasta el saldo (`balance`: punts guanyats menys gastats). El nivell es calcula amb els guanyats, així gastar no fa baixar de nivell.
- El val surt amb un QR (`lleida:val:<codi>`, paquet `qr_flutter`) i el codi en text, vàlid 30 dies.
- Backend: `GET /rewards`, `GET /vouchers`, `POST /rewards/{id}/redeem` i un endpoint perquè el comerç validi el val.

## Panell de l'Ajuntament

- Perfil → "Mode Ajuntament (demo)" → "Obre el panell" (`screens/admin_screen.dart`). **Pendent:** que no sigui un interruptor sinó que depengui de l'usuari (rol d'Ajuntament a Auth0); l'interruptor es manté només per a la demo.
- Pestanya "Barris" (`screens/admin_flows.dart`, `models/barri_flow.dart`): mapa amb un cercle per barri (reports rebuts) i línies del barri on viu qui reporta al barri on reporta; tocant un barri es veu cap a on es mouen els seus veïns. També la taula creuada i "On cal reforçar" (barris amb menys reports, amb botons per posar-hi més premis o un repte diari). Les dades són un històric de demo més les incidències actuals; al backend: `GET /stats/report-flows` amb `{from, to, count}`.
- Comptadors i llista d'incidències per fase (Rebuda, En curs, Resolta). "Respon" permet canviar la fase i escriure el missatge, amb plantilles.
- Per donar-la per **resolta cal adjuntar una foto de prova** (càmera o galeria; al web, la webcam amb `CameraCaptureScreen`). La foto surt dins la resposta oficial del feed i es pot ampliar. Backend: `photo` a `POST /reports/{id}/updates`, obligatòria si `stage = resolved`.
- La resposta surt al feed en blau i fixada 3 dies. Si es dona per resolta una incidència pròpia, suma els punts de "incidència resolta".
- Backend: rol d'Ajuntament a Auth0 i `POST /reports/{id}/updates`. Ara la fase no canvia l'estat de la incidència al mapa (`IncidentStatus`); caldria que el backend ho fes.

## Aspecte

- Paleta "Sàlvia i préssec" a `feed_style.dart` (verd sàlvia, préssec per a recompenses i blau suau per a l'Ajuntament). La targeta de nivell és clara.
- Logo de la Paeria a dalt del feed i del mapa (`PaeriaBrand`, `assets/brand/`).
- El rànquing és a dalt del feed. Amb el mode competició apagat només desapareix el rànquing individual; la lliga de barris es manté.

## Respuestas del Ajuntament (tiquets)

- Cada incidencia lleva un seguimiento **Rebuda → En curs → Resolta** (`TicketStage`, igual que `ReportStatus` del backend: `open`, `in_progress`, `resolved`).
- Al reportar llega un acuse automático de "rebuda" (no se fija).
- Las respuestas escritas por el Ajuntament (`OfficialUpdate`) y sus comentarios (`Comment.official`) salen en azul, con la etiqueta "Fixat", y arriba del feed y de los comentarios durante 3 días.
- Ahora son datos de ejemplo en `DemoFeedRepository` y las que se escriben desde el panel del Ajuntament.

## Integración con Paul (backend)

- `FeedRepository` es la interfaz: implementarla con HTTP y cambiar `DemoFeedRepository` en `app_shell.dart`.
- Ya alineado con su plan: likes (`like_count`, `liked_by_me`), comentarios, seguir usuarios, `/feed` y `/explore` con paginación por cursor.
- Falta en el backend para esta parte:
  1. **Puntos, racha, nivel y reto del día.** Se pueden calcular desde `activity_events` (añadir eventos `recycled`, `bus_trip`, `supported`).
  2. **Perspectivas por perfil (IA).** Para cada incidencia, lista de `{profile, score -2..2, comment}` con los perfiles `neighbour`, `youth`, `shopkeeper`, `night_woman` y `elderly`. Que respete el idioma (`Accept-Language`).
  3. **Wrap mensual (IA):** estadísticas del mes, `archetype` y `archetype_description`.
  4. **Rankings:** individual de Lleida, de vecinos del barrio y de barrios.
  5. **Respuestas oficiales:** lista de `{stage, message, at}` por incidencia y comentarios con `official: true`. También un rol de administrador del Ajuntament en Auth0.
- Ojo: las categorías de incidencia del backend (`sidewalk`, `bins`...) no coinciden con los tipos del mapa (`contenidorPle`, `paradaMalmesa`...). Hay que acordar una sola lista.
