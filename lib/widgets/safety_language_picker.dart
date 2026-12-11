import 'package:flutter/material.dart';

import '../services/safety_localization.dart';

class SafetyLanguagePicker extends StatelessWidget {
  final ValueChanged<String> onChanged;

  const SafetyLanguagePicker({super.key, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final selected = SafetyLocalization.languageCode;
    return DropdownButtonFormField<String>(
      initialValue: selected,
      decoration: InputDecoration(
        labelText: SafetyLocalization.text('language'),
        border: const OutlineInputBorder(),
      ),
      items: SafetyLocalization.languages
          .map(
            (language) => DropdownMenuItem(
              value: language.code,
              child: Text(language.label),
            ),
          )
          .toList(),
      onChanged: (value) {
        if (value != null) onChanged(value);
      },
    );
  }
}
