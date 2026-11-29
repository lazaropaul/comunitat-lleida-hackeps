/// Cadenes que OpenStreetMap no marca amb `brand` i que, per tant, la
/// consulta no pot excloure. L'app només vol comerç local de proximitat:
/// fora les cadenes estrangeres i les grans empreses espanyoles o catalanes.
///
/// Llista revisada a mà a partir dels noms de les botigues de Lleida
/// (novembre 2026). Es compara amb el nom normalitzat (minúscules, sense
/// accents ni signes). Per afegir-ne una, posa-la a la llista que toqui.
///
/// No hi són, a propòsit: les cooperatives d'òptics independents (Federòptics,
/// Natural Optics), Gamma (cooperativa de botigues independents) ni negocis
/// locals amb 2–3 botigues a Lleida (Cansaladeries Carner, Forn M. Serra…).
library;

/// Cadenes estrangeres.
const foreignChains = [
  'afflelou', 'audika', 'bijou brigitte', 'cex', 'digi store', 'glassdrive',
  'honda power products', 'jardiland', 'jazztel', 'kiko make up milano', 'lycamobile',
  'ricoh', 'toyota plus', 'vulco', 'zeeman',
];

/// Grans empreses i cadenes espanyoles o catalanes.
const bigSpanishOrCatalanChains = [
  'adolfo dominguez', 'blanco', 'blanco for men', 'bonarea cash carry', 'dormity',
  'dormity com', 'drim', 'esclat', 'famaliving', 'gafas es', 'gros mercat lleida',
  'growbarato net', 'halcon viatges', 'k tuin apple premium reseller', 'kibuc', 'kukuxumus',
  'macson', 'magatzem del perruquer', 'merkal calcats', 'pc box', 'peluquerias low cost',
  'punto blanco', 'rodi', 'rodi motor service', 'rodi motor services', 'salas', 'saltoki',
  'saltoki home', 'santiveri', 'singularu', 'tiendanimal', 'unipreus', 'veritas',
  'viatges el corte ingles', 'wala',
];

final _chains = {...foreignChains, ...bigSpanishOrCatalanChains};

/// "Viatges El corte inglés" → "viatges el corte ingles"
String normalizeShopName(String name) {
  const from = 'àáâäèéêëìíîïòóôöùúûüçñ·';
  const to = 'aaaaeeeeiiiioooouuuucn ';
  final lower = name.toLowerCase();
  final buf = StringBuffer();
  for (final ch in lower.split('')) {
    final i = from.indexOf(ch);
    buf.write(i >= 0 ? to[i] : ch);
  }
  return buf.toString().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
}

/// true si el nom és d'una cadena de la llista (no és comerç local).
bool isChainShop(String? name) => name != null && _chains.contains(normalizeShopName(name));
