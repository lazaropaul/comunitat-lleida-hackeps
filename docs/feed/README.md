# Feed social (parte de Mireia)

El feed es la parte de red social de la app: incidencias del barrio, estadísticas compartidas estilo Strava, resumen mensual estilo Wrapped y toda la gamificación (puntos, niveles, rachas, retos y liga de barrios). Las decisiones de diseño están justificadas en [psicologia-engagement.md](psicologia-engagement.md).

## Estructura

```
lib/
  main.dart                      Shell provisional (pestañas Mapa y Barri)
  core/theme.dart
  features/feed/
    feed.dart                    Importar solo este archivo desde fuera
    models/                      Post, UserProfile, PerspectiveImpact, MonthlyWrap...
    gamification/points_engine.dart   Puntos, bonus, niveles
    data/feed_repository.dart    Interfaz con el backend
    data/mock_feed_repository.dart    Datos de ejemplo de Lleida
    state/feed_controller.dart   Estado (ChangeNotifier, sin dependencias)
    screens/                     Feed, compartir semana, Wrap mensual
    widgets/                     Tarjetas
test/points_engine_test.dart
```

No usa paquetes externos, así que no debería chocar con lo que elijáis para el mapa o el backend.

## Cómo arrancarlo

```
flutter create . --project-name comunitat_lleida --platforms=web,android,ios
flutter pub get
flutter run -d chrome
flutter test
```

`flutter create .` genera las carpetas de cada plataforma sin tocar `lib/`.

## Para Miriam (mapa)

- Cuando el usuario haga una acción desde el mapa, llamar a:
  ```dart
  feedController.registerAction(CivicActionType.report);          // reporta incidencia
  feedController.registerAction(CivicActionType.recycle);         // recicla en un contenedor
  feedController.registerAction(CivicActionType.publicTransport); // valida viaje en bus
  ```
  Esto suma puntos, avanza el reto del día y enseña el aviso de "+X punts".
- Para que una incidencia nueva salga en el feed al momento: `feedController.addPost(post)`.
- `ReportCategory` ya incluye `container` y `busStop`, que son los tipos de punto del mapa.
- `PostLocation` (lat, lng, placeName) es la ubicación de la incidencia. El feed llama a `onOpenMap(location)` cuando se toca el lugar, para centrar el mapa ahí.
- La pestaña "Mapa" de `main.dart` es provisional: tiene botones para simular acciones. Sustituir `_MapPlaceholder` por vuestra pantalla.

## Para Paul (backend e IA)

- Implementar `FeedRepository` (en `data/feed_repository.dart`) contra el backend y cambiar `MockFeedRepository()` en `main.dart`.
- Todos los modelos tienen `fromJson` / `toJson`, así que el formato JSON ya está definido.
- Los puntos se calculan en el cliente para dar feedback inmediato, pero lo ideal es que el backend los recalcule con las mismas reglas (`PointsEngine.basePoints`) para evitar trampas.
- **IA, dos puntos de uso:**
  1. **Perspectivas de cada incidencia** (`Post.perspectives`). Al crear una incidencia, la IA genera para cada perfil (`neighbour`, `youth`, `shopkeeper`, `nightWoman`, `elderly`) una puntuación de -2 a +2 y una frase. Es lo que pide el reto: ver que la misma situación afecta distinto a cada perfil. Formato:
     ```json
     [{"profile": "neighbour", "score": -2, "comment": "No poden descansar el cap de setmana."}]
     ```
  2. **Arquetipo del Wrap mensual** (`MonthlyWrap.archetype` y `archetypeDescription`). A partir de las estadísticas del mes, la IA genera un nombre ("Guardiana de Cappont") y dos frases en positivo.

## Encaje con la demo del reto

| Requisito | Dónde se ve |
|---|---|
| 2 situaciones de civismo | Incidencias del feed (contenedor desbordado, ruido en la plaza, farolas apagadas) |
| 3 o más perfiles | Panel "Com afecta a cadascú" (5 perfiles) |
| Decisiones del usuario | Confirmar incidencias, reportar, reciclar, coger el bus |
| Efecto distinto por perfil | Barras -2..+2 por perfil; el ruido en la plaza perjudica al vecindario y beneficia al jovent y al comercio |
| IA real | Generación de perspectivas y del arquetipo mensual |

## Pendiente

- Comentarios (ahora solo se muestra el número).
- Exportar la tarjeta del Wrap como imagen para Instagram (`RepaintBoundary` + `share_plus`).
- Notificaciones (máximo una al día y en positivo).
- Cuando haya backend: racha y protector de racha calculados en servidor.
