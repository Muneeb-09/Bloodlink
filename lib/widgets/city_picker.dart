import 'package:flutter/material.dart';

import '../data/cities.dart';
import 'common.dart';

/// A dropdown to choose a city. With [includeAll] it also offers
/// "All cities" at the top (used as a filter).
class CityPicker extends StatelessWidget {
  final String? value;
  final ValueChanged<String?> onChanged;
  final String label;
  final bool includeAll;
  final String? errorText;

  const CityPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = 'City',
    this.includeAll = false,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    final items = <String>[
      if (includeAll) kAllCities,
      ...kCities,
    ];

    return InputDecorator(
      decoration: fieldDecoration(label, Icons.location_city).copyWith(
        errorText: errorText,
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: items.contains(value) ? value : null,
          isExpanded: true,
          isDense: true,
          menuMaxHeight: 320,
          hint: const Text('Select your city'),
          items: [
            for (final city in items)
              DropdownMenuItem<String>(
                value: city,
                child: Text(city),
              ),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}
