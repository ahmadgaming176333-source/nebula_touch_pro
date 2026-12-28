import 'package:material_ui/material_ui.dart';

import 'core/theme.dart';
import 'data/app_repository.dart';
import 'features/avatar/avatar_screen.dart';
import 'features/canvas/canvas_screen.dart';
import 'features/hud/hud_screen.dart';
import 'features/profiles/profiles_screen.dart';
import 'features/sensi/sensi_screen.dart';

class NebulaApp extends StatelessWidget {
  const NebulaApp({super.key, required this.repository});

  final AppRepository repository;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Nebula Touch Pro',
        debugShowCheckedModeBanner: false,
        theme: buildNebulaTheme(),
        home: _Shell(repository: repository),
      );
}

class _Shell extends StatefulWidget {
  const _Shell({required this.repository});

  final AppRepository repository;

  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  static const _tabs = <(String, IconData)>[
    ('Arena', Icons.ads_click),
    ('Sensi', Icons.tune),
    ('HUD', Icons.gps_fixed),
    ('Avatar', Icons.face),
    ('History', Icons.history),
  ];

  /// Keeps screen state when rotation switches between bar and rail.
  final _bodyKey = GlobalKey();
  int _index = 0;

  void _select(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.repository,
        builder: (context, _) {
          if (!widget.repository.isLoaded) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          final wide = MediaQuery.sizeOf(context).width >= Breakpoints.medium;
          final body = IndexedStack(
            key: _bodyKey,
            index: _index,
            children: [
              CanvasScreen(
                repository: widget.repository,
                active: _index == 0,
              ),
              SensiScreen(repository: widget.repository),
              HudScreen(repository: widget.repository),
              const AvatarScreen(),
              ProfilesScreen(repository: widget.repository),
            ],
          );
          return Scaffold(
            body: wide
                ? Row(
                    children: [
                      SafeArea(
                        right: false,
                        child: LayoutBuilder(
                          // Scrolls on short landscape screens.
                          builder: (context, box) => SingleChildScrollView(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: box.maxHeight,
                              ),
                              child: IntrinsicHeight(child: _rail()),
                            ),
                          ),
                        ),
                      ),
                      Expanded(child: body),
                    ],
                  )
                : body,
            bottomNavigationBar: wide
                ? null
                : NavigationBar(
                    selectedIndex: _index,
                    onDestinationSelected: _select,
                    destinations: [
                      for (final (label, icon) in _tabs)
                        NavigationDestination(icon: Icon(icon), label: label),
                    ],
                  ),
          );
        },
      );

  Widget _rail() => NavigationRail(
        selectedIndex: _index,
        onDestinationSelected: _select,
        labelType: NavigationRailLabelType.all,
        destinations: [
          for (final (label, icon) in _tabs)
            NavigationRailDestination(
              icon: Icon(icon),
              label: Text(label),
            ),
        ],
      );
}
