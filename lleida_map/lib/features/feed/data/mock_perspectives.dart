import '../../../models/incident.dart';
import '../models/perspective.dart';

/// Com afecta cada tipus d'incidència a cada perfil, amb textos fixos.
/// Amb el backend, la IA les escriu per a cada incidència concreta
/// (`GET /reports/{id}/perspectives`); aquests es fan servir sense backend i
/// mentre no arriben (o si la petició falla). El backend en té una còpia per
/// quan no pot fer servir la IA (backend/app/services/perspectives.py).
List<PerspectiveImpact> mockPerspectives(IncidentType type) {
  PerspectiveImpact p(CitizenProfile profile, int score, String comment) =>
      PerspectiveImpact(profile: profile, score: score, comment: comment);

  switch (type) {
    case IncidentType.contenidorPle:
    case IncidentType.contenidorTrencat:
    case IncidentType.residusFora:
    case IncidentType.abocament:
      return [
        p(CitizenProfile.neighbour, -2, 'Males olors i brutícia davant de casa.'),
        p(CitizenProfile.elderly, -2, 'Les bosses ocupen la vorera i obliguen a baixar a la calçada.'),
        p(CitizenProfile.shopkeeper, -1, 'Fa mala imatge als clients que passen.'),
        p(CitizenProfile.nightWoman, -1, 'De nit, un racó brut i fosc es percep més insegur.'),
        p(CitizenProfile.youth, 0, 'Molesta, però no canvia gaire el seu dia a dia.'),
      ];
    case IncidentType.paradaMalmesa:
    case IncidentType.paradaSenseInfo:
      return [
        p(CitizenProfile.elderly, -2, 'Sense banc ni horaris, esperar el bus es fa molt difícil.'),
        p(CitizenProfile.youth, -1, 'És el seu transport principal per anar a classe.'),
        p(CitizenProfile.nightWoman, -1, 'Esperar de nit sense saber quan passa el bus genera inseguretat.'),
        p(CitizenProfile.neighbour, -1, 'Més gent agafa el cotxe i augmenta el trànsit.'),
        p(CitizenProfile.shopkeeper, 0, 'Poc impacte directe al comerç.'),
      ];
    case IncidentType.calcada:
      return [
        p(CitizenProfile.elderly, -2, 'Risc alt de caiguda, sobretot amb caminador o cadira de rodes.'),
        p(CitizenProfile.neighbour, -1, 'Cotxets i carros de la compra s\'hi encallen.'),
        p(CitizenProfile.shopkeeper, -1, 'Costa més arribar a la botiga.'),
        p(CitizenProfile.youth, 0, 'Ho esquiven sense problema.'),
        p(CitizenProfile.nightWoman, -1, 'De nit no es veu i és fàcil ensopegar.'),
      ];
    case IncidentType.enllumenat:
      return [
        p(CitizenProfile.nightWoman, -2, 'Evita passar-hi i fa una volta més llarga per tornar a casa.'),
        p(CitizenProfile.elderly, -2, 'Risc de caiguda per no veure els desnivells.'),
        p(CitizenProfile.neighbour, -1, 'Sensació d\'abandonament del barri.'),
        p(CitizenProfile.shopkeeper, -1, 'Menys gent passeja pel carrer al vespre.'),
        p(CitizenProfile.youth, 0, 'Hi continuen passant, però amb menys seguretat.'),
      ];
    case IncidentType.altres:
      // Exemple de conflicte: la mateixa situació afavoreix uns i perjudica altres.
      return [
        p(CitizenProfile.neighbour, -2, 'No poden descansar el cap de setmana.'),
        p(CitizenProfile.youth, 1, 'És un dels pocs llocs on poden trobar-se sense gastar.'),
        p(CitizenProfile.shopkeeper, 1, 'Els bars de la zona fan més caixa.'),
        p(CitizenProfile.nightWoman, 1, 'Una plaça amb gent es percep més segura que una de buida.'),
        p(CitizenProfile.elderly, -1, 'El soroll i la brutícia de l\'endemà els afecta més.'),
      ];
  }
}
