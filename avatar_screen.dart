import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../domain/prompt_builder.dart';
import 'avatar_painter.dart';

class AvatarScreen extends StatefulWidget {
  const AvatarScreen({super.key});

  @override
  State<AvatarScreen> createState() => _AvatarScreenState();
}

class _AvatarScreenState extends State<AvatarScreen> {
  static const _accents = <(String, Color)>[
    ('Cyan', NebulaColors.cyan),
    ('Violet', NebulaColors.violet),
    ('Rose', NebulaColors.rose),
  ];

  PromptKind _kind = PromptKind.headshot;
  PromptStyle _style = PromptStyle.esports;
  Color _accent = NebulaColors.cyan;
  String _tag = '';
  bool _usePhoto = false;

  String get _initials => String.fromCharCodes(
        PromptBuilder.sanitizeTag(_tag).runes.take(2),
      ).toUpperCase();

  String get _prompt => PromptBuilder.build(
        kind: _kind,
        style: _style,
        tag: _tag,
        useReferencePhoto: _usePhoto,
      );

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _prompt));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Prompt copied')),
    );
  }

  Widget _chips<T>(
    List<T> values,
    T selected,
    String Function(T) label,
    ValueChanged<T> onPick,
  ) =>
      Wrap(
        spacing: 8,
        children: [
          for (final value in values)
            ChoiceChip(
              label: Text(label(value)),
              selected: value == selected,
              onSelected: (_) => setState(() => onPick(value)),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Center(
                  child: Semantics(
                    label: '${_style.label} avatar frame preview',
                    child: CustomPaint(
                      size: const Size.square(220),
                      painter: AvatarPainter(
                        style: _style,
                        accent: _accent,
                        initials: _initials,
                      ),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final (name, color) in _accents)
                      IconButton(
                        tooltip: '$name preview frame',
                        color: color,
                        icon: Icon(
                          color == _accent ? Icons.check_circle : Icons.circle,
                        ),
                        onPressed: () => setState(() => _accent = color),
                      ),
                  ],
                ),
                _chips(
                  PromptKind.values,
                  _kind,
                  (k) => k.label,
                  (k) => _kind = k,
                ),
                const SizedBox(height: 8),
                _chips(
                  PromptStyle.values,
                  _style,
                  (s) => s.label,
                  (s) => _style = s,
                ),
                const SizedBox(height: 12),
                TextField(
                  maxLength: PromptBuilder.maxTagLength,
                  decoration: const InputDecoration(labelText: 'Gamer tag'),
                  onChanged: (v) => setState(() => _tag = v),
                ),
                if (_kind == PromptKind.headshot)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Use my photo as reference'),
                    subtitle: const Text(
                      'You attach it in your AI tool, which then receives '
                      'the photo. This app never reads it.',
                    ),
                    value: _usePhoto,
                    onChanged: (v) => setState(() => _usePhoto = v),
                  ),
                const SizedBox(height: 8),
                GlassCard(child: SelectableText(_prompt)),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _copy,
                  icon: const Icon(Icons.copy),
                  label: const Text('Copy prompt'),
                ),
              ],
            ),
          ),
        ),
      );
}
