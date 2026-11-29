# Containers added by citizens API (`/pois`)

When OpenStreetMap lacks a recycling container, a citizen adds it from the map, standing next to it. Until now it was saved only on the phone (`LocalUserPoiStore`); with these endpoints everyone sees it. Migration `0009` (table `pois`). It moves into [api.md](api.md) once everything is merged.

Same rules as the rest of the API: errors are `{"detail": "<code>"}`, times are UTC ISO 8601. "Profile" means a token plus a finished onboarding (otherwise 401 `not_authenticated` / 403 `onboarding_required`). "Staff" means the `reports:moderate` permission.

**The JSON is the app's `Poi.toJson()` / `Poi.fromJson()`**: send `poi.toJson()` as it is, and read each item with `Poi.fromJson` (the extra `author` and `created_at` are ignored by it).

## Endpoints

| Method | Path | Auth | Notes |
|---|---|---|---|
| GET | `/pois?bbox=minLng,minLat,maxLng,maxLat&limit=500` | Optional | `{"items": [PoiOut], "truncated": bool}`, newest first. Same `bbox` rules as `/reports/map`: at most 1° per side, 422 `invalid_bbox` otherwise. `limit` 1–1000; `truncated: true` means there are more: zoom in. A bad token is still 401 |
| POST | `/pois` | Profile | `{id, layer, lat, lon, name?, tags}` → **201** `PoiOut`. See [Adding a container](#adding-a-container) |
| DELETE | `/pois/{id}` | Profile | **204**. Its author, or staff. 404 `poi_not_found`, 403 `not_allowed` |

### Shapes

```jsonc
// POST /pois body: what Poi.toJson() gives
{"id": "user-1764420000000000", "layer": "vidre", "lat": 41.6153, "lon": 0.6249, "name": null,
 "tags": {"amenity": "recycling", "recycling_type": "container", "source": "user",
          "created_at": "2026-11-29T10:00:00.000Z", "recycling:glass_bottles": "yes",
          "note": "Al costat de la farmàcia"}}

// PoiOut: the same, plus who added it and when
{"id": "user-1764420000000000", "layer": "vidre", "lat": 41.6153, "lon": 0.6249, "name": null,
 "tags": {"amenity": "recycling", "recycling_type": "container", "source": "user", "…": "…"},
 "author": {"id": "…", "username": "marta.pardinyes", "display_name": "Marta Puig",
            "avatar_url": null, "neighborhood": "Pardinyes"},   // null if the account was deleted
 "created_at": "2026-11-29T10:00:01.234567Z"}
```

`layer` is one of the app's `PoiLayer` names: `busStop`, `envasos`, `paper`, `vidre`, `organica`, `rebuig`, `illa`, `deixalleria`, `altres`.

## Adding a container

- **`id`** is the app's own, so a container saved offline keeps its id when it's uploaded: `^user-[0-9A-Za-z_-]{1,60}$` (the app makes `user-<microseconds>`). Anything else is 422.
- **Where**: `lat`/`lon` inside the municipality of Lleida (the same box as reports), or 422 with `location_outside_lleida` in `detail[].msg`.
- **`name`**: optional, up to 120 characters, trimmed. Empty becomes `null`.
- **`tags`**: required (it can be `{}`), an object of string → string. Keys 1–64 characters, values up to 200. At most 30 tags **counting `source`**: more is 422 with `too_many_tags` in `detail[].msg`. Numbers, booleans, `null`s or nested objects as values are 422.
- **`source` is always `"user"`**: the server sets it, whatever was sent (or if it was missing), so `Poi.isUserAdded` is true for every container from this API.
- **409 `poi_exists`**: that id is already saved (by you or anyone). When retrying an upload that may have gone through, treat it as done. A known id is 409 even if your day is already full.
- **429 `daily_limit_reached`**: at most **20 per person per day** (Europe/Madrid days, the same as the points' daily limits). Deleting one frees its place.
- No points are awarded for adding a container.

## Removing one

`DELETE /pois/{id}`: the person who added it, or staff (to remove a fake or a duplicate). If the author's account was deleted, the container stays on the map with `author: null`, and only staff can remove it.

## Error codes

| HTTP | `detail` | What the app should do |
|---|---|---|
| 401 | `not_authenticated` / `invalid_token` | POST/DELETE without a token, or any route with a bad one: log in again |
| 403 | `onboarding_required` | Send the user to the username screen |
| 403 | `not_allowed` | Not yours and not staff: hide the delete button for others' containers |
| 404 | `poi_not_found` | Already removed: drop it from the map |
| 409 | `poi_exists` | Already uploaded: mark it as synced |
| 422 | `invalid_bbox`, field errors | Fix the request. `detail[].msg` contains `location_outside_lleida` or `too_many_tags` for those cases |
| 429 | `daily_limit_reached` | "You've added 20 containers today, try again tomorrow" |

## Demo data

`scripts/seed.py` adds 8 containers by demo users (ids `user-seed-1` … `user-seed-8`, in Pardinyes, Cappont, the Centre Històric, Balàfia, the Secà, la Bordeta and Universitat), and `--clear` removes them (`scripts/seed_pois.py`).
