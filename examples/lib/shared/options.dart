import 'package:material_ui/material_ui.dart';

/// A labelled switch of the info panel.
class OptionSwitch extends StatelessWidget {
  const OptionSwitch({
    required this.label,
    required this.value,
    required this.onChanged,
    this.subtitle,
    super.key,
  });

  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    dense: true,
    title: Text(label),
    subtitle: subtitle == null ? null : Text(subtitle!),
    value: value,
    onChanged: onChanged,
  );
}

/// A labelled slider of the info panel that shows its value.
class OptionSlider extends StatelessWidget {
  const OptionSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.divisions,
    this.format,
    super.key,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double>? onChanged;

  /// Formats the value. Defaults to one decimal.
  final String Function(double value)? format;

  @override
  Widget build(BuildContext context) {
    final text = format?.call(value) ?? value.toStringAsFixed(1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label)),
            Text(text, style: Theme.of(context).textTheme.labelMedium),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          label: text,
          padding: const EdgeInsets.symmetric(vertical: 12),
          onChanged: onChanged,
        ),
      ],
    );
  }
}

/// A labelled range slider of the info panel.
class OptionRangeSlider extends StatelessWidget {
  const OptionRangeSlider({
    required this.label,
    required this.values,
    required this.min,
    required this.max,
    required this.onChanged,
    this.divisions,
    super.key,
  });

  final String label;
  final RangeValues values;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<RangeValues> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = '${values.start.round()} to ${values.end.round()}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label)),
            Text(text, style: Theme.of(context).textTheme.labelMedium),
          ],
        ),
        RangeSlider(
          values: values,
          min: min,
          max: max,
          divisions: divisions,
          labels: RangeLabels(
            values.start.round().toString(),
            values.end.round().toString(),
          ),
          onChanged: onChanged,
        ),
      ],
    );
  }
}

/// A labelled choice of one of [values] in the info panel.
class OptionChoice<T extends Object> extends StatelessWidget {
  const OptionChoice({
    required this.label,
    required this.values,
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final String label;

  /// The values and their labels, in order.
  final Map<T, String> values;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label),
      const SizedBox(height: 6),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final MapEntry(key: value, value: text) in values.entries)
            ChoiceChip(
              label: Text(text),
              selected: value == selected,
              onSelected: (_) => onChanged(value),
            ),
        ],
      ),
    ],
  );
}

/// A row of color swatches to pick one color from.
class OptionColors extends StatelessWidget {
  const OptionColors({
    required this.label,
    required this.colors,
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final String label;
  final List<Color> colors;
  final Color selected;
  final ValueChanged<Color> onChanged;

  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.onSurface;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final color in colors)
              Semantics(
                button: true,
                selected: color == selected,
                child: InkWell(
                  onTap: () => onChanged(color),
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: color == selected
                            ? outline
                            : outline.withValues(alpha: 0.2),
                        width: color == selected ? 3 : 1,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// A row of actions in the info panel.
class OptionButtons extends StatelessWidget {
  const OptionButtons({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: 8, runSpacing: 8, children: children);
}

/// A heading between groups of options.
class OptionHeading extends StatelessWidget {
  const OptionHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(
      text,
      style: Theme.of(context).textTheme.labelLarge
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );
}

/// Text that reports the state of the example, e.g. the last event.
class OptionStatus extends StatelessWidget {
  const OptionStatus(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text, style: theme.textTheme.bodySmall),
    );
  }
}

/// A small label on the map that says what to do with a marker, e.g.
/// "Drag me".
class HintLabel extends StatelessWidget {
  const HintLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xE6FFFFFF),
      borderRadius: BorderRadius.circular(6),
      boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 4)],
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12, color: Color(0xFF202020)),
      ),
    ),
  );
}
