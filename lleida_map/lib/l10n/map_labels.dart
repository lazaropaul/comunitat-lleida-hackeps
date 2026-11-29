import '../models/incident.dart';
import '../models/poi.dart';
import 'app_localizations.dart';

/// Textos traduïts per als enums del mapa (els del feed són a
/// features/feed/l10n_labels.dart).
extension PoiLayerL10n on PoiLayer {
  String localized(AppLocalizations l) => switch (this) {
        PoiLayer.busStop => l.layerBusStop,
        PoiLayer.botigaAlimentacio => l.layerFood,
        PoiLayer.botigaRoba => l.layerClothes,
        PoiLayer.botigaElectro => l.layerElectro,
        PoiLayer.botigaBellesa => l.layerBeauty,
        PoiLayer.botigaAltres => l.layerOtherShops,
        PoiLayer.envasos => l.layerEnvasos,
        PoiLayer.paper => l.layerPaper,
        PoiLayer.vidre => l.layerVidre,
        PoiLayer.organica => l.layerOrganica,
        PoiLayer.rebuig => l.layerRebuig,
        PoiLayer.illa => l.layerIlla,
        PoiLayer.deixalleria => l.layerDeixalleria,
        PoiLayer.deixalleriaMobil => l.layerDeixalleriaMobil,
        PoiLayer.altres => l.layerAltres,
      };

  /// La frase llarga de la llegenda.
  String legend(AppLocalizations l) => switch (this) {
        PoiLayer.busStop => l.legendBusStop,
        PoiLayer.botigaAlimentacio => l.legendFood,
        PoiLayer.botigaRoba => l.legendClothes,
        PoiLayer.botigaElectro => l.legendElectro,
        PoiLayer.botigaBellesa => l.legendBeauty,
        PoiLayer.botigaAltres => l.legendOtherShops,
        PoiLayer.envasos => l.legendEnvasos,
        PoiLayer.paper => l.legendPaper,
        PoiLayer.vidre => l.legendVidre,
        PoiLayer.organica => l.legendOrganica,
        PoiLayer.rebuig => l.legendRebuig,
        PoiLayer.illa => l.legendIlla,
        PoiLayer.deixalleria => l.legendDeixalleria,
        PoiLayer.deixalleriaMobil => l.legendDeixalleriaMobil,
        PoiLayer.altres => l.legendAltres,
      };
}

extension PoiL10n on Poi {
  /// El nom del punt o, si no en té, el de la seva capa.
  String localizedTitle(AppLocalizations l) => name ?? layer.localized(l);
}

extension IncidentStatusL10n on IncidentStatus {
  String localized(AppLocalizations l) => switch (this) {
        IncidentStatus.oberta => l.incidentStatusOpen,
        IncidentStatus.enCurs => l.incidentStatusInProgress,
        IncidentStatus.resolta => l.incidentStatusResolved,
      };
}
