import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:url_launcher/url_launcher.dart';
import 'app_settings.dart';
import 'login_page.dart';
import 'main.dart';
import 'download_management_page.dart';
import 'murottal_audio_service.dart';
import 'prayer_notification_service.dart';
import 'theme_color_page.dart';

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
  int _downloadSizeBytes = 0;
  int? _expandedFaqIndex;

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettingsChange);
    _prayerNotifService.addListener(_onSettingsChange);
    _prayerNotifService.loadSettings();
    _loadDownloadStats();
  }

  Future<void> _loadDownloadStats() async {
    final downloads = await _audioService.getAllDownloadedSurahs();
    final size = await _audioService.getTotalDownloadSizeBytes();
    if (mounted) {
      setState(() {
        _downloadCount = downloads.length;
        _downloadSizeBytes = size;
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

  void _showDeleteAccountDialog() {
    if (_settings.hapticEnabled) HapticFeedback.mediumImpact();
    final surface = surfaceColor;
    final text = textColor;
    final currentUser = user;
    if (currentUser == null || currentUser.isAnonymous) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.redAccent.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.warning_amber_rounded,
                  color: Colors.redAccent, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                "Hapus Akun?",
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold, color: text),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Akun (${currentUser.email ?? 'Google'}) beserta seluruh data riwayat, streak, dan progres akan dihapus permanen dari server.",
              style: TextStyle(
                  color: text.withOpacity(0.7), fontSize: 13, height: 1.5),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.redAccent.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.redAccent.withOpacity(0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline_rounded,
                      color: Colors.redAccent, size: 16),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      "Ini BUKAN sekadar hapus riwayat. Akun akan dihapus selamanya dan tidak dapat dikembalikan.",
                      style: TextStyle(
                          color: Colors.redAccent,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child:
                Text("Batal", style: TextStyle(color: text.withOpacity(0.5))),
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
                  borderRadius: BorderRadius.circular(14)),
            ),
            child: const Text("Hapus Akun Saya",
                style: TextStyle(fontWeight: FontWeight.bold)),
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
          buildSlideRoute(const LoginPage()),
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
    if (_settings.hapticEnabled) HapticFeedback.lightImpact();
    final url = Uri.parse(
        'https://wa.me/6281234567890?text=Halo,%20saya%20ingin%20menanyakan%20tentang%20Kita%2046.2');
    if (!await launchUrl(url)) {
      debugPrint('Gagal membuka WhatsApp');
    }
  }

  // ─── Tentang Kita 46.2 ─────────────────────────────────────────────────────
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
              // Icon + Judul
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: sage.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(Icons.info_outline, color: sage, size: 40),
              ),
              const SizedBox(height: 20),
              Text(
                "Tentang Kita 46.2",
                style: TextStyle(
                    fontSize: 22, fontWeight: FontWeight.bold, color: text),
              ),
              const SizedBox(height: 6),
              Text(
                "Versi 1.2.0",
                style: TextStyle(color: text.withOpacity(0.4), fontSize: 12),
              ),
              const SizedBox(height: 20),
              Text(
                "Kita 46.2 adalah platform all-in-one ibadah yang menggantikan buku fisik jadi digital lebih praktis dan mudah diakses kapan saja.",
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: text.withOpacity(0.75), fontSize: 13, height: 1.5),
              ),
              const SizedBox(height: 24),

              // What's New Section (dengan dot / bullet, tanpa emoji)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: sage.withOpacity(0.25)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.new_releases_outlined,
                            color: sage, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          "Yang Baru di v1.2.0",
                          style: TextStyle(
                            color: sage,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _whatsNewItem(
                        "Cover murottal dengan video background pemandangan",
                        text: text,
                        sage: sage),
                    _whatsNewItem(
                        "Countdown waktu sholat & progress bar waktu nyata",
                        text: text,
                        sage: sage),
                    _whatsNewItem("Pengaturan notifikasi pengingat sholat",
                        text: text, sage: sage),
                    _whatsNewItem("Pusat Bantuan & FAQ terintegrasi",
                        text: text, sage: sage),
                    _whatsNewItem(
                        "Mode Mushaf (membaca seperti buku Al-Qur'an)",
                        text: text,
                        sage: sage),
                    _whatsNewItem("Mode Terang, Gelap, & Ikuti Sistem",
                        text: text, sage: sage),
                    _whatsNewItem("Kebijakan Privasi dalam aplikasi",
                        text: text, sage: sage),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Tombol Tutup
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: sage,
                    foregroundColor: bg,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text("Tutup",
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _whatsNewItem(String contentText,
      {required Color text, required Color sage}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 6, right: 10),
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: sage,
              shape: BoxShape.circle,
            ),
          ),
          Expanded(
            child: Text(
              contentText,
              style: TextStyle(
                color: text.withOpacity(0.8),
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
        ],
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
        if (_settings.hapticEnabled) HapticFeedback.lightImpact();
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
        buildSlideRoute(const LoginPage()),
        (route) => false,
      );
    }
  }

  void _showFontSelectorModal(BuildContext context) {
    final text = textColor;
    showModalBottomSheet(
      context: context,
      backgroundColor: bgColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: text.withOpacity(0.24),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: sageColor.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.font_download_rounded,
                            color: sageColor, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Pilih Font Arab",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: text,
                            ),
                          ),
                          Text(
                            "Berlaku untuk Al-Qur'an, Doa, & semua bacaan",
                            style: TextStyle(
                              fontSize: 12,
                              color: text.withOpacity(0.5),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: AppSettings.arabicFontOptions.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final option = AppSettings.arabicFontOptions[index];
                      final isSelected =
                          _settings.arabicFontFamily == option.key;

                      return InkWell(
                        onTap: () async {
                          if (_settings.hapticEnabled) {
                            HapticFeedback.selectionClick();
                          }
                          await _settings.setArabicFontFamily(option.key);
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? sageColor.withOpacity(0.15)
                                : surfaceColor,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected
                                  ? sageColor.withOpacity(0.6)
                                  : text.withOpacity(0.08),
                              width: isSelected ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          option.name,
                                          style: TextStyle(
                                            fontWeight: isSelected
                                                ? FontWeight.bold
                                                : FontWeight.w500,
                                            color:
                                                isSelected ? sageColor : text,
                                            fontSize: 14,
                                          ),
                                        ),
                                        if (isSelected) ...[
                                          const SizedBox(width: 8),
                                          Icon(
                                            Icons.check_circle_rounded,
                                            size: 16,
                                            color: sageColor,
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      option.subtitle,
                                      style: TextStyle(
                                        color: text.withOpacity(0.4),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                "بِسْمِ اللَّهِ",
                                style: AppSettings.getStyleForFont(
                                  option.key,
                                  baseStyle: TextStyle(
                                    fontSize: 18,
                                    color: isSelected
                                        ? sageColor
                                        : text.withOpacity(0.85),
                                  ),
                                ),
                              ),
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

  @override
  Widget build(BuildContext context) {
    final bg = bgColor;
    final surface = surfaceColor;
    final textColor = this.textColor;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: const Text("Pengaturan",
            style: TextStyle(fontWeight: FontWeight.w500)),
        backgroundColor: bg,
        foregroundColor: textColor,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        children: [
          // ── Akun ───────────────────────────────────────────────────
          _sectionTitle("Akun", textColor),
          Builder(builder: (context) {
            final currentUser = user;
            final isGuest = currentUser == null || currentUser.isAnonymous;

            return _buildCard(
              surface: surface,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: isGuest
                      ? () {
                          if (_settings.hapticEnabled) {
                            HapticFeedback.lightImpact();
                          }
                          Navigator.push(
                                  context, buildSlideRoute(const LoginPage()))
                              .then((_) => setState(() {}));
                        }
                      : null,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 16),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: sageColor.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: !isGuest && currentUser.photoURL != null
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: Image.network(
                                    currentUser.photoURL!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Icon(
                                      Icons.person_rounded,
                                      color: sageColor,
                                      size: 24,
                                    ),
                                  ),
                                )
                              : Icon(
                                  isGuest
                                      ? Icons.account_circle_outlined
                                      : Icons.person_rounded,
                                  color: sageColor,
                                  size: 24,
                                ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: isGuest
                              ? Text(
                                  "Si Fulan",
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16.5,
                                    color: textColor,
                                  ),
                                )
                              : Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      currentUser.displayName ?? "Si Fulan",
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 16.5,
                                        color: textColor,
                                      ),
                                    ),
                                    if (currentUser.email != null &&
                                        currentUser.email!.isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        currentUser.email!,
                                        style: TextStyle(
                                          color: textColor.withOpacity(0.4),
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                        ),
                        if (isGuest) ...[
                          const SizedBox(width: 12),
                          FilledButton.tonal(
                            onPressed: () {
                              if (_settings.hapticEnabled) {
                                HapticFeedback.lightImpact();
                              }
                              Navigator.push(context,
                                      buildSlideRoute(const LoginPage()))
                                  .then((_) => setState(() {}));
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: sageColor.withOpacity(0.18),
                              foregroundColor: sageColor,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 12),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                            ),
                            child: const Text(
                              "Login",
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).animate().fadeIn(duration: 350.ms),

          const SizedBox(height: 28),

          // ── Tampilan ────────────────────────────────────────────────
          _sectionTitle("Tampilan", textColor),
          _buildCard(
            surface: surface,
            child: Column(
              children: [
                // Font Size Arab
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: sageColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(Icons.format_size_rounded,
                              color: sageColor, size: 20),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("Ukuran Font Arab",
                                  style: TextStyle(
                                      fontWeight: FontWeight.w500,
                                      color: textColor)),
                              Text(
                                  "Ukuran: ${_settings.arabicFontSize.toInt()}px",
                                  style: TextStyle(
                                      color: textColor.withOpacity(0.4),
                                      fontSize: 12)),
                            ],
                          ),
                        ),
                      ]),
                      Slider(
                        value: _settings.arabicFontSize,
                        min: 20,
                        max: 40,
                        divisions: 4,
                        activeColor: sageColor,
                        inactiveColor: sageColor.withOpacity(0.2),
                        onChanged: (val) async {
                          if (_settings.hapticEnabled) {
                            HapticFeedback.selectionClick();
                          }
                          await _settings.setArabicFontSize(val);
                        },
                      ),
                    ],
                  ),
                ),

                _divider(textColor),

                // Pilihan Jenis Font Arab
                _buildTappableTile(
                  icon: Icons.font_download_rounded,
                  iconColor: sageColor,
                  title: "Jenis Font Arab",
                  subtitle: AppSettings.arabicFontOptions
                      .firstWhere(
                        (f) => f.key == _settings.arabicFontFamily,
                        orElse: () => AppSettings.arabicFontOptions.first,
                      )
                      .name,
                  textColor: textColor,
                  onTap: () => _showFontSelectorModal(context),
                ),

                _divider(textColor),

                // Preview Box
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: bgColor.withOpacity(0.6),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: sageColor.withOpacity(0.15),
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          "بِسْمِ اللَّهِ الرَّحْمَنِ الرَّحِيم",
                          textAlign: TextAlign.center,
                          style: _settings.getArabicStyle(
                            fontSize: _settings.arabicFontSize,
                            color: sageColor,
                            height: 1.6,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: sageColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            "${_settings.arabicFontFamily} • ${_settings.arabicFontSize.toInt()}px",
                            style: TextStyle(
                              color: sageColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ).animate().fadeIn(delay: 50.ms, duration: 350.ms),

          const SizedBox(height: 24),

          // ── Konfigurasi Al-Qur'an ───────────────────────────────────────
          _sectionTitle("Konfigurasi Al-Qur'an", textColor),
          _buildCard(
            surface: surface,
            child: Column(
              children: [
                _buildSwitchTile(
                  icon: Icons.translate_rounded,
                  iconColor: sageColor,
                  title: "Tampilkan Terjemahan",
                  subtitle: "Terjemahan ayat Al-Qur'an bahasa Indonesia",
                  value: _settings.showTranslation,
                  textColor: textColor,
                  onChanged: (val) => _settings.setShowTranslation(val),
                ),
                _divider(textColor),
                _buildSwitchTile(
                  icon: Icons.menu_book_rounded,
                  iconColor: sageColor,
                  title: "Tampilkan Teks Latin (Transliterasi)",
                  subtitle: "Panduan pelafalan ayat dalam tulisan Latin",
                  value: _settings.showLatin,
                  textColor: textColor,
                  onChanged: (val) => _settings.setShowLatin(val),
                ),
                _divider(textColor),
                _buildSwitchTile(
                  icon: Icons.palette_outlined,
                  iconColor: sageColor,
                  title: "Tajwid Berwarna",
                  subtitle: "Pewarnaan hukum bacaan: Qalqalah, Ghunnah, Mad, dll.",
                  value: _settings.showTajwid,
                  textColor: textColor,
                  onChanged: (val) => _settings.setShowTajwid(val),
                ),
                _divider(textColor),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.verified_rounded,
                              color: sageColor, size: 16),
                          const SizedBox(width: 8),
                          Text(
                            "Sumber & Referensi Terjemahan",
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: textColor.withOpacity(0.9),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Item 1: Al-Qur'an
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: bgColor.withOpacity(0.5),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: sageColor.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(Icons.menu_book_rounded,
                                  color: sageColor, size: 17),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Al-Qur'an & Terjemahan",
                                    style: TextStyle(
                                      color: textColor,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    "Kementerian Agama RI (Kemenag RI)",
                                    style: TextStyle(
                                      color: textColor.withOpacity(0.45),
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Item 2: Doa, Sholat & PR 13
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: bgColor.withOpacity(0.5),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: sageColor.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(Icons.import_contacts_rounded,
                                  color: sageColor, size: 17),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Kumpulan Doa, Sholat & PR 13",
                                    style: TextStyle(
                                      color: textColor,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    "Buku himpunan doa fisik",
                                    style: TextStyle(
                                      color: textColor.withOpacity(0.45),
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ).animate().fadeIn(delay: 100.ms, duration: 350.ms),

          const SizedBox(height: 24),

          // ── Data & Riwayat ────────────────────────────────────────
          _sectionTitle("Data & Riwayat", textColor),
          _buildCard(
            surface: surface,
            child: Column(
              children: [
                _buildTappableTile(
                  icon: Icons.download_rounded,
                  iconColor: sageColor,
                  title: "Kelola Unduhan Murottal",
                  subtitle: _downloadCount > 0
                      ? "$_downloadCount Surat terunduh • ${_formatSize(_downloadSizeBytes)}"
                      : "Lihat, putar & hapus audio yang sudah diunduh",
                  textColor: textColor,
                  onTap: () async {
                    if (_settings.hapticEnabled) HapticFeedback.lightImpact();
                    await Navigator.push(
                      context,
                      buildSlideRoute(const DownloadManagementPage()),
                    );
                    _loadDownloadStats();
                  },
                ),
                _divider(textColor),
                _buildTappableTile(
                  icon: Icons.history_rounded,
                  iconColor: sageColor,
                  title: "Bersihkan Riwayat Baca",
                  subtitle: "Hapus data resume bacaan Quran & PR 13",
                  textColor: textColor,
                  onTap: () => _showConfirmDialog(
                    "Bersihkan Riwayat Baca?",
                    "Data bacaan terakhir Al-Qur'an dan PR 13 kamu akan dibersihkan. Akun kamu tetap aman.",
                    _clearHistory,
                  ),
                ),
                if (user != null && !user!.isAnonymous) ...[
                  _divider(textColor),
                  _buildTappableTile(
                    icon: Icons.person_remove_rounded,
                    iconColor: Colors.redAccent,
                    title: "Hapus Akun Pengguna",
                    subtitle: "Hapus permanen akun & seluruh riwayat data",
                    textColor: Colors.redAccent,
                    onTap: _showDeleteAccountDialog,
                  ),
                ],
              ],
            ),
          ).animate().fadeIn(delay: 200.ms, duration: 350.ms),

          const SizedBox(height: 24),

          // ── Pengingat Sholat ─────────────────────────────────────────
          _sectionTitle("Pengingat Sholat", textColor),
          _buildCard(
            surface: surface,
            child: _buildTappableTile(
              icon: Icons.notifications_active_rounded,
              iconColor: sageColor,
              title: "Pengingat Waktu Sholat",
              subtitle: _prayerNotifService.notificationsEnabled
                  ? "Aktif • ${_prayerNotifService.reminderMinutesBefore == 0 ? 'Saat Adzan' : '${_prayerNotifService.reminderMinutesBefore} mnt sebelum'}"
                  : "Notifikasi dinonaktifkan",
              textColor: textColor,
              onTap: () => _showNotificationSettingsBottomSheet(context),
            ),
          ).animate().fadeIn(delay: 220.ms, duration: 350.ms),

          const SizedBox(height: 24),


          // ── Tampilan Tema ────────────────────────────────────────────
          _sectionTitle("Tema", textColor),
          _buildCard(
            surface: surface,
            child: Column(
              children: [
                _buildTappableTile(
                  icon: Icons.palette_outlined,
                  iconColor: sageColor,
                  title: "Warna Tema (Color)",
                  subtitle: _settings.activeColorName,
                  textColor: textColor,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Builder(builder: (context) {
                        final triad = AppSettings.getTriadColors(
                          _settings.themeColorKey,
                          customCol: _settings.customColorValue,
                          sysCol: _settings.systemAccentColor,
                        );
                        return SizedBox(
                          height: 20,
                          width: 48,
                          child: Stack(
                            children: [
                              Positioned(
                                left: 0,
                                child: Container(
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    color: triad[0],
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 14,
                                child: Container(
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    color: triad[1].withOpacity(0.85),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 28,
                                child: Container(
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    color: triad[2].withOpacity(0.85),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(width: 10),
                      Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 14,
                        color: textColor.withOpacity(0.2),
                      ),
                    ],
                  ),
                  onTap: () {
                    if (_settings.hapticEnabled) HapticFeedback.lightImpact();
                    Navigator.of(context).push(
                      PageRouteBuilder(
                        pageBuilder: (_, __, ___) => const ThemeColorPage(),
                        transitionsBuilder: (_, anim, __, child) =>
                            FadeTransition(opacity: anim, child: child),
                      ),
                    );
                  },
                ),
                _divider(textColor),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.brightness_4_outlined,
                              color: sageColor, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              "Mode Tampilan",
                              style: TextStyle(
                                color: textColor,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _buildThemeChip(
                              label: "Terang",
                              icon: Icons.wb_sunny_rounded,
                              isSelected: _settings.themeMode == ThemeMode.light,
                              onTap: () => _settings.setThemeMode(ThemeMode.light),
                              textColor: textColor,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildThemeChip(
                              label: "Gelap",
                              icon: Icons.dark_mode_rounded,
                              isSelected: _settings.themeMode == ThemeMode.dark,
                              onTap: () => _settings.setThemeMode(ThemeMode.dark),
                              textColor: textColor,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ).animate().fadeIn(delay: 240.ms, duration: 350.ms),

          const SizedBox(height: 24),

          // ── Tentang ────────────────────────────────────────────────
          _sectionTitle("Tentang", textColor),
          _buildCard(
            surface: surface,
            child: Column(
              children: [
                _buildTappableTile(
                  icon: Icons.info_outline_rounded,
                  iconColor: sageColor,
                  title: "Tentang Aplikasi",
                  subtitle: "Versi 1.2.0",
                  textColor: textColor,
                  onTap: _showTentangKita,
                ),
                _divider(textColor),
                _buildTappableTile(
                  icon: Icons.help_outline_rounded,
                  iconColor: sageColor,
                  title: "Tanya Jawab & Bantuan",
                  subtitle: "Informasi penggunaan & FAQ aplikasi",
                  textColor: textColor,
                  onTap: () => _showFaqBottomSheet(context),
                ),
                _divider(textColor),
                _buildTappableTile(
                  icon: Icons.chat_bubble_outline_rounded,
                  iconColor: sageColor,
                  title: "Kirim Saran & Masukan",
                  subtitle: "Beri tahu kami ide atau kendala Anda",
                  textColor: textColor,
                  onTap: () {
                    final currentUser = FirebaseAuth.instance.currentUser;
                    if (currentUser != null && !currentUser.isAnonymous) {
                      _showFeedbackDialog(
                          context, sageColor, surfaceColor, currentUser.email ?? '');
                    } else {
                      _showGuestFeedbackDialog(context, sageColor, surfaceColor);
                    }
                  },
                ),
                _divider(textColor),
                _buildTappableTile(
                  icon: Icons.privacy_tip_outlined,
                  iconColor: sageColor,
                  title: "Kebijakan Privasi",
                  subtitle: "Keamanan data & privasi Anda",
                  textColor: textColor,
                  onTap: () => _showPrivacyPolicyBottomSheet(context),
                ),
                _divider(textColor),
                _buildTappableTile(
                  icon: Icons.star_border_rounded,
                  iconColor: sageColor,
                  title: "Beri Rating",
                  subtitle: "Bantu kami berkembang",
                  textColor: textColor,
                  onTap: () async {
                    if (_settings.hapticEnabled) HapticFeedback.lightImpact();
                    final url = Uri.parse(
                        'https://apkpure.com/reviews/com.kita462.quran');
                    if (!await launchUrl(url)) {
                      debugPrint('Gagal membuka link rating');
                    }
                  },
                ),
                _divider(textColor),
                _buildTappableTile(
                  icon: Icons.share_rounded,
                  iconColor: sageColor,
                  title: "Bagikan Aplikasi",
                  subtitle: "Ajak temanmu",
                  textColor: textColor,
                  onTap: () async {
                    if (_settings.hapticEnabled) HapticFeedback.lightImpact();
                    final url =
                        Uri.parse('https://apkpure.com/p/com.kita462.quran');
                    if (!await launchUrl(url)) {
                      debugPrint('Gagal membuka link bagikan');
                    }
                  },
                ),
              ],
            ),
          ).animate().fadeIn(delay: 250.ms, duration: 350.ms),

          const SizedBox(height: 24),

          // ── Dukungan ───────────────────────────────────────────────
          _sectionTitle("Dukungan", textColor),
          _buildCard(
            surface: surface,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: sageColor.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.volunteer_activism_rounded,
                        color: sageColor),
                  ),
                  Text(
                    "Dukung Operasional Kita",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Biar karya ini jalan terus tanpa iklan, yuk dukung operasional & kopi dev via Saweria! Terima kasih, Alhamdulillahijazakumullahukhoiro",
                    style: TextStyle(
                      color: textColor.withOpacity(0.7),
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () async {
                      if (_settings.hapticEnabled) HapticFeedback.lightImpact();
                      final url = Uri.parse('https://saweria.co/Kita462');
                      if (!await launchUrl(url)) {
                        debugPrint('Could not launch $url');
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: sageColor,
                      foregroundColor: bg,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      "Dukung via Saweria",
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                  ),
                ],
              ),
            ),
          ).animate().fadeIn(delay: 280.ms, duration: 350.ms),

          const SizedBox(height: 24),

          // ── Aksi Akun ─────────────────────────────────────────────
          if (user != null && !user!.isAnonymous) ...[
            _buildCard(
              surface: surface,
              child: _buildTappableTile(
                icon: Icons.logout_rounded,
                iconColor: Colors.redAccent,
                title: "Keluar",
                subtitle: "Logout dari akun Google",
                textColor: Colors.redAccent,
                onTap: () => _showConfirmDialog(
                  "Keluar?",
                  "Kamu akan logout dari akun ini.",
                  _logout,
                  confirmColor: Colors.redAccent,
                ),
              ),
            ).animate().fadeIn(delay: 300.ms, duration: 350.ms),
            const SizedBox(height: 24),
          ],

          const SizedBox(height: 40),
        ],
      ),
    );
  }

  // ─── Helpers ────────────────────────────────────────────────────────────────

  Widget _sectionTitle(String title, Color textColor) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: _settings.isDarkMode
              ? textColor.withOpacity(0.5)
              : const Color(0xFF63685F),
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildCard({required Color surface, required Widget child}) {
    final isDark = _settings.isDarkMode;
    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color:
              isDark ? Colors.white.withOpacity(0.06) : const Color(0xFFE8E7E0),
          width: 1,
        ),
        boxShadow: [
          if (!isDark)
            const BoxShadow(
              color: Color(0x0A000000),
              blurRadius: 10,
              offset: Offset(0, 2),
            ),
        ],
      ),
      child: child,
    );
  }

  Widget _divider(Color textColor) => Divider(
        color: textColor.withOpacity(0.07),
        height: 1,
        indent: 68,
        endIndent: 16,
      );

  Widget _buildSwitchTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool value,
    required Color textColor,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontWeight: FontWeight.w500, color: textColor)),
                Text(subtitle,
                    style: TextStyle(
                        color: textColor.withOpacity(0.4), fontSize: 12)),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeColor: sageColor,
          ),
        ],
      ),
    );
  }

  Widget _buildTappableTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required Color textColor,
    required VoidCallback onTap,
    Widget? trailing,
  }) {
    return InkWell(
      onTap: () {
        if (_settings.hapticEnabled) HapticFeedback.lightImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontWeight: FontWeight.w500, color: textColor)),
                  Text(subtitle,
                      style: TextStyle(
                          color: textColor.withOpacity(0.4), fontSize: 12)),
                ],
              ),
            ),
            trailing ??
                Icon(Icons.arrow_forward_ios_rounded,
                    size: 14, color: textColor.withOpacity(0.2)),
          ],
        ),
      ),
    );
  }

  Widget _buildThemeChip({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
    required Color textColor,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (_settings.hapticEnabled) HapticFeedback.lightImpact();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? sageColor.withOpacity(0.2)
                : surfaceColor.withOpacity(0.5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color:
                  isSelected ? sageColor.withOpacity(0.6) : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 20,
                color: isSelected ? sageColor : textColor.withOpacity(0.5),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? sageColor : textColor.withOpacity(0.6),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  final List<Map<String, String>> _faqs = const [
    {
      'q': 'Apakah data dan akun saya aman?',
      'a':
          'Ya, data pribadi, riwayat bacaan, dan pengaturan Anda disimpan secara aman di penyimpanan lokal (LocalStorage) perangkat Anda serta sinkronisasi cloud terenkripsi via Firebase.',
    },
    {
      'q': 'Bagaimana cara mendownload murottal offline?',
      'a':
          'Buka halaman Murottal, lalu tekan ikon unduh di samping surat yang diinginkan saat sudah login. Setelah terunduh, surat bisa diputar tanpa koneksi internet.',
    },
    {
      'q': 'Apakah aplikasi Kita 46.2 ini gratis?',
      'a':
          'Ya, Kita 46.2 100% gratis dan tanpa iklan komersial. Anda juga dapat mendukung operasional pengembang melalui menu Dukungan.',
    },
    {
      'q': 'Bagaimana cara menyampaikan saran atau kritik?',
      'a':
          'Anda dapat menggunakan tombol Saran di halaman Beranda atau langsung menghubungi email pengembang di kennanelyasa@gmail.com.',
    },
  ];

  void _showNotificationSettingsBottomSheet(BuildContext context) {
    if (_settings.hapticEnabled) HapticFeedback.lightImpact();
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
                      color: textColor.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        "Pengingat Waktu Sholat",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded,
                          color: textColor.withOpacity(0.4), size: 22),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Banner info
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: isMasterEnabled
                        ? sageColor.withOpacity(0.12)
                        : Colors.orangeAccent.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isMasterEnabled
                          ? sageColor.withOpacity(0.25)
                          : Colors.orangeAccent.withOpacity(0.25),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isMasterEnabled
                            ? Icons.notifications_active_outlined
                            : Icons.notifications_off_outlined,
                        color:
                            isMasterEnabled ? sageColor : Colors.orangeAccent,
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          isMasterEnabled
                              ? "Pengingat sholat akan muncul sebelum adzan sesuai preferensi kamu."
                              : "Pengingat dinonaktifkan. Aktifkan sakelar di bawah untuk menerima jadwal.",
                          style: TextStyle(
                            color: isMasterEnabled
                                ? sageColor
                                : Colors.orangeAccent,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Master switch row
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: bgColor.withOpacity(0.6),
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
                                color: textColor.withOpacity(0.45),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: isMasterEnabled,
                        activeColor: sageColor,
                        onChanged: (val) {
                          if (_settings.hapticEnabled) {
                            HapticFeedback.lightImpact();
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
                      color: textColor.withOpacity(0.8),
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
                                HapticFeedback.selectionClick();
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
                                    : bgColor.withOpacity(0.6),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected
                                      ? sageColor
                                      : textColor.withOpacity(0.1),
                                ),
                              ),
                              child: Text(
                                label,
                                style: TextStyle(
                                  color: isSelected
                                      ? (_settings.isDarkMode
                                          ? Colors.black
                                          : Colors.white)
                                      : textColor.withOpacity(0.8),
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
                      color: textColor.withOpacity(0.8),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    decoration: BoxDecoration(
                      color: bgColor.withOpacity(0.6),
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
                                  color: textColor.withOpacity(0.06),
                                  height: 1),
                            Row(
                              children: [
                                Text(
                                  sholat,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: textColor.withOpacity(0.85),
                                  ),
                                ),
                                const Spacer(),
                                Transform.scale(
                                  scale: 0.8,
                                  child: Switch.adaptive(
                                    value: isEnabled,
                                    activeColor: sageColor,
                                    onChanged: (val) {
                                      if (_settings.hapticEnabled) {
                                        HapticFeedback.lightImpact();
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
    if (_settings.hapticEnabled) HapticFeedback.lightImpact();
    int? localExpandedIdx;

    showModalBottomSheet(
      context: context,
      backgroundColor: surfaceColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.85,
            ),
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
                      color: textColor.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        "Tanya Jawab & Bantuan",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded,
                          color: textColor.withOpacity(0.4), size: 22),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  "Informasi seputar penggunaan aplikasi Kita 46.2",
                  style: TextStyle(
                    color: textColor.withOpacity(0.45),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        ..._faqs.asMap().entries.map((entry) {
                          final idx = entry.key;
                          final item = entry.value;
                          final isExpanded = localExpandedIdx == idx;

                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              color: bgColor.withOpacity(0.6),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isExpanded
                                    ? sageColor.withOpacity(0.4)
                                    : textColor.withOpacity(0.06),
                              ),
                            ),
                            child: Theme(
                              data: Theme.of(context)
                                  .copyWith(dividerColor: Colors.transparent),
                              child: ExpansionTile(
                                tilePadding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 2),
                                childrenPadding:
                                    const EdgeInsets.fromLTRB(14, 0, 14, 14),
                                initiallyExpanded: isExpanded,
                                onExpansionChanged: (expanded) {
                                  if (_settings.hapticEnabled) {
                                    HapticFeedback.selectionClick();
                                  }
                                  setModalState(() {
                                    localExpandedIdx = expanded ? idx : null;
                                  });
                                },
                                leading: Icon(
                                  Icons.quiz_outlined,
                                  size: 18,
                                  color: isExpanded
                                      ? sageColor
                                      : textColor.withOpacity(0.4),
                                ),
                                title: Text(
                                  item['q']!,
                                  style: TextStyle(
                                    color: isExpanded
                                        ? sageColor
                                        : textColor.withOpacity(0.9),
                                    fontSize: 13,
                                    fontWeight: isExpanded
                                        ? FontWeight.bold
                                        : FontWeight.w500,
                                  ),
                                ),
                                trailing: Icon(
                                  isExpanded
                                      ? Icons.keyboard_arrow_up_rounded
                                      : Icons.keyboard_arrow_down_rounded,
                                  color: isExpanded
                                      ? sageColor
                                      : textColor.withOpacity(0.4),
                                  size: 20,
                                ),
                                children: [
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: surfaceColor,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      item['a']!,
                                      style: TextStyle(
                                        color: textColor.withOpacity(0.8),
                                        fontSize: 12,
                                        height: 1.45,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                        const SizedBox(height: 6),
                        // Outlined email button
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              if (_settings.hapticEnabled) {
                                HapticFeedback.lightImpact();
                              }
                              final Uri emailUri = Uri(
                                scheme: 'mailto',
                                path: 'kennanelyasa@gmail.com',
                                queryParameters: {
                                  'subject': 'Tanya / Bantuan - Kita 46.2'
                                },
                              );
                              if (!await launchUrl(emailUri)) {
                                debugPrint('Gagal membuka email');
                              }
                            },
                            icon: Icon(Icons.mail_outline_rounded,
                                size: 16, color: sageColor),
                            label: Text(
                              "Hubungi: kennanelyasa@gmail.com",
                              style: TextStyle(
                                  color: sageColor,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600),
                            ),
                            style: OutlinedButton.styleFrom(
                              side:
                                  BorderSide(color: sageColor.withOpacity(0.4)),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                              padding: const EdgeInsets.symmetric(vertical: 11),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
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
                      "Tutup",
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

  void _showPrivacyPolicyBottomSheet(BuildContext context) {
    if (_settings.hapticEnabled) HapticFeedback.lightImpact();

    const List<Map<String, dynamic>> privacySections = [
      {
        'num': '1',
        'title': 'Pendahuluan',
        'body':
            'Kita 46.2 menghormati privasi Anda dan berkomitmen untuk melindunginya. Kebijakan ini menjelaskan bagaimana data Anda dikelola saat menggunakan aplikasi.',
      },
      {
        'num': '2',
        'title': 'Informasi yang Kami Kumpulkan',
        'body':
            'Kami tidak membagikan data pribadi (seperti nama, email, nomor telepon) ke pihak ketiga mana pun. Data preferensi dan catatan ibadah Anda tersimpan di perangkat lokal (LocalStorage) & Cloud Firebase terenkripsi.',
      },
      {
        'num': '3',
        'title': 'Akses & Privasi Lokasi (Jadwal Sholat)',
        'body':
            'Aplikasi Kita 46.2 dapat meminta izin lokasi perangkat (GPS / Jaringan) secara opsional untuk menghitung jadwal sholat dan arah kiblat yang presisi sesuai koordinat Anda secara lokal. Data lokasi tidak pernah dikirim, disimpan di server pihak ketiga, atau diperjualbelikan.',
      },
      {
        'num': '4',
        'title': 'Penyimpanan Data',
        'body':
            'Semua preferensi aplikasi, bookmark Al-Qur\'an, riwayat doa PR 13, dan berkas unduhan murottal tersimpan aman di perangkat Anda.',
      },
      {
        'num': '5',
        'title': 'Keamanan Data & Tanpa Iklan',
        'body':
            'Aplikasi ini 100% bebas iklan komersial dan tidak menyisipkan pelacak data pihak ketiga yang mengganggu privasi.',
      },
      {
        'num': '6',
        'title': 'Kontak & Bantuan Privasi',
        'body':
            'Jika Anda memiliki pertanyaan mengenai kebijakan privasi kami, silakan hubungi kami melalui email:',
        'hasEmail': true,
      },
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: surfaceColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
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
                    color: textColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      "Kebijakan Privasi",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded,
                        color: textColor.withOpacity(0.4), size: 22),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                "Keamanan data, privasi & perlindungan informasi",
                style: TextStyle(
                  color: textColor.withOpacity(0.45),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 14),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      ...privacySections.map((sec) {
                        final hasEmail = sec['hasEmail'] == true;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: bgColor.withOpacity(0.6),
                            borderRadius: BorderRadius.circular(16),
                            border:
                                Border.all(color: textColor.withOpacity(0.06)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 24,
                                height: 24,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: sageColor.withOpacity(0.2),
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  sec['num']!,
                                  style: TextStyle(
                                    color: sageColor,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      sec['title']!,
                                      style: TextStyle(
                                        color: textColor,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      sec['body']!,
                                      style: TextStyle(
                                        color: textColor.withOpacity(0.7),
                                        fontSize: 12,
                                        height: 1.45,
                                      ),
                                    ),
                                    if (hasEmail) ...[
                                      const SizedBox(height: 8),
                                      InkWell(
                                        onTap: () async {
                                          final Uri emailUri = Uri(
                                            scheme: 'mailto',
                                            path: 'kennanelyasa@gmail.com',
                                            queryParameters: {
                                              'subject':
                                                  'Pertanyaan Privasi - Kita 46.2'
                                            },
                                          );
                                          await launchUrl(emailUri);
                                        },
                                        child: Text(
                                          "kennanelyasa@gmail.com",
                                          style: TextStyle(
                                            color: sageColor,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            decoration:
                                                TextDecoration.underline,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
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
                    "Tutup",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ── Feedback / Saran Dialogs ─────────────────────────────────────────────

  Future<void> _submitFeedback(BuildContext sheetContext, String message) async {
    if (message.trim().isEmpty) {
      showTopNotification(context, 'Tulis saranmu dulu ya!', bgColor: Colors.orangeAccent);
      return;
    }
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null || currentUser.isAnonymous) {
      showTopNotification(context, 'Kamu perlu login untuk mengirim saran', bgColor: Colors.orangeAccent);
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
        showTopNotification(context, 'Gagal mengirim saran: $e', bgColor: Colors.redAccent);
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
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: textColor)),
            Text("Email: $email",
                style: TextStyle(color: sage, fontSize: 12)),
            const SizedBox(height: 16),
            TextField(
                controller: controller,
                maxLines: 4,
                style: TextStyle(color: textColor, fontSize: 14),
                decoration: InputDecoration(
                    hintText: "Tulis saranmu untuk Kita 46.2...",
                    hintStyle: TextStyle(color: textColor.withOpacity(0.4), fontSize: 13),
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
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: textColor)),
            const SizedBox(height: 8),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                      "Kamu perlu login untuk mengirim saran",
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
                    hintStyle: TextStyle(color: textColor.withOpacity(0.4), fontSize: 13),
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
                  Navigator.push(context, buildSlideRoute(const LoginPage()));
                },
                style: FilledButton.styleFrom(
                  backgroundColor: sage,
                  foregroundColor: onSageColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  "Login untuk Kirim Saran",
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
