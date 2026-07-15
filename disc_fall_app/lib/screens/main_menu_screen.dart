import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../asset_library.dart';
import '../panels/info_page.dart';
import '../setup/disc_core.dart';
import 'game_screen.dart';

// ============================================================
// Native (organic) branch — main menu.
// ============================================================
// Only reachable when `BootRouter` routes to `RunLane.native`. The
// gray shell never touches this screen, so nothing in here knows
// anything about attribution or the portal.
// ============================================================

class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({super.key});

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bgSpin;

  int _bestScore = 0;
  int _levelReached = 1;

  @override
  void initState() {
    super.initState();
    _bgSpin = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 40),
    )..repeat();
    _loadStats();
  }

  Future<void> _loadStats() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _bestScore = prefs.getInt('best_score') ?? 0;
        _levelReached = prefs.getInt('level_reached') ?? 1;
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _bgSpin.dispose();
    super.dispose();
  }

  void _openGame() {
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (BuildContext ctx) => const GameScreen(),
          ),
        )
        .then((_) => _loadStats());
  }

  void _openInfo(String title, String url) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext ctx) => InfoPage(title: title, url: url),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          AnimatedBuilder(
            animation: _bgSpin,
            builder: (BuildContext ctx, Widget? _) {
              return Transform.rotate(
                angle: _bgSpin.value * 6.283,
                child: Image.asset(
                  AssetLibrary.bgOne,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      Container(color: const Color(0xFF0B0620)),
                ),
              );
            },
          ),
          Container(color: const Color(0x99000A20)),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 28,
                vertical: 24,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Image.asset(
                      AssetLibrary.gameName,
                      height: 220,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Text(
                        'Disc Fall',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 42,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  _StatsCard(bestScore: _bestScore, level: _levelReached),
                  Column(
                    children: <Widget>[
                      _NeonButton(
                        label: 'PLAY',
                        primary: true,
                        onTap: _openGame,
                      ),
                      const SizedBox(height: 14),
                      _NeonButton(
                        label: 'PRIVACY POLICY',
                        onTap: () => _openInfo(
                          'Privacy Policy',
                          DiscCore.privacyUrl,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _NeonButton(
                        label: 'SUPPORT',
                        onTap: () => _openInfo(
                          'Support',
                          DiscCore.supportUrl,
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'v1.0.0',
                        style: TextStyle(
                          color: Colors.white38,
                          fontSize: 12,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.bestScore, required this.level});

  final int bestScore;
  final int level;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0x66000A20),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF7B1FA2).withOpacity(0.55),
          width: 1.4,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFF6E00E0).withOpacity(0.25),
            blurRadius: 20,
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: <Widget>[
          _StatItem(label: 'BEST', value: '$bestScore'),
          Container(width: 1, height: 34, color: Colors.white24),
          _StatItem(label: 'LEVEL', value: '$level'),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 12,
            letterSpacing: 2,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w800,
            shadows: <Shadow>[
              Shadow(color: Color(0xFFFF3D9A), blurRadius: 12),
            ],
          ),
        ),
      ],
    );
  }
}

class _NeonButton extends StatelessWidget {
  const _NeonButton({
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final List<Color> gradient = primary
        ? const <Color>[Color(0xFF00E5FF), Color(0xFF7B1FA2), Color(0xFFFF3D9A)]
        : const <Color>[Color(0x22FFFFFF), Color(0x11FFFFFF)];

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: gradient),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: primary
                  ? Colors.white.withOpacity(0.6)
                  : const Color(0xFF6E00E0).withOpacity(0.6),
              width: 1.4,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: (primary
                        ? const Color(0xFFFF3D9A)
                        : const Color(0xFF6E00E0))
                    .withOpacity(0.4),
                blurRadius: 18,
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: Colors.white,
              fontSize: primary ? 22 : 16,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.2,
            ),
          ),
        ),
      ),
    );
  }
}
