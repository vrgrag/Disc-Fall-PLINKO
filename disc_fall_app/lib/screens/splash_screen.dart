import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'main_menu_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const List<String> _assetsToPreload = <String>[
    'assets/bg1_asset.webp',
    'assets/bg2_asset.webp',
    'assets/bg3_asset.webp',
    'assets/circular_hub_asset.webp',
    'assets/circular_puzzle_disc_asset.webp',
    'assets/collection_sphere_asset.webp',
    'assets/color_disk_asset.webp',
    'assets/empty_circular_puzzle_asset.webp',
    'assets/Game_Name.webp',
    'assets/Vertical_Loading_Screen.webp',
    'assets/Horizontal_Loading_Screen.webp',
    'assets/socket_asset.webp',
    'assets/target_marker_asset.webp',
    'assets/Icon.png',
  ];

  double _progress = 0.0;
  int _dotCount = 1;
  Timer? _dotsTimer;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _dotsTimer = Timer.periodic(const Duration(milliseconds: 450), (_) {
      if (!mounted) return;
      setState(() {
        _dotCount = (_dotCount % 3) + 1;
      });
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadResources();
    });
  }

  Future<void> _loadResources() async {
    final int total = _assetsToPreload.length + 2;
    int done = 0;

    void bump() {
      done += 1;
      if (!mounted) return;
      setState(() {
        _progress = (done / total).clamp(0.0, 1.0);
      });
    }

    try {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      bump();

      for (final String path in _assetsToPreload) {
        try {
          final ByteData data = await rootBundle.load(path);
          data.buffer.asUint8List();
          if (mounted) {
            await precacheImage(AssetImage(path), context);
          }
        } catch (_) {
          // Ignore individual asset load errors, keep going for others.
        }
        bump();
        await Future<void>.delayed(const Duration(milliseconds: 60));
      }

      await Future<void>.delayed(const Duration(milliseconds: 300));
      bump();
    } catch (_) {
      // Swallow to guarantee we still transition to the menu.
    }

    if (!mounted) return;
    setState(() {
      _progress = 1.0;
    });

    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!mounted || _navigated) return;
    _navigated = true;

    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (_, __, ___) => const MainMenuScreen(),
        transitionsBuilder: (_, Animation<double> a, __, Widget c) =>
            FadeTransition(opacity: a, child: c),
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  @override
  void dispose() {
    _dotsTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0620),
      body: OrientationBuilder(
        builder: (BuildContext context, Orientation orientation) {
          final bool isPortrait = orientation == Orientation.portrait;
          final String bgAsset = isPortrait
              ? 'assets/Vertical_Loading_Screen.webp'
              : 'assets/Horizontal_Loading_Screen.webp';

          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Image.asset(
                bgAsset,
                fit: BoxFit.cover,
                errorBuilder:
                    (BuildContext ctx, Object err, StackTrace? stack) =>
                        Container(color: const Color(0xFF0B0620)),
              ),
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Colors.transparent,
                      Color(0x00000000),
                      Color(0xCC0B0620),
                    ],
                    stops: <double>[0.0, 0.55, 1.0],
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isPortrait ? 32 : 72,
                    vertical: 24,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      Text(
                        'Loading${'.' * _dotCount}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.2,
                          shadows: <Shadow>[
                            Shadow(
                              color: Color(0xAA6E00E0),
                              blurRadius: 14,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      _ProgressBar(progress: _progress),
                      const SizedBox(height: 12),
                      Text(
                        '${(_progress * 100).round()}%',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        return Container(
          height: 18,
          decoration: BoxDecoration(
            color: const Color(0x66000000),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFF6E00E0).withOpacity(0.65),
              width: 1.2,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: const Color(0xFF6E00E0).withOpacity(0.35),
                blurRadius: 14,
                spreadRadius: 1,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              children: <Widget>[
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  width: width * progress,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: <Color>[
                        Color(0xFF00E5FF),
                        Color(0xFF7B1FA2),
                        Color(0xFFFF3D9A),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
