/// A starter reminder rule copied to a vehicle when it is created.
class RuleTemplate {
  const RuleTemplate(this.name, {this.km, this.months});
  final String name;
  final int? km;
  final int? months;
}

class AppConstants {
  /// Long lists (services, fuel, past checks) show this many at a time.
  static const int pageSize = 15;

  static const String rulesCollection = 'reminder_rules';

  // Cloudinary (photos). Fill in your own values from the Cloudinary dashboard.
  // Cloud name: Home > Dashboard. Preset: Settings > Upload > Upload presets
  // (Signing mode: Unsigned). Never put the Cloudinary API secret in the app.
  static const String cloudinaryCloudName = 'e50hsvzt';
  static const String cloudinaryUploadPreset = 'vehic_alaga';
  static bool get cloudinaryConfigured =>
      !cloudinaryCloudName.startsWith('YOUR_') &&
      !cloudinaryUploadPreset.startsWith('YOUR_');

  /// Default due-soon thresholds (Settings makes them editable in a later batch).
  static const int soonKm = 500;
  static const int soonDays = 14;

  /// Rough starting intervals. The owner's manual wins, and every rule is editable.
  static List<RuleTemplate> templatesFor(String vehicleType) {
    switch (vehicleType) {
      case typeMotorcycle:
        return const [
          RuleTemplate('Engine oil', km: 3000, months: 6),
          RuleTemplate('Gear oil, scooters', km: 6000, months: 12),
          RuleTemplate('Air filter', km: 8000, months: 12),
          RuleTemplate('Spark plug', km: 10000, months: 12),
          RuleTemplate('Chain clean and lube', km: 1000, months: 1),
          RuleTemplate('Brake pad check', km: 5000, months: 6),
          RuleTemplate('Tire check', months: 1),
          RuleTemplate('Battery check', months: 12),
          RuleTemplate('CVT belt and rollers', km: 20000, months: 24),
        ];
      case typeCar:
        return const [
          RuleTemplate('Engine oil and filter', km: 5000, months: 6),
          RuleTemplate('Air filter', km: 15000, months: 12),
          RuleTemplate('Brake pad check', km: 10000, months: 12),
          RuleTemplate('Tire rotation', km: 10000, months: 6),
          RuleTemplate('Battery check', months: 12),
          RuleTemplate('Coolant', months: 24),
          RuleTemplate('Wiper blades', months: 12),
          RuleTemplate('Aircon service', months: 12),
        ];
      case typeBicycle:
        return const [
          RuleTemplate('Chain clean and lube', months: 1),
          RuleTemplate('Brake pad check', months: 1),
          RuleTemplate('Gear tune-up', months: 6),
          RuleTemplate('Full service', months: 12),
        ];
      default:
        return const [];
    }
  }

  static const String vehiclesCollection = 'vehicles';
  static const String recordsCollection = 'service_records';

  /// Collections whose documents carry a `vehicleId`. They are removed when a
  /// vehicle is deleted permanently. Later batches add their collections here.
  static const List<String> vehicleChildCollections = [
    'service_records',
    'reminder_rules',
    'fuel_logs',
    'check_sessions',
    'documents',
  ];

  static const String typeMotorcycle = 'Motorcycle';
  static const String typeCar = 'Car';
  static const String typeBicycle = 'Bicycle';
  static const String typeOther = 'Other';

  static const List<String> vehicleTypes = [
    typeMotorcycle,
    typeCar,
    typeBicycle,
    typeOther,
  ];

  /// Service name suggestions shown as chips in the service form.
  static List<String> serviceSuggestions(String vehicleType) {
    switch (vehicleType) {
      case typeBicycle:
        return const [
          'Chain clean and lube',
          'Brake pad check',
          'Gear tune-up',
          'Full service',
        ];
      case typeCar:
        return const [
          'Engine oil and filter',
          'Air filter',
          'Brake pad check',
          'Tire rotation',
          'Battery check',
          'Coolant',
        ];
      default:
        return const [
          'Engine oil',
          'Air filter',
          'Spark plug',
          'Brake pad check',
          'Tire check',
          'Chain clean and lube',
          'Battery check',
        ];
    }
  }
}
