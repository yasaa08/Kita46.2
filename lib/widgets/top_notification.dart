import 'dart:async';
import 'package:flutter/material.dart';

Timer? _notifTimer;
OverlayEntry? _activeNotif;

void dismissTopNotification() {
  _notifTimer?.cancel();
  _notifTimer = null;
  if (_activeNotif != null && _activeNotif!.mounted) {
    _activeNotif!.remove();
    _activeNotif = null;
  }
}

/// Helper terpusat untuk menampilkan notifikasi/toast mengambang berukuran sedang
/// yang seragam di seluruh halaman Saka.
void showAppNotification(
  BuildContext context,
  String message, {
  Color? bgColor,
  IconData icon = Icons.check_circle_rounded,
  Duration duration = const Duration(milliseconds: 1800),
}) {
  showTopNotification(
    context,
    message,
    bgColor: bgColor,
    icon: icon,
    duration: duration,
  );
}

void showTopNotification(
  BuildContext context,
  String message, {
  Color? bgColor,
  IconData icon = Icons.check_circle_rounded,
  Duration duration = const Duration(milliseconds: 1700),
}) {
  dismissTopNotification();

  final overlayState =
      Overlay.maybeOf(context, rootOverlay: true) ?? Overlay.of(context);

  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) => _TopNotifWidget(
      message: message,
      bgColor: bgColor ?? Theme.of(ctx).colorScheme.primary,
      icon: icon,
      duration: duration,
      onDismissed: () {
        if (_activeNotif == entry && entry.mounted) {
          entry.remove();
          _activeNotif = null;
        }
      },
    ),
  );

  _activeNotif = entry;
  overlayState.insert(entry);
}

class _TopNotifWidget extends StatefulWidget {
  final String message;
  final Color bgColor;
  final IconData icon;
  final Duration duration;
  final VoidCallback onDismissed;

  const _TopNotifWidget({
    required this.message,
    required this.bgColor,
    required this.icon,
    required this.duration,
    required this.onDismissed,
  });

  @override
  State<_TopNotifWidget> createState() => _TopNotifWidgetState();
}

class _TopNotifWidgetState extends State<_TopNotifWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _opacityAnim;
  late final Animation<Offset> _slideAnim;
  Timer? _timer;
  bool _isDismissing = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
      reverseDuration: const Duration(milliseconds: 160),
    );
    _opacityAnim = CurvedAnimation(
      parent: _ctrl,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, -0.45),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _ctrl,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    ));

    _ctrl.forward();

    _timer = Timer(widget.duration, () {
      _dismiss();
    });
  }

  void _dismiss() {
    if (_isDismissing || !mounted) return;
    _isDismissing = true;
    _timer?.cancel();
    _ctrl.reverse().then((_) {
      if (mounted) {
        widget.onDismissed();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;

    return Positioned(
      top: topPadding + 14,
      left: 18,
      right: 18,
      child: SlideTransition(
        position: _slideAnim,
        child: FadeTransition(
          opacity: _opacityAnim,
          child: Material(
            color: Colors.transparent,
            child: Dismissible(
              key: const ValueKey('top_notif_dismissible'),
              direction: DismissDirection.horizontal,
              onDismissed: (_) {
                _timer?.cancel();
                widget.onDismissed();
              },
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _dismiss,
                onVerticalDragEnd: (details) {
                  if (details.primaryVelocity != null &&
                      details.primaryVelocity! < 0) {
                    _dismiss();
                  }
                },
                child: Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(minHeight: 50),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: widget.bgColor,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.24),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Icon(
                        widget.icon,
                        color: const Color(0xFF1A1C19),
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          widget.message,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF1A1C19),
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                            height: 1.3,
                            letterSpacing: -0.1,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.close_rounded,
                        color: const Color(0xFF1A1C19).withValues(alpha: 0.5),
                        size: 16,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
