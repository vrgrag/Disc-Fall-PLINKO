import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../asset_library.dart';
import '../game/puzzle_engine.dart';
import '../widgets/puzzle_board.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  late PuzzleEngine _engine;
  int _level = 1;
  int _score = 0;
  int _bestScore = 0;
  int _moves = 0;
  int _currentStreak = 0;
  int _bestStreak = 0;
  bool _levelSolved = false;

  final math.Random _random = math.Random();
  String _bgAsset = AssetLibrary.bgOne;

  static const List<String> _bgs = <String>[
    AssetLibrary.bgOne,
    AssetLibrary.bgTwo,
    AssetLibrary.bgThree,
  ];

  @override
  void initState() {
    super.initState();
    _loadProgress();
  }

  Future<void> _loadProgress() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      _bestScore = prefs.getInt('best_score') ?? 0;
      _bestStreak = prefs.getInt('best_streak') ?? 0;
      _level = prefs.getInt('level_reached') ?? 1;
    } catch (_) {
      // ignore
    }
    _startLevel(_level);
  }

  Future<void> _persist() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setInt('best_score', _bestScore);
      await prefs.setInt('best_streak', _bestStreak);
      await prefs.setInt('level_reached', _level);
    } catch (_) {
      // ignore
    }
  }

  void _startLevel(int level) {
    final int ringCount = math.min(2 + (level ~/ 3), 5);
    final int slots = 8;
    final int colorCount = math.min(3 + (level ~/ 4), 6);
    _engine = PuzzleEngine.random(
      ringCount: ringCount,
      slotsPerRing: slots,
      colorCount: colorCount,
      seed: level * 7919 + 13,
    );
    _bgAsset = _bgs[_random.nextInt(_bgs.length)];
    _moves = 0;
    _levelSolved = false;
    if (mounted) setState(() {});
  }

  void _onRingRotated() {
    if (_levelSolved) return;
    _moves += 1;
    HapticFeedback.selectionClick();
    if (_engine.isSolved()) {
      _handleLevelSolved();
    } else {
      setState(() {});
    }
  }

  Future<void> _handleLevelSolved() async {
    _levelSolved = true;
    final int base = 100 + _level * 20;
    final int efficiency = math.max(0, 50 - _moves * 3);
    final int streakBonus = _currentStreak * 15;
    final int gained = base + efficiency + streakBonus;

    _score += gained;
    _currentStreak += 1;
    if (_score > _bestScore) _bestScore = _score;
    if (_currentStreak > _bestStreak) _bestStreak = _currentStreak;
    _level += 1;
    HapticFeedback.mediumImpact();
    await _persist();

    if (!mounted) return;
    setState(() {});

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext ctx) => _LevelCompleteDialog(
        score: gained,
        totalScore: _score,
        nextLevel: _level,
        onNext: () {
          Navigator.of(ctx).pop();
        },
      ),
    );

    _startLevel(_level);
  }

  void _resetProgress() {
    _score = 0;
    _currentStreak = 0;
    _startLevel(_level);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0620),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(
            _bgAsset,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) =>
                Container(color: const Color(0xFF0B0620)),
          ),
          Container(color: const Color(0x88000A20)),
          SafeArea(
            child: Column(
              children: <Widget>[
                _TopBar(
                  level: _level,
                  score: _score,
                  bestScore: _bestScore,
                  streak: _currentStreak,
                  bestStreak: _bestStreak,
                  onBack: () => Navigator.of(context).maybePop(),
                  onReset: _resetProgress,
                ),
                const SizedBox(height: 8),
                _TargetBar(engine: _engine),
                const SizedBox(height: 8),
                Expanded(
                  child: LayoutBuilder(
                    builder: (BuildContext ctx, BoxConstraints c) {
                      final double size =
                          math.min(c.maxWidth, c.maxHeight) - 8;
                      return Center(
                        child: SizedBox(
                          width: size,
                          height: size,
                          child: PuzzleBoard(
                            engine: _engine,
                            onRotated: _onRingRotated,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 12, top: 4),
                  child: Text(
                    'Rotate rings to match the target column at the top',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.75),
                      fontSize: 13,
                      letterSpacing: 0.6,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      _MiniStat(label: 'MOVES', value: '$_moves'),
                      const SizedBox(width: 16),
                      _MiniStat(
                        label: 'RINGS',
                        value: '${_engine.ringCount}',
                      ),
                      const SizedBox(width: 16),
                      _MiniStat(
                        label: 'COLORS',
                        value: '${_engine.colorCount}',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.level,
    required this.score,
    required this.bestScore,
    required this.streak,
    required this.bestStreak,
    required this.onBack,
    required this.onReset,
  });

  final int level;
  final int score;
  final int bestScore;
  final int streak;
  final int bestStreak;
  final VoidCallback onBack;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: <Widget>[
          _IconButton(icon: Icons.arrow_back_ios_new_rounded, onTap: onBack),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: const Color(0x66000A20),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFF7B1FA2).withOpacity(0.55),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: <Widget>[
                  _ChipStat(label: 'LVL', value: '$level'),
                  _ChipStat(label: 'SCORE', value: '$score'),
                  _ChipStat(label: 'BEST', value: '$bestScore'),
                  _ChipStat(label: 'STREAK', value: '$streak/$bestStreak'),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          _IconButton(icon: Icons.refresh_rounded, onTap: onReset),
        ],
      ),
    );
  }
}

class _IconButton extends StatelessWidget {
  const _IconButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: const Color(0x66000A20),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: const Color(0xFF7B1FA2).withOpacity(0.55),
            ),
          ),
          alignment: Alignment.center,
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}

class _ChipStat extends StatelessWidget {
  const _ChipStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            color: Colors.white54,
            fontSize: 10,
            letterSpacing: 1.4,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0x66000A20),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0x666E00E0)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 10,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _TargetBar extends StatelessWidget {
  const _TargetBar({required this.engine});

  final PuzzleEngine engine;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0x66000A20),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x99FF3D9A)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFFFF3D9A).withOpacity(0.25),
            blurRadius: 16,
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          const Text(
            'TARGET',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 12,
              letterSpacing: 2,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 12),
          for (int i = 0; i < engine.target.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: _TargetDot(color: engine.target[i]),
            ),
        ],
      ),
    );
  }
}

class _TargetDot extends StatelessWidget {
  const _TargetDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: <Color>[
            Colors.white.withOpacity(0.9),
            color,
            color.withOpacity(0.4),
          ],
          stops: const <double>[0.0, 0.55, 1.0],
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(color: color.withOpacity(0.7), blurRadius: 10),
        ],
      ),
    );
  }
}

class _LevelCompleteDialog extends StatelessWidget {
  const _LevelCompleteDialog({
    required this.score,
    required this.totalScore,
    required this.nextLevel,
    required this.onNext,
  });

  final int score;
  final int totalScore;
  final int nextLevel;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 30),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[Color(0xFF120830), Color(0xFF0B0620)],
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFF7B1FA2), width: 1.5),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: const Color(0xFFFF3D9A).withOpacity(0.35),
              blurRadius: 24,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Text(
              'LEVEL COMPLETE!',
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: 2,
                shadows: <Shadow>[
                  Shadow(color: Color(0xFFFF3D9A), blurRadius: 14),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '+$score points',
              style: const TextStyle(
                color: Color(0xFF00E5FF),
                fontSize: 28,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Total score: $totalScore',
              style: const TextStyle(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 20),
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: onNext,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: <Color>[
                        Color(0xFF00E5FF),
                        Color(0xFF7B1FA2),
                        Color(0xFFFF3D9A),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'CONTINUE  →  LEVEL $nextLevel',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
