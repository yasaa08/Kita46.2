import 'dart:async';
import 'package:flutter/material.dart';

Timer? _notifTimer;
OverlayEntry? _activeNotif;

void showTopNotification(
  BuildContext context,
  String message, {
  Color? bgColor,
  IconData icon = Icons.check_circle_rounded,
  Duration duration = const Duration(milliseconds: 2200),
}) {
  _notifTimer?.cancel();

  if (_activeNotif != null && _activeNotif!.mounted) {
    _activeNotif!.remove();
    _activeNotif = null;
  }

  final overlayState = Overlay.maybeOf(context, rootOverlay: true) ?? Overlay.of(context);

  _activeNotif = OverlayEntry(
    builder: (ctx) => _TopNotifWidget(
      message: message,
      bgColor: bgColor ?? const Color(0xFFFFAD3B), // Warm amber from user design
      icon: icon,
    ),
  );

  overlayState.insert(_activeNotif!);

  _notifTimer = Timer(duration, () {
    if (_activeNotif != null && _activeNotif!.mounted) {
      _activeNotif!.remove();
      _activeNotif = null;
    }
  });
}

class _TopNotifWidget extends StatefulWidget {
  final String message;
  final Color bgColor;
  final IconData icon;

  const _TopNotifWidget({
    required this.message,
    required this.bgColor,
    required this.icon,
  });

  @override
  State<_TopNotifWidget> createState() => _TopNotifWidgetState();
}

class _TopNotifWidgetState extends State<_TopNotifWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _opacityAnim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _scaleAnim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack);
    _opacityAnim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;

    return Positioned(
      top: topPadding + 16,
      left: 24,
      right: 24,
      child: FadeTransition(
        opacity: _opacityAnim,
        child: ScaleTransition(
          scale: _scaleAnim,
          alignment: Alignment.topCenter,
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(
                color: widget.bgColor,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.35),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    widget.icon,
                    color: const Color(0xFF1A1C19),
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.message,
                      style: const TextStyle(
                        color: Color(0xFF1A1C19),
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        letterSpacing: -0.1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
