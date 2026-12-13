import 'package:flutter/material.dart';

class Motion {
  Motion._();
  static const fast = Duration(milliseconds: 140);
  static const base = Duration(milliseconds: 240);
  static const slow = Duration(milliseconds: 320);
  static const ease = Cubic(.22, 1, .36, 1);

  static bool reduced(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}

class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({super.key, required this.child, this.index = 0});
  final Widget child;
  final int index;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  static const _maxAnimated = 8;
  static const _stagger = 45;
  AnimationController? _c;
  Animation<double>? _t;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c != null || widget.index >= _maxAnimated || Motion.reduced(context)) return;
    final delay = widget.index * _stagger;
    final total = Motion.slow.inMilliseconds + delay;
    _c = AnimationController(vsync: this, duration: Duration(milliseconds: total))..forward();
    _t = CurvedAnimation(parent: _c!, curve: Interval(delay / total, 1, curve: Motion.ease));
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    if (t == null) return widget.child;
    return FadeTransition(
      opacity: t,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, .04), end: Offset.zero).animate(t),
        child: widget.child,
      ),
    );
  }
}

class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, required this.onTap, this.borderRadius, this.scale = .98});
  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final ink = Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: widget.borderRadius,
        onTap: widget.onTap,
        onHighlightChanged: (v) {
          if (_down != v) setState(() => _down = v);
        },
        child: widget.child,
      ),
    );
    if (Motion.reduced(context)) return ink;
    return AnimatedScale(
      scale: _down ? widget.scale : 1,
      duration: _down ? Motion.fast : Motion.base,
      curve: Motion.ease,
      child: ink,
    );
  }
}
