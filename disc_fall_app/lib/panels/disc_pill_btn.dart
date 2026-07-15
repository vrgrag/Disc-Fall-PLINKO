import 'package:flutter/material.dart';

// ============================================================
// Shell button widgets tuned to the Disc Fall gold-glow aesthetic.
// ============================================================
// The screen artwork uses gold-orange gradients on a purple night-
// sky background. Buttons must sit inside that visual language, so
// they're gold-gradient pills with a subtle bloom shadow. Labels use
// `height: 1.0` + `CrossAxisAlignment.center` to avoid baseline
// drift (see .cursor/rules/gray_part_pitfalls.md §13).
// ============================================================

class DiscPillBtn extends StatefulWidget {
  const DiscPillBtn({
    super.key,
    required this.label,
    required this.onTap,
    this.compact = false,
    this.width,
    this.secondary = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool compact;
  final double? width;

  /// Renders as a solid but darker "Skip"-style variant. Still a real
  /// gradient button — never a low-opacity text link (see
  /// .cursor/rules/gray_part_pitfalls.md §12).
  final bool secondary;

  @override
  State<DiscPillBtn> createState() => _DiscPillBtnState();
}

class _DiscPillBtnState extends State<DiscPillBtn> {
  double _scale = 1.0;

  @override
  Widget build(BuildContext context) {
    final List<Color> fillGradient = widget.secondary
        ? const <Color>[Color(0xFF3E1B58), Color(0xFF20112E)]
        : const <Color>[Color(0xFFFFD24C), Color(0xFFFF7A00)];
    final Color glow = widget.secondary
        ? const Color(0xFF7B1FA2)
        : const Color(0xFFFF9E1B);

    return GestureDetector(
      onTapDown: (_) => setState(() => _scale = 0.95),
      onTapCancel: () => setState(() => _scale = 1.0),
      onTapUp: (_) {
        setState(() => _scale = 1.0);
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 90),
        child: Container(
          width: widget.width,
          height: widget.compact ? 46 : 54,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: fillGradient,
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: widget.secondary
                  ? Colors.white.withOpacity(0.55)
                  : Colors.white.withOpacity(0.85),
              width: 2,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: glow.withOpacity(0.55),
                blurRadius: 22,
                spreadRadius: 1,
              ),
              const BoxShadow(
                color: Color(0x66000000),
                offset: Offset(0, 4),
                blurRadius: 10,
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Flexible(
                child: Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: widget.compact ? 15 : 18,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.4,
                    height: 1.0,
                    shadows: const <Shadow>[
                      Shadow(
                        color: Color(0x88000000),
                        offset: Offset(0, 2),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
