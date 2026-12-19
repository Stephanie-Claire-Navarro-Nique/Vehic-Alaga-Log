import 'package:material_ui/material_ui.dart';

import '../utils/app_constants.dart';
import '../widgets/choice_field.dart';

/// VIEW: manage every dropdown list, one vehicle type at a time.
class ChoiceListsScreen extends StatefulWidget {
  const ChoiceListsScreen({super.key});

  @override
  State<ChoiceListsScreen> createState() => _ChoiceListsScreenState();
}

class _ChoiceListsScreenState extends State<ChoiceListsScreen> {
  static const _kinds = {
    'name': 'Vehicle names',
    'make': 'Makes / brands',
    'model': 'Models',
    'service': 'Service names',
    'document': 'Document titles',
  };

  String _scope = AppConstants.typeMotorcycle;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dropdown lists')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final scope in AppConstants.vehicleTypes)
                ChoiceChip(
                  label: Text(scope),
                  selected: _scope == scope,
                  onSelected: (_) => setState(() => _scope = scope),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (final kind in _kinds.entries)
            ListTile(
                title: Text(kind.value),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: Text('${kind.value}: $_scope')),
                      body: ChoiceList(kind: kind.key, scope: _scope),
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
