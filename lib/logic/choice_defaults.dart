import '../utils/app_constants.dart';
import 'document_status.dart';

/// Starting items of each dropdown. The owner can edit or delete any of them.
List<String> defaultChoices(String kind, String scope) {
  final motor = scope == AppConstants.typeMotorcycle;
  final car = scope == AppConstants.typeCar;
  final bike = scope == AppConstants.typeBicycle;
  switch (kind) {
    case 'make':
      if (motor) return ['Honda', 'Kawasaki', 'Suzuki', 'Yamaha'];
      if (car) return ['Honda', 'Mitsubishi', 'Nissan', 'Toyota'];
      if (bike) return ['Giant', 'Trek'];
      return [];
    case 'model':
      if (motor) return ['Click 125', 'Click 150', 'Mio', 'NMAX', 'Raider 150'];
      if (car) return ['Mirage', 'Vios', 'Wigo'];
      return [];
    case 'service':
      return List.of(AppConstants.serviceSuggestions(scope));
    case 'document':
      return [
        for (final t in DocumentTypes.forVehicles)
          if (DocumentTypes.defaultTitle(t).isNotEmpty)
            DocumentTypes.defaultTitle(t),
      ];
    default:
      return [];
  }
}
