# Comunitat Lleida

Projecte de la HackEPS 2026 per a l'Ajuntament de Lleida.

Una app mòbil on els veïns de Lleida veuen la ciutat en un mapa i ajuden a cuidar-la. Al mapa hi ha els contenidors, les parades de bus, els comerços i la deixalleria mòbil. Si algú troba un problema a la via pública (un contenidor ple, una vorera trencada, un fanal que no va), el pot avisar en pocs segons: una foto, el lloc i una descripció, que també es pot dictar amb la veu.

Funciona com una petita xarxa social. Els avisos surten en un feed, l'Ajuntament hi pot respondre i canviar-ne l'estat, i qui col·labora guanya punts: per avisar, per reciclar o per fer servir el transport públic. Amb els punts hi ha rànquings i recompenses en comerços de la ciutat, que es validen amb un QR.

## Com està fet

- **App** (`lleida_map/`): Flutter, en català, castellà i anglès.
- **Backend** (`backend/`): FastAPI amb Tiger Data (PostgreSQL amb PostGIS i TimescaleDB) i Auth0 per iniciar sessió. El dictat per veu es transcriu amb Google Gemini.
- **Desplegament** (`deploy/`): Docker Compose.

## Documentació

- Posar-ho en marxa en local: [docs/local-run.md](docs/local-run.md)
- API: [docs/api.md](docs/api.md)
- Com es connecten l'app i el backend: [docs/integration-contract.md](docs/integration-contract.md)
- Desplegament: [docs/deployment.md](docs/deployment.md)
