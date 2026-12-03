import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/haptic_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'app_settings.dart';
import 'login_page.dart';
import 'main.dart';
import 'download_management_page.dart';
import 'murottal_audio_service.dart';
import 'prayer_notification_service.dart';
import 'theme_color_page.dart';
import 'theme/app_typography.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  User? get user => FirebaseAuth.instance.currentUser;
  final AppSettings _settings = AppSettings();
  final MurottalAudioService _audioService = MurottalAudioService();
  final PrayerNotificationService _prayerNotifService =
      PrayerNotificationService();

  Color get sageColor => _settings.sageColor;
  Color get surfaceColor => _settings.surfaceColor;
  Color get bgColor => _settings.bgColor;
  Color get textColor => _settings.textColor;

  int _downloadCount = 0;
  String? _localProfilePhotoPath;

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettingsChange);
    _prayerNotifService.addListener(_onSettingsChange);
    AppHaptics.enabledNotifier.addListener(_onSettingsChange);
    _prayerNotifService.loadSettings();
    _loadDownloadStats();
    _loadLocalProfilePhoto();
  }

  Future<void> _loadLocalProfilePhoto() async {
    final currentUser = user;
    if (currentUser == null || currentUser.isAnonymous) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedPath =
          prefs.getString('local_profile_photo_${currentUser.uid}');
      if (savedPath != null && await File(savedPath).exists()) {
        if (mounted) {
          setState(() => _localProfilePhotoPath = savedPath);
        }
        return;
      }

      // Fallback dari Firestore (bertahan setelah Hapus Data / ganti perangkat)
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .get();
      final data = doc.data();
      final photoBase64 = (data?['photoBase64'] ?? '').toString().trim();
      if (photoBase64.isNotEmpty) {
        final bytes = base64Decode(photoBase64);
        final appDir = await getApplicationDocumentsDirectory();
        final restoredPath =
            '${appDir.path}/profile_photo_${currentUser.uid}.jpg';
        await File(restoredPath).writeAsBytes(bytes, flush: true);
        await prefs.setString(
          'local_profile_photo_${currentUser.uid}',
          restoredPath,
        );
        if (mounted) {
          setState(() => _localProfilePhotoPath = restoredPath);
        }
      }
    } catch (e) {
      debugPrint('[Settings] load profile photo error: $e');
    }
  }

  Future<void> _loadDownloadStats() async {
    final downloads = await _audioService.getAllDownloadedSurahs();
    if (mounted) {
      setState(() {
        _downloadCount = downloads.length;
      });
    }
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChange);
    _prayerNotifService.removeListener(_onSettingsChange);
    AppHaptics.enabledNotifier.removeListener(_onSettingsChange);
    super.dispose();
  }

  void _onSettingsChange() => setState(() {});

  Future<void> _clearHistory() async {
    if (user == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user!.uid)
          .update({
        'last_read_surah': FieldValue.delete(),
        'last_pr13_title': FieldValue.delete(),
        'last_pr13_count': FieldValue.delete(),
      });
      if (mounted) {
        showTopNotification(context, "Riwayat baca berhasil dibersihkan");
      }
    } catch (e) {
      debugPrint("Gagal hapus riwayat: $e");
    }
  }

  void _showEditProfileModal(BuildContext context, User currentUser) {
    final nameController =
        TextEditingController(text: currentUser.displayName ?? '');
    String? tempPhotoPath = _localProfilePhotoPath;
    final sheetColorScheme = Theme.of(context).colorScheme;
    final text = textColor;

    showModalBottomSheet(
      context: context,
      backgroundColor: sheetColorScheme.surfaceContainer,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) {
          final cs = Theme.of(modalCtx).colorScheme;

          Future<void> pickFromGallery() async {
            if (_settings.hapticEnabled) AppHaptics.light();
            try {
              final picked = await ImagePicker().pickImage(
                source: ImageSource.gallery,
                maxWidth: 384,
                imageQuality: 70,
              );
              if (picked == null) return;
              final appDir = await getApplicationDocumentsDirectory();
              final targetPath =
                  '${appDir.path}/profile_photo_${currentUser.uid}.jpg';
              await File(picked.path).copy(targetPath);
              setModalState(() => tempPhotoPath = targetPath);
            } catch (e) {
              debugPrint('Gagal memilih foto: $e');
            }
          }

          return SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 14,
                bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: text.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    "Edit Profil",
                    style: AppTypography.title(
                      size: 18,
                      weight: FontWeight.w700,
                      color: text,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Lingkaran foto profil yang dapat diketuk untuk buka galeri
                  Center(
                    child: GestureDetector(
                      onTap: pickFromGallery,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 78,
                            height: 78,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: cs.primary.withValues(alpha: 0.14),
                            ),
                            child: ClipOval(
                              child: tempPhotoPath != null
                                  ? Image.file(
                                      File(tempPhotoPath!),
                                      key: ValueKey(
                                        '$tempPhotoPath-${DateTime.now().millisecondsSinceEpoch}',
                                      ),
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Icon(
                                        Icons.person_outline_rounded,
                                        color: cs.primary,
                                        size: 34,
                                      ),
                                    )
                                  : (currentUser.photoURL != null
                                      ? Image.network(
                                          currentUser.photoURL!,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => Icon(
                                            Icons.person_outline_rounded,
                                            color: cs.primary,
                                            size: 34,
                                          ),
                                        )
                                      : Icon(
                                          Icons.person_outline_rounded,
                                          color: cs.primary,
                                          size: 34,
                                        )),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Ubah Foto',
                            style: TextStyle(
                              color: cs.primary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  TextField(
                    controller: nameController,
                    style: TextStyle(color: text),
                    decoration: InputDecoration(
                      labelText: "Nama Tampilan",
                      labelStyle: TextStyle(color: text.withValues(alpha: 0.6)),
                      prefixIcon:
                          Icon(Icons.person_outline_rounded, color: cs.primary),
                      filled: true,
                      fillColor: cs.surfaceContainerHigh,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton(
                      onPressed: () async {
                        final newName = nameController.text.trim();
                        try {
                          if (newName.isNotEmpty) {
                            await currentUser.updateDisplayName(newName);
                            await FirebaseFirestore.instance
                                .collection('users')
                                .doc(currentUser.uid)
                                .set(
                                    {'name': newName}, SetOptions(merge: true));
                          }
                          if (tempPhotoPath != null) {
                            final prefs = await SharedPreferences.getInstance();
                            await prefs.setString(
                              'local_profile_photo_${currentUser.uid}',
                              tempPhotoPath!,
                            );
                            _localProfilePhotoPath = tempPhotoPath;

                            // Simpan foto terkompresi ke Firestore agar bertahan setelah Hapus Data
                            try {
                              final photoFile = File(tempPhotoPath!);
                              if (await photoFile.exists()) {
                                final bytes = await photoFile.readAsBytes();
                                final encoded = base64Encode(bytes);
                                await FirebaseFirestore.instance
                                    .collection('users')
                                    .doc(currentUser.uid)
                                    .set({
                                  'photoBase64': encoded,
                                  'photoUpdatedAt':
                                      FieldValue.serverTimestamp(),
                                }, SetOptions(merge: true));
                              }
                            } catch (e) {
                              debugPrint(
                                  'Gagal sinkron foto profil ke cloud: $e');
                            }
                          }
                          if (mounted) {
                            setState(() {});
                            Navigator.pop(modalCtx);
                            showTopNotification(
                              context,
                              "Profil berhasil diperbarui",
                            );
                          }
                        } catch (e) {
                          debugPrint("Gagal update profil: $e");
                        }
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: cs.primary,
                        foregroundColor: cs.onPrimary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      child: const Text(
                        "Simpan Perubahan",
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showDeleteAccountDialog() {
    if (_settings.hapticEnabled) AppHaptics.medium();
    final surface = surfaceColor;
    final text = textColor;
    final currentUser = user;
    if (currentUser == null || currentUser.isAnonymous) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Hapus Akun',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: text,
          ),
        ),
        content: Text(
          'Semua riwayat bacaan, catatan, dan data akunmu akan dihapus permanen. Tindakan ini tidak bisa dibatalkan.',
          style: TextStyle(
            color: text.withValues(alpha: 0.72),
            fontSize: 13.5,
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Batal',
              style: TextStyle(color: text.withValues(alpha: 0.6)),
            ),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              _deleteAccount();
            },
            style: FilledButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Hapus Akun',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteAccount() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null || currentUser.isAnonymous) return;

    try {
      final uid = currentUser.uid;
      // 1. Delete user firestore document
      try {
        await FirebaseFirestore.instance.collection('users').doc(uid).delete();
      } catch (e) {
        debugPrint("Error deleting firestore data: $e");
      }

      // 2. Delete user FirebaseAuth account
      try {
        await currentUser.delete();
      } catch (e) {
        debugPrint("Error deleting user auth: $e");
        await FirebaseAuth.instance.signOut();
      }

      if (mounted) {
        showTopNotification(context, "Akun dan seluruh data berhasil dihapus");
        Navigator.of(context).pushAndRemoveUntil(
          buildFadeRoute(const LoginPage()),
          (route) => false,
        );
      }
    } catch (e) {
      debugPrint("Gagal menghapus akun: $e");
      if (mounted) {
        showTopNotification(context, "Gagal menghapus akun",
            bgColor: Colors.redAccent);
      }
    }
  }

  void _showConfirmDialog(String title, String content, VoidCallback onConfirm,
      {Color confirmColor = Colors.redAccent}) {
    final surface = surfaceColor;
    final text = textColor;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: Text(title,
            style: TextStyle(color: text, fontWeight: FontWeight.bold)),
        content: Text(content, style: TextStyle(color: text.withOpacity(0.7))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child:
                Text("Batal", style: TextStyle(color: text.withOpacity(0.5))),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              onConfirm();
            },
            child: Text("Ya, Lanjut",
                style: TextStyle(
                    color: confirmColor, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // ─── Kontak WhatsApp ───────────────────────────────────────────────────────
  void _openWhatsApp() async {
    if (_settings.hapticEnabled) AppHaptics.light();
    final url = Uri.parse(
        'https://wa.me/6281234567890?text=Halo,%20saya%20ingin%20menanyakan%20tentang%20Saka');
    if (!await launchUrl(url)) {
      debugPrint('Gagal membuka WhatsApp');
    }
  }

  // ─── Tentang Saka ──────────────────────────────────────────────────────────
  void _showTentangKita() {
    final surface = surfaceColor;
    final bg = bgColor;
    final sage = sageColor;
    final text = textColor;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 4),
              Image.asset(
                'assets/images/kita462logo.png',
                width: 56,
                height: 56,
                fit: BoxFit.contain,
              ),
              const SizedBox(height: 16),
              Text(
                "Tentang Saka",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: text,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                "Versi 1.0.0",
                style: TextStyle(
                  color: text.withValues(alpha: 0.55),
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                "Saka berarti tiang atau penopang. Aplikasi ini hadir sebagai pendamping ibadah harian yang ringan, sepenuhnya dapat digunakan secara offline, dan bebas iklan agar kamu bisa beribadah dengan lebih tenang tanpa gangguan.\n\n"
                "Di dalamnya, kamu bisa mendengarkan audio murottal sambil mengikuti teks dengan tajwid berwarna, menghitung bacaan lewat dzikir counter, serta melanjutkan aktivitas dengan cepat melalui riwayat terakhir dan quick access.\n\n"
                "Dikembangkan oleh YasaApp, semoga Saka bisa menjadi teman kecil yang bermanfaat untuk menemani dan menjaga konsistensi ibadahmu setiap hari.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: text.withValues(alpha: 0.78),
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: sage,
                    foregroundColor: bg,
                    shape: const StadiumBorder(),
                  ),
                  child: const Text(
                    "Tutup",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tentangMenuItem({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: () {
        if (_settings.hapticEnabled) AppHaptics.light();
        onTap();
      },
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 18),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      color: textColor,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: textColor.withOpacity(0.4),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 14,
              color: Colors.white24,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        buildFadeRoute(const LoginPage()),
        (route) => false,
      );
    }
  }

  void _showFontSelectorModal(BuildContext context) {
    final sheetColorScheme = Theme.of(context).colorScheme;
    showModalBottomSheet(
      context: context,
      backgroundColor: sheetColorScheme.surfaceContainer,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        final colorScheme = Theme.of(ctx).colorScheme;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colorScheme.onSurface.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  "Pilih Font Arab",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "Berlaku untuk Al-Qur'an, doa, dan bacaan dzikir",
                  style: TextStyle(
                    fontSize: 12.5,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                Divider(
                  height: 1,
                  thickness: 0.5,
                  color: colorScheme.outlineVariant.withValues(alpha: 0.25),
                ),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const BouncingScrollPhysics(),
                    itemCount: AppSettings.arabicFontOptions.length,
                    separatorBuilder: (_, __) => Divider(
                      height: 1,
                      thickness: 0.5,
                      color: colorScheme.outlineVariant.withValues(alpha: 0.25),
                    ),
                    itemBuilder: (context, index) {
                      final option = AppSettings.arabicFontOptions[index];
                      final isSelected =
                          _settings.arabicFontFamily == option.key;

                      return InkWell(
                        onTap: () async {
                          if (_settings.hapticEnabled) {
                            AppHaptics.selection();
                          }
                          await _settings.setArabicFontFamily(option.key);
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      option.name,
                                      style: TextStyle(
                                        fontWeight: isSelected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: isSelected
                                            ? colorScheme.primary
                                            : colorScheme.onSurface,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      option.subtitle,
                                      style: TextStyle(
                                        color: colorScheme.onSurfaceVariant,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                "بِسْمِ اللّٰهِ",
                                style: AppSettings.getStyleForFont(
                                  option.key,
                                  baseStyle: TextStyle(
                                    fontSize: 19,
                                    color: isSelected
                                        ? colorScheme.primary
                                        : colorScheme.onSurface
                                            .withValues(alpha: 0.85),
                                  ),
                                ),
                              ),
                              if (isSelected) ...[
                                const SizedBox(width: 10),
                                Icon(
                                  Icons.check_rounded,
                                  size: 18,
                                  color: colorScheme.primary,
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showSumberReferensiModal(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    showModalBottomSheet(
      context: context,
      backgroundColor: colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: cs.onSurfaceVariant.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Sumber Referensi',
                  style: AppTypography.title(
                    size: 18,
                    weight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  "Al-Qur'an & Terjemahan",
                  style: AppTypography.title(
                    size: 14.5,
                    weight: FontWeight.w600,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Mushaf Standar Indonesia (LPMQ), Kementerian Agama RI.',
                  style: AppTypography.body(
                    size: 13,
                    color: cs.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 14),
                Divider(
                  height: 1,
                  thickness: 0.5,
                  color: cs.outlineVariant.withValues(alpha: 0.3),
                ),
                const SizedBox(height: 14),
                Text(
                  'Kumpulan Doa, Sholat Sunnah & PR 13',
                  style: AppTypography.title(
                    size: 14.5,
                    weight: FontWeight.w600,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Buku himpunan doa fisik, ayat Al-Qur\'an, dan riwayat hadis.',
                  style: AppTypography.body(
                    size: 13,
                    color: cs.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;

    final currentUser = user;
    final isGuest = currentUser == null || currentUser.isAnonymous;
    final displayName =
        isGuest ? 'Si Fulan' : (currentUser.displayName ?? 'Si Fulan');
    final subtitleProfile =
        isGuest ? 'Mode Tamu' : (currentUser.email ?? 'Akun Google');

    final String notifStatus = _prayerNotifService.notificationsEnabled
        ? (_prayerNotifService.reminderMinutesBefore == 0
            ? 'Saat Adzan'
            : '${_prayerNotifService.reminderMinutesBefore} mnt')
        : 'Nonaktif';

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        title: Text(
          'Pengaturan',
          style: AppTypography.title(
            size: 18,
            weight: FontWeight.w700,
            letterSpacing: -0.3,
            color: colorScheme.onSurface,
          ),
        ),
        backgroundColor: scaffoldBg,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          // ── Kartu Profil Horizontal Ringkas ──────────────────────────────
          Material(
            color: colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                if (_settings.hapticEnabled) AppHaptics.light();
                if (isGuest) {
                  Navigator.push(context, buildFadeRoute(const LoginPage()))
                      .then((_) => setState(() {}));
                } else {
                  _showEditProfileModal(context, currentUser);
                }
              },
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colorScheme.primary.withValues(alpha: 0.14),
                      ),
                      child: ClipOval(
                        child: !isGuest && _localProfilePhotoPath != null
                            ? Image.file(
                                File(_localProfilePhotoPath!),
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Icon(
                                  Icons.person_outline_rounded,
                                  color: colorScheme.primary,
                                  size: 26,
                                ),
                              )
                            : (!isGuest && currentUser.photoURL != null
                                ? Image.network(
                                    currentUser.photoURL!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Icon(
                                      Icons.person_outline_rounded,
                                      color: colorScheme.primary,
                                      size: 26,
                                    ),
                                  )
                                : Icon(
                                    Icons.person_outline_rounded,
                                    color: colorScheme.primary,
                                    size: 26,
                                  )),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.title(
                              size: 16,
                              weight: FontWeight.w700,
                              letterSpacing: -0.2,
                              color: colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitleProfile,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.body(
                              size: 12,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (isGuest)
                      Material(
                        color: colorScheme.primary,
                        borderRadius: BorderRadius.circular(999),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () {
                            if (_settings.hapticEnabled) {
                              AppHaptics.light();
                            }
                            Navigator.push(
                                    context, buildFadeRoute(const LoginPage()))
                                .then((_) => setState(() {}));
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            child: Text(
                              'Masuk',
                              style: AppTypography.label(
                                size: 13,
                                weight: FontWeight.w600,
                                color: colorScheme.onPrimary,
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      IconButton(
                        icon: Icon(
                          Icons.logout_rounded,
                          size: 20,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        tooltip: 'Keluar',
                        padding: EdgeInsets.zero,
                        constraints:
                            const BoxConstraints(minWidth: 36, minHeight: 36),
                        onPressed: () {
                          if (_settings.hapticEnabled) {
                            AppHaptics.light();
                          }
                          _showConfirmDialog(
                            'Keluar?',
                            'Kamu akan logout dari akun ini.',
                            _logout,
                            confirmColor: Colors.redAccent,
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // ── Grup 1 (Tanpa Label) ─────────────────────────────────────────
          _buildGroupContainer(
            colorScheme: colorScheme,
            children: [
              _buildRowTile(
                icon: Icons.notifications_none_rounded,
                title: 'Pengingat Waktu Sholat',
                trailingValue: notifStatus,
                colorScheme: colorScheme,
                onTap: () => _showNotificationSettingsBottomSheet(context),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // ── Grup 2 — Tampilan & Al-Qur'an ────────────────────────────────
          _sectionLabel("Tampilan & Al-Qur'an", colorScheme),
          _buildGroupContainer(
            colorScheme: colorScheme,
            children: [
              // Ukuran Font Arab + Slider + Preview LPMQ Bersih
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.format_size_rounded,
                          size: 20,
                          color: colorScheme.onSurface.withValues(alpha: 0.75),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            'Ukuran Font Arab',
                            style: AppTypography.body(
                              size: 15,
                              weight: FontWeight.w500,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                        Text(
                          '${_settings.arabicFontSize.toInt()}px',
                          style: AppTypography.body(
                            size: 13,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 3,
                        thumbShape:
                            const RoundSliderThumbShape(enabledThumbRadius: 7),
                        overlayShape:
                            const RoundSliderOverlayShape(overlayRadius: 16),
                      ),
                      child: Slider(
                        value: _settings.arabicFontSize,
                        min: 20,
                        max: 40,
                        divisions: 4,
                        activeColor: colorScheme.primary,
                        inactiveColor:
                            colorScheme.outlineVariant.withValues(alpha: 0.35),
                        onChanged: (val) async {
                          if (_settings.hapticEnabled) {
                            AppHaptics.selection();
                          }
                          await _settings.setArabicFontSize(val);
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'بِسْمِ اللّٰهِ الرَّحْمٰنِ الرَّحِيْمِ',
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      style: _settings.getArabicStyle(
                        fontSize: _settings.arabicFontSize,
                        color: colorScheme.onSurface,
                        height: 1.7,
                      ),
                    ),
                  ],
                ),
              ),
              _groupDivider(colorScheme),
              _buildRowTile(
                icon: Icons.font_download_outlined,
                title: 'Jenis Font Arab',
                trailingValue: _settings.arabicFontFamily,
                colorScheme: colorScheme,
                onTap: () => _showFontSelectorModal(context),
              ),
              _groupDivider(colorScheme),
              _buildSwitchRow(
                icon: Icons.translate_rounded,
                title: 'Tampilkan Terjemahan',
                value: _settings.showTranslation,
                colorScheme: colorScheme,
                onChanged: (val) => _settings.setShowTranslation(val),
              ),
              _groupDivider(colorScheme),
              _buildSwitchRow(
                icon: Icons.abc_rounded,
                title: 'Tampilkan Transliterasi',
                value: _settings.showLatin,
                colorScheme: colorScheme,
                onChanged: (val) => _settings.setShowLatin(val),
              ),
              _groupDivider(colorScheme),
              _buildSwitchRow(
                icon: Icons.palette_outlined,
                title: 'Tajwid Berwarna',
                value: _settings.showTajwid,
                colorScheme: colorScheme,
                onChanged: (val) => _settings.setShowTajwid(val),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // ── Grup 3 — Tampilan Aplikasi ───────────────────────────────────
          _sectionLabel('Tampilan Aplikasi', colorScheme),
          _buildGroupContainer(
            colorScheme: colorScheme,
            children: [
              _buildRowTile(
                icon: Icons.color_lens_outlined,
                title: 'Warna Tema',
                trailingValue: _settings.activeColorName,
                colorScheme: colorScheme,
                onTap: () {
                  Navigator.of(context).push(
                    buildVerticalFadeRoute(const ThemeColorPage()),
                  );
                },
              ),
              _groupDivider(colorScheme),
              _buildSwitchRow(
                icon: _settings.isDarkMode
                    ? Icons.dark_mode_outlined
                    : Icons.light_mode_outlined,
                title: _settings.isDarkMode ? 'Mode Gelap' : 'Mode Terang',
                value: _settings.isDarkMode,
                colorScheme: colorScheme,
                onChanged: (val) => _settings.setThemeMode(
                  val ? ThemeMode.dark : ThemeMode.light,
                ),
              ),
              _groupDivider(colorScheme),
              _buildSwitchRow(
                icon: Icons.vibration_rounded,
                title: 'Umpan Balik Haptik',
                value: AppHaptics.isEnabled,
                colorScheme: colorScheme,
                onChanged: (val) => _settings.setHaptic(val),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // ── Grup 4 — Data & Riwayat ──────────────────────────────────────
          _sectionLabel('Data & Riwayat', colorScheme),
          _buildGroupContainer(
            colorScheme: colorScheme,
            children: [
              _buildRowTile(
                icon: Icons.arrow_downward_rounded,
                title: 'Kelola Unduhan Murottal',
                trailingValue:
                    _downloadCount > 0 ? '$_downloadCount surah' : null,
                colorScheme: colorScheme,
                onTap: () async {
                  await Navigator.push(
                    context,
                    buildVerticalFadeRoute(const DownloadManagementPage()),
                  );
                  _loadDownloadStats();
                },
              ),
              _groupDivider(colorScheme),
              _buildRowTile(
                icon: Icons.history_rounded,
                title: 'Bersihkan Riwayat Baca',
                colorScheme: colorScheme,
                onTap: () => _showConfirmDialog(
                  'Bersihkan Riwayat Baca?',
                  "Data bacaan terakhir Al-Qur'an dan PR 13 kamu akan dibersihkan. Akun kamu tetap aman.",
                  _clearHistory,
                ),
              ),
              if (!isGuest) ...[
                _groupDivider(colorScheme),
                _buildRowTile(
                  icon: Icons.person_remove_outlined,
                  title: 'Hapus Akun Pengguna',
                  titleColor: colorScheme.error,
                  iconColor: colorScheme.error,
                  colorScheme: colorScheme,
                  onTap: _showDeleteAccountDialog,
                ),
              ],
            ],
          ),

          const SizedBox(height: 20),

          // ── Grup 5 — Lainnya ─────────────────────────────────────────────
          _sectionLabel('Lainnya', colorScheme),
          _buildGroupContainer(
            colorScheme: colorScheme,
            children: [
              _buildRowTile(
                icon: Icons.menu_book_outlined,
                title: 'Sumber Referensi',
                trailingValue: 'Kemenag RI',
                colorScheme: colorScheme,
                onTap: () => _showSumberReferensiModal(context),
              ),
              _groupDivider(colorScheme),
              _buildRowTile(
                icon: Icons.help_outline_rounded,
                title: 'Tanya Jawab & Bantuan',
                colorScheme: colorScheme,
                onTap: () => _showFaqBottomSheet(context),
              ),
              _groupDivider(colorScheme),
              _buildRowTile(
                icon: Icons.chat_bubble_outline_rounded,
                title: 'Kirim Masukan',
                colorScheme: colorScheme,
                onTap: () {
                  final cur = FirebaseAuth.instance.currentUser;
                  if (cur != null && !cur.isAnonymous) {
                    _showFeedbackDialog(
                        context, sageColor, surfaceColor, cur.email ?? '');
                  } else {
                    _showGuestFeedbackDialog(context, sageColor, surfaceColor);
                  }
                },
              ),
              _groupDivider(colorScheme),
              _buildRowTile(
                icon: Icons.shield_outlined,
                title: 'Kebijakan Privasi',
                colorScheme: colorScheme,
                onTap: () => _showPrivacyPolicyBottomSheet(context),
              ),
              _groupDivider(colorScheme),
              _buildRowTile(
                icon: Icons.ios_share_rounded,
                title: 'Bagikan Aplikasi',
                colorScheme: colorScheme,
                onTap: () async {
                  final url =
                      Uri.parse('https://apkpure.com/p/com.kita462.quran');
                  if (!await launchUrl(url)) {
                    debugPrint('Gagal membuka link bagikan');
                  }
                },
              ),
              _groupDivider(colorScheme),
              _buildRowTile(
                icon: Icons.info_outline_rounded,
                title: 'Tentang Aplikasi',
                trailingValue: 'v1.0.0',
                colorScheme: colorScheme,
                onTap: _showTentangKita,
              ),
            ],
          ),

          const SizedBox(height: 20),

          // ── Footer Dukungan Ringkas ──────────────────────────────────────
          _buildGroupContainer(
            colorScheme: colorScheme,
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Icon(
                      Icons.favorite_border_rounded,
                      size: 20,
                      color: colorScheme.onSurface.withValues(alpha: 0.75),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        'Dukung Pengembangan',
                        style: AppTypography.body(
                          size: 15,
                          weight: FontWeight.w500,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                    Material(
                      color: colorScheme.primary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () async {
                          if (_settings.hapticEnabled) {
                            AppHaptics.light();
                          }
                          final url = Uri.parse('https://saweria.co/SakaApp');
                          if (!await launchUrl(url)) {
                            debugPrint('Could not launch $url');
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 7),
                          child: Text(
                            'Apresisasi',
                            style: AppTypography.label(
                              size: 12.5,
                              weight: FontWeight.w700,
                              color: colorScheme.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─── Clean Grouped Helpers ──────────────────────────────────────────────────

  Widget _sectionLabel(String title, ColorScheme colorScheme) {
    return Padding(
      padding: const EdgeInsets.only(left: 6, bottom: 8),
      child: Text(
        title,
        style: AppTypography.label(
          size: 13,
          weight: FontWeight.w600,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _buildGroupContainer({
    required ColorScheme colorScheme,
    required List<Widget> children,
  }) {
    return Material(
      color: colorScheme.surfaceContainer,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }

  Widget _groupDivider(ColorScheme colorScheme) => Divider(
        color: colorScheme.outlineVariant.withValues(alpha: 0.3),
        height: 1,
        thickness: 0.5,
        indent: 48,
        endIndent: 16,
      );

  Widget _buildRowTile({
    required IconData icon,
    required String title,
    required ColorScheme colorScheme,
    required VoidCallback onTap,
    String? trailingValue,
    Color? titleColor,
    Color? iconColor,
  }) {
    return InkWell(
      onTap: () {
        if (_settings.hapticEnabled) AppHaptics.light();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: iconColor ?? colorScheme.onSurface.withValues(alpha: 0.75),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.body(
                  size: 15,
                  weight: FontWeight.w500,
                  color: titleColor ?? colorScheme.onSurface,
                ),
              ),
            ),
            if (trailingValue != null && trailingValue.isNotEmpty) ...[
              const SizedBox(width: 8),
              Text(
                trailingValue,
                style: AppTypography.body(
                  size: 13,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.55),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSwitchRow({
    required IconData icon,
    required String title,
    required bool value,
    required ColorScheme colorScheme,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Icon(
            icon,
            size: 20,
            color: colorScheme.onSurface.withValues(alpha: 0.75),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.body(
                size: 15,
                weight: FontWeight.w500,
                color: colorScheme.onSurface,
              ),
            ),
          ),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeColor: colorScheme.primary,
          ),
        ],
      ),
    );
  }

  final List<Map<String, String>> _faqs = const [
    {
      'q': 'Kenapa beberapa fitur perlu masuk akun?',
      'a':
          'Riwayat baca, PR 13, pin akses cepat, catatan, dan unduhan murottal butuh akun agar data tersimpan aman.',
    },
    {
      'q': 'Bagaimana cara membuat catatan?',
      'a':
          'Buka menu Catatan di Beranda atau ketuk ikon catatan di halaman surah untuk menulis dan menyisipkan ayat.',
    },
    {
      'q': 'Apa fungsi Assistive Touch saat membaca?',
      'a':
          'Memudahkan auto scroll, lompat cepat ke surah atau ayat, dan mengatur tampilan bacaan dengan satu tangan.',
    },
    {
      'q': 'Bagaimana cara memutar murottal offline?',
      'a':
          'Masuk akun, buka Murottal, pilih qari, lalu ketuk ikon unduh di samping surah yang diinginkan.',
    },
    {
      'q': 'Ke mana saya bisa mengirim saran?',
      'a':
          'Gunakan menu Pengaturan > Kirim Masukan atau email ke yasaappcrp@gmail.com.',
    },
  ];

  void _showNotificationSettingsBottomSheet(BuildContext context) {
    if (_settings.hapticEnabled) AppHaptics.light();
    final notifService = _prayerNotifService;

    showModalBottomSheet(
      context: context,
      backgroundColor: surfaceColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final isMasterEnabled = notifService.notificationsEnabled;
          final reminderMin = notifService.reminderMinutesBefore;
          final enabledPrayers = notifService.enabledPrayers;

          return Padding(
            padding: EdgeInsets.only(
              left: 24,
              right: 24,
              bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              top: 12,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: textColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  "Pengingat Waktu Sholat",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 16),

                // Master switch row
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: bgColor.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Aktifkan Pengingat",
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: textColor,
                              ),
                            ),
                            Text(
                              isMasterEnabled ? "Notifikasi aktif" : "Nonaktif",
                              style: TextStyle(
                                fontSize: 11.5,
                                color: textColor.withValues(alpha: 0.45),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: isMasterEnabled,
                        activeThumbColor: sageColor,
                        onChanged: (val) {
                          if (_settings.hapticEnabled) {
                            AppHaptics.light();
                          }
                          notifService.setNotificationsEnabled(val);
                          setModalState(() {});
                          setState(() {});
                        },
                      ),
                    ],
                  ),
                ),

                if (isMasterEnabled) ...[
                  const SizedBox(height: 16),
                  Text(
                    "Waktu Pengingat Sebelum Adzan",
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: textColor.withValues(alpha: 0.8),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [0, 5, 10, 15, 20, 30].map((mins) {
                        final isSelected = reminderMin == mins;
                        final label = mins == 0 ? 'Saat Adzan' : '$mins Menit';
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: InkWell(
                            onTap: () {
                              if (_settings.hapticEnabled) {
                                AppHaptics.selection();
                              }
                              notifService.setReminderMinutes(mins);
                              setModalState(() {});
                              setState(() {});
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? sageColor
                                    : bgColor.withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                label,
                                style: TextStyle(
                                  color: isSelected
                                      ? (_settings.isDarkMode
                                          ? Colors.black
                                          : Colors.white)
                                      : textColor.withValues(alpha: 0.8),
                                  fontSize: 12,
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    "Pilih Jadwal Sholat",
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: textColor.withValues(alpha: 0.8),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    decoration: BoxDecoration(
                      color: bgColor.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: ['Subuh', 'Dzuhur', 'Ashar', 'Maghrib', 'Isya']
                          .asMap()
                          .entries
                          .map((entry) {
                        final idx = entry.key;
                        final sholat = entry.value;
                        final isEnabled = enabledPrayers[sholat] ?? true;
                        return Column(
                          children: [
                            if (idx > 0)
                              Divider(
                                  color: textColor.withValues(alpha: 0.06),
                                  height: 1),
                            Row(
                              children: [
                                Text(
                                  sholat,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: textColor.withValues(alpha: 0.85),
                                  ),
                                ),
                                const Spacer(),
                                Transform.scale(
                                  scale: 0.8,
                                  child: Switch.adaptive(
                                    value: isEnabled,
                                    activeThumbColor: sageColor,
                                    onChanged: (val) {
                                      if (_settings.hapticEnabled) {
                                        AppHaptics.light();
                                      }
                                      notifService.setPrayerEnabled(
                                          sholat, val);
                                      setModalState(() {});
                                      setState(() {});
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ],

                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context),
                    style: FilledButton.styleFrom(
                      backgroundColor: sageColor,
                      foregroundColor: _settings.isDarkMode
                          ? const Color(0xFF1A1C19)
                          : Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                    child: const Text(
                      "Selesai",
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showFaqBottomSheet(BuildContext context) {
    if (_settings.hapticEnabled) AppHaptics.light();
    int? localExpandedIdx;
    final sheetColorScheme = Theme.of(context).colorScheme;

    showModalBottomSheet(
      context: context,
      backgroundColor: sheetColorScheme.surfaceContainer,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final colorScheme = Theme.of(context).colorScheme;
          return SafeArea(
            top: false,
            child: Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.84,
              ),
              padding: EdgeInsets.fromLTRB(
                24,
                12,
                24,
                MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colorScheme.onSurface.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    "Tanya Jawab & Bantuan",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: colorScheme.onSurface,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Informasi seputar penggunaan aplikasi Saka",
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Divider(
                    height: 1,
                    thickness: 0.5,
                    color: colorScheme.outlineVariant.withValues(alpha: 0.25),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        children: [
                          ..._faqs.asMap().entries.map((entry) {
                            final idx = entry.key;
                            final item = entry.value;
                            final isExpanded = localExpandedIdx == idx;

                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (idx > 0)
                                  Divider(
                                    height: 1,
                                    thickness: 0.5,
                                    color: colorScheme.outlineVariant
                                        .withValues(alpha: 0.25),
                                  ),
                                Theme(
                                  data: Theme.of(context).copyWith(
                                      dividerColor: Colors.transparent),
                                  child: ExpansionTile(
                                    tilePadding: const EdgeInsets.symmetric(
                                        horizontal: 2, vertical: 2),
                                    childrenPadding:
                                        const EdgeInsets.fromLTRB(2, 0, 2, 14),
                                    initiallyExpanded: isExpanded,
                                    onExpansionChanged: (expanded) {
                                      if (_settings.hapticEnabled) {
                                        AppHaptics.selection();
                                      }
                                      setModalState(() {
                                        localExpandedIdx =
                                            expanded ? idx : null;
                                      });
                                    },
                                    title: Text(
                                      item['q']!,
                                      style: TextStyle(
                                        color: isExpanded
                                            ? colorScheme.primary
                                            : colorScheme.onSurface
                                                .withValues(alpha: 0.92),
                                        fontSize: 13.5,
                                        fontWeight: isExpanded
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                      ),
                                    ),
                                    trailing: Icon(
                                      isExpanded
                                          ? Icons.keyboard_arrow_up_rounded
                                          : Icons.keyboard_arrow_down_rounded,
                                      color: isExpanded
                                          ? colorScheme.primary
                                          : colorScheme.onSurface
                                              .withValues(alpha: 0.45),
                                      size: 20,
                                    ),
                                    children: [
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          item['a']!,
                                          style: TextStyle(
                                            color: colorScheme.onSurface
                                                .withValues(alpha: 0.75),
                                            fontSize: 12.5,
                                            height: 1.55,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          }),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showPrivacyPolicyBottomSheet(BuildContext context) {
    if (_settings.hapticEnabled) AppHaptics.light();
    final sheetColorScheme = Theme.of(context).colorScheme;

    const List<Map<String, dynamic>> privacySections = [
      {
        'num': '1',
        'title': 'Akun & Autentikasi',
        'body':
            'Login Email dan Google dikelola Firebase Authentication untuk menyinkronkan riwayat, PR 13, pin, dan catatan.',
      },
      {
        'num': '2',
        'title': 'Catatan & Progres Ibadah',
        'body':
            'Catatan, bookmark ayat, dan riwayat bacaan tersimpan di perangkat Anda dan tersinkronisasi ke akun pribadi.',
      },
      {
        'num': '3',
        'title': 'Akses Lokasi',
        'body':
            'Izin lokasi opsional dipakai lokal untuk menghitung jadwal sholat dan kiblat, tanpa dikirim ke pihak ketiga.',
      },
      {
        'num': '4',
        'title': 'Unduhan Offline',
        'body':
            'Audio murottal yang diunduh disimpan di penyimpanan internal aplikasi agar dapat diputar tanpa internet.',
      },
      {
        'num': '5',
        'title': 'Penghapusan Data & Akun',
        'body':
            'Anda dapat membersihkan riwayat atau menghapus akun permanen kapan saja melalui menu Data & Riwayat.',
      },
      {
        'num': '6',
        'title': 'Bebas Iklan & Pelacak',
        'body':
            'Saka bebas iklan dan tidak membagikan data pengguna. Pertanyaan dapat dikirim ke:',
        'hasEmail': true,
      },
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: sheetColorScheme.surfaceContainer,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (ctx) {
        final colorScheme = Theme.of(ctx).colorScheme;
        return SafeArea(
          top: false,
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.84,
            ),
            padding: EdgeInsets.fromLTRB(
              24,
              12,
              24,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colorScheme.onSurface.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  "Kebijakan Privasi",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "Keamanan data, privasi & perlindungan informasi",
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 16),
                Divider(
                  height: 1,
                  thickness: 0.5,
                  color: colorScheme.outlineVariant.withValues(alpha: 0.25),
                ),
                const SizedBox(height: 16),
                Flexible(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (int i = 0; i < privacySections.length; i++) ...[
                          if (i > 0) const SizedBox(height: 16),
                          Text(
                            '${privacySections[i]['num']}. ${privacySections[i]['title']}',
                            style: TextStyle(
                              color: colorScheme.onSurface,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            privacySections[i]['body'] as String,
                            style: TextStyle(
                              color:
                                  colorScheme.onSurface.withValues(alpha: 0.75),
                              fontSize: 13,
                              height: 1.55,
                            ),
                          ),
                          if (privacySections[i]['hasEmail'] == true) ...[
                            const SizedBox(height: 6),
                            GestureDetector(
                              onTap: () async {
                                final Uri emailUri = Uri(
                                  scheme: 'mailto',
                                  path: 'yasaappcrp@gmail.com',
                                  queryParameters: {
                                    'subject': 'Pertanyaan Privasi - Saka'
                                  },
                                );
                                await launchUrl(emailUri);
                              },
                              child: Text(
                                'yasaappcrp@gmail.com',
                                style: TextStyle(
                                  color: colorScheme.primary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  decoration: TextDecoration.underline,
                                  decorationColor: colorScheme.primary,
                                ),
                              ),
                            ),
                          ],
                        ],
                        const SizedBox(height: 8),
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

  // ── Feedback / Saran Dialogs ─────────────────────────────────────────────

  Future<void> _submitFeedback(
      BuildContext sheetContext, String message) async {
    if (message.trim().isEmpty) {
      showTopNotification(context, 'Tulis saranmu dulu ya!',
          bgColor: Colors.orangeAccent);
      return;
    }
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null || currentUser.isAnonymous) {
      showTopNotification(context, 'Kamu perlu masuk untuk mengirim saran',
          bgColor: Colors.orangeAccent);
      return;
    }
    try {
      await FirebaseFirestore.instance.collection('feedbacks').add({
        'uid': currentUser.uid,
        'email': currentUser.email,
        'name': currentUser.displayName ?? 'Pengguna',
        'message': message.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        Navigator.pop(sheetContext);
        showTopNotification(context, 'Terima kasih! Saranmu berhasil dikirim.');
      }
    } catch (e) {
      if (mounted) {
        showTopNotification(context, 'Gagal mengirim saran: $e',
            bgColor: Colors.redAccent);
      }
    }
  }

  void _showFeedbackDialog(
      BuildContext context, Color sage, Color surface, String email) {
    final controller = TextEditingController();
    final textColor = _settings.textColor;
    final isDark = _settings.isDarkMode;
    final inputBg = isDark ? const Color(0xFF1A1C19) : const Color(0xFFEAEAEA);
    final onSageColor = isDark ? const Color(0xFF1A1C19) : Colors.white;

    showModalBottomSheet(
      context: context,
      backgroundColor: surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
            left: 24,
            right: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            top: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
                child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                        color: textColor.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 24),
            Text("Kirim Saran & Masukan",
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: textColor)),
            Text("Email: $email", style: TextStyle(color: sage, fontSize: 12)),
            const SizedBox(height: 16),
            TextField(
                controller: controller,
                maxLines: 4,
                style: TextStyle(color: textColor, fontSize: 14),
                decoration: InputDecoration(
                    hintText: "Tulis saranmu untuk Saka...",
                    hintStyle: TextStyle(
                        color: textColor.withOpacity(0.4), fontSize: 13),
                    filled: true,
                    fillColor: inputBg,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none))),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                onPressed: () => _submitFeedback(ctx, controller.text),
                icon: const Icon(Icons.send_rounded, size: 18),
                label: const Text(
                  "Kirim Sekarang",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: sage,
                  foregroundColor: onSageColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showGuestFeedbackDialog(
      BuildContext context, Color sage, Color surface) {
    final controller = TextEditingController();
    final textColor = _settings.textColor;
    final isDark = _settings.isDarkMode;
    final inputBg = isDark ? const Color(0xFF1A1C19) : const Color(0xFFEAEAEA);
    final onSageColor = isDark ? const Color(0xFF1A1C19) : Colors.white;

    showModalBottomSheet(
      context: context,
      backgroundColor: surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
            left: 24,
            right: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            top: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
                child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                        color: textColor.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 24),
            Text("Kirim Saran & Masukan",
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: textColor)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.orangeAccent.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline,
                      color: Colors.orangeAccent, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      "Kamu perlu masuk untuk mengirim saran",
                      style: TextStyle(
                          color: Colors.orangeAccent.withOpacity(0.9),
                          fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
                controller: controller,
                maxLines: 4,
                style: TextStyle(color: textColor, fontSize: 14),
                decoration: InputDecoration(
                    hintText: "Tulis saranmu dulu...",
                    hintStyle: TextStyle(
                        color: textColor.withOpacity(0.4), fontSize: 13),
                    filled: true,
                    fillColor: inputBg,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none))),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(context, buildFadeRoute(const LoginPage()));
                },
                style: FilledButton.styleFrom(
                  backgroundColor: sage,
                  foregroundColor: onSageColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  "Masuk untuk Kirim Saran",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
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
