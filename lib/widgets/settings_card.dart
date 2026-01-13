import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class SettingsCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final int selectedValue;
  final String unit;
  final Set<int> options;
  final int? recommendedValue;
  final ValueChanged<int> onValueChanged;

  const SettingsCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.selectedValue,
    required this.unit,
    required this.options,
    this.recommendedValue,
    required this.onValueChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 16),

            // Value display
            Row(
              children: [
                Text(
                  '$selectedValue',
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 8),
                Text(
                  unit,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(width: 8),
                if (recommendedValue != null && selectedValue == recommendedValue)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Recommended',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: colorScheme.onPrimaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 20),

            // Segmented buttons
            Center(
              child: SegmentedButton<int>(
                segments: options
                    .map((e) => ButtonSegment(value: e, label: Text(e.toString())))
                    .toList(),
                selected: {selectedValue},
                onSelectionChanged: (value) {
                  HapticFeedback.selectionClick();
                  onValueChanged(value.first);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
