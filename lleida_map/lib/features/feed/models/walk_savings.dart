/// Què t'estalvies caminant en lloc d'agafar el cotxe.
///
/// Estimacions:
/// - Una passa d'adult fa uns 0,75 m.
/// - Un cotxe de gasolina mitjà del parc actual emet uns 0,15 kg de CO₂ per km.
/// - Gasta uns 6,5 l/100 km a ~1,55 €/l: uns 0,10 € per km només de carburant.
class WalkSavings {
  const WalkSavings(this.steps);

  final int steps;

  static const metersPerStep = 0.75;
  static const carCo2KgPerKm = 0.15;
  static const carEurosPerKm = 0.10;

  double get km => steps * metersPerStep / 1000;
  double get co2Kg => km * carCo2KgPerKm;
  double get euros => km * carEurosPerKm;
}
