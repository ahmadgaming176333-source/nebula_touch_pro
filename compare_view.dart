import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../domain/sensi_profile.dart';

class CompareView extends StatefulWidget {
  const CompareView({super.key, required this.profiles})
      : assert(profiles.length >= 2);

  final List<SensiProfile> profiles;

  @override
  State<CompareView> createState() => _CompareViewState();
}

class _CompareViewState extends State<CompareView> {
  late SensiProfile _a = widget.profiles[0];
  late SensiProfile _b = widget.profiles[1];

  Widget _picker(SensiProfile value, ValueChanged<SensiProfile> onPick) =>
      DropdownButton<SensiProfile>(
        value: value,
        isExpanded: true,
        items: [
          for (final p in widget.profiles)
            DropdownMenuItem(
              value: p,
              child: Text(p.name, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (p) {
          if (p != null) setState(() => onPick(p));
        },
      );

  TableRow _row(String label, String a, String b, String difference) {
    Widget cell(String text, {Color color = NebulaColors.text}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(
            text,
            style: NebulaStyles.numeric.copyWith(fontSize: 15, color: color),
          ),
        );
    return TableRow(
      children: [
        cell(label, color: NebulaColors.muted),
        cell(a),
        cell(b),
        cell(difference, color: NebulaColors.cyan),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    String signed(int d) => d > 0 ? '+$d' : '$d';
    String ratio(SensiProfile p, SensiField f) =>
        p.ratioToGeneral(f)?.toStringAsFixed(2) ?? 'None';
    return Scaffold(
      appBar: AppBar(title: const Text('Compare profiles')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(child: _picker(_a, (p) => _a = p)),
                const SizedBox(width: 12),
                Expanded(child: _picker(_b, (p) => _b = p)),
              ],
            ),
            const SizedBox(height: 12),
            Table(
              columnWidths: const {0: FlexColumnWidth(1.6)},
              children: [
                _row('Setting', 'First', 'Second', 'Change'),
                for (final f in SensiField.values)
                  _row(f.label, '${_a[f]}', '${_b[f]}', signed(_b[f] - _a[f])),
                for (final f in const [
                  SensiField.redDot,
                  SensiField.scope2x,
                  SensiField.scope4x,
                  SensiField.sniper,
                ])
                  _row('${f.label} ratio', ratio(_a, f), ratio(_b, f), ''),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
