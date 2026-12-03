import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/haptic_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../app_settings.dart';
import '../auth_page.dart';
import '../main.dart';

/// Helper terpusat untuk mengunci fitur penyimpanan, sinkronisasi, dan unduhan
/// offline agar hanya dapat digunakan oleh pengguna yang sudah masuk (bukan Tamu).
class AuthGuard {
  AuthGuard._();

  /// Override opsional khusus untuk unit/widget test tanpa inisialisasi Firebase.
  @visibleForTesting
  static bool? debugIsLoggedInOverride;

  /// Mengembalikan `true` jika pengguna sudah masuk dengan akun terdaftar
  /// (bukan `null` dan bukan akun anonim/Tamu).
  static bool get isLoggedIn {
    if (debugIsLoggedInOverride != null) {
      return debugIsLoggedInOverride!;
    }
    try {
      final user = FirebaseAuth.instance.currentUser;
      return user != null && !user.isAnonymous;
    } catch (_) {
      return false;
    }
  }

  /// Mengecek status login sebelum menjalankan aksi.
  /// Jika masih Mode Tamu, menampilkan bottom sheet ajakan masuk dan
  /// mengembalikan `false` agar aksi dibatalkan.
  static bool requireLogin(BuildContext context) {
    if (isLoggedIn) return true;

    if (AppSettings().hapticEnabled) {
      AppHaptics.light();
    }
    showLoginPrompt(context);
    return false;
  }

  /// Menampilkan modal bottom sheet ringkas untuk mengajak pengguna masuk.
  static Future<void> showLoginPrompt(
    BuildContext context, {
    String title = 'Masuk ke Akun',
    String message = 'Masuk untuk menyimpan riwayat, bookmark, dan unduhan.',
    String dismissLabel = 'Nanti Saja',
    VoidCallback? onDismiss,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final sheetBg = colorScheme.surfaceContainer;
    final primaryBg = colorScheme.primary;
    final primaryFg = colorScheme.onPrimary;

    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: sheetBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colorScheme.onSurface.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  title,
                  style: TextStyle(
                    color: colorScheme.onSurface,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  message,
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton(
                    onPressed: () {
                      Navigator.pop(sheetCtx);
                      Navigator.push(
                        context,
                        buildFadeRoute(const AuthPage()),
                      );
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: primaryBg,
                      foregroundColor: primaryFg,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: Text(
                      'Masuk / Daftar',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: primaryFg,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.pop(sheetCtx);
                      onDismiss?.call();
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colorScheme.onSurface,
                      side: BorderSide(
                        color: colorScheme.outlineVariant.withValues(alpha: 0.4),
                        width: 1,
                      ),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: Text(
                      dismissLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colorScheme.onSurface,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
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
