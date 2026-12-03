import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_settings.dart';
import 'login_page.dart';
import 'main.dart';
import 'services/haptic_service.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  static const String hasSeenOnboardingKey = 'has_seen_onboarding';

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;

  static const Color _bgDark = Color(0xFF141613);
  static const Color _cardDark = Color(0xFF1F221D);
  static const Color _borderDark = Color(0xFF2D312A);
  static const Color _sageAccent = Color(0xFF8FA38A);
  static const Color _textPrimaryDark = Color(0xFFF4F6F4);
  static const Color _textMutedDark = Color(0xFF9EA59B);

  static const List<_OnboardingSlideData> _slides = [
    _OnboardingSlideData(
      title: 'Ibadah tenang dalam satu tempat',
      subtitle:
          'Al-Qur\'an, himpunan doa, dzikir harian, dan catatan kajian dalam tampilan yang bersih dan fokus.',
    ),
    _OnboardingSlideData(
      title: 'Baca Al-Qur\'an lebih nyaman',
      subtitle:
          'Tersedia Mode Biasa dan Mode Mushaf dengan pewarnaan tajwid, terjemahan, serta audio murottal.',
    ),
    _OnboardingSlideData(
      title: 'Tanpa iklan, selamanya',
      subtitle:
          'Tidak ada spanduk, pop-up, atau pelacakan yang mengganggu kekhusyukan membaca dan berdzikir.',
    ),
    _OnboardingSlideData(
      title: 'Tersimpan aman di perangkat',
      subtitle:
          'Riwayat bacaan, tasbih harian, dan catatan pribadimu tersinkron rapi dan siap dilanjutkan kapan saja.',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _completeOnboarding() async {
    AppHaptics.light();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(OnboardingPage.hasSeenOnboardingKey, true);

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      buildFadeRoute(const LoginPage()),
    );
  }

  void _onNextPressed() {
    if (_currentIndex < _slides.length - 1) {
      AppHaptics.selection();
      if (_pageController.hasClients &&
          _pageController.position.hasContentDimensions) {
        _pageController.animateToPage(
          _currentIndex + 1,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      }
    } else {
      _completeOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings();
    final isDark = settings.isDarkMode;
    final bg = isDark ? _bgDark : const Color(0xFFF7F5EF);
    final cardBg = isDark ? _cardDark : Colors.white;
    final cardBorder = isDark ? _borderDark : const Color(0xFFE5E2D9);
    final textPrimary = isDark ? _textPrimaryDark : const Color(0xFF1A1C19);
    final textMuted = isDark ? _textMutedDark : const Color(0xFF646A61);

    final isLastSlide = _currentIndex == _slides.length - 1;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          children: [
            // Baris atas: tombol "Lewati" untuk slide 1–3
            SizedBox(
              height: 48,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (!isLastSlide)
                      TextButton(
                        onPressed: _completeOnboarding,
                        style: TextButton.styleFrom(
                          foregroundColor: textMuted,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        child: const Text(
                          'Lewati',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // Area Slide Utama
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                physics: const ClampingScrollPhysics(),
                itemCount: _slides.length,
                onPageChanged: (index) {
                  AppHaptics.selection();
                  setState(() => _currentIndex = index);
                },
                itemBuilder: (context, index) {
                  final slide = _slides[index];
                  return LayoutBuilder(
                    builder: (context, constraints) {
                      return SingleChildScrollView(
                        physics: const ClampingScrollPhysics(),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: constraints.maxHeight,
                          ),
                          child: Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 24),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Elemen Visual Fokus Tunggal (Bersih & Datar)
                                _buildSlideVisual(
                                  index: index,
                                  cardBg: cardBg,
                                  cardBorder: cardBorder,
                                  textPrimary: textPrimary,
                                  textMuted: textMuted,
                                ),
                                const SizedBox(height: 36),

                                // Judul & Subjudul Editorial
                                Text(
                                  slide.title,
                                  textAlign: TextAlign.left,
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.4,
                                    height: 1.25,
                                    color: textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  slide.subtitle,
                                  textAlign: TextAlign.left,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w400,
                                    height: 1.55,
                                    color: textMuted,
                                  ),
                                ),
                                const SizedBox(height: 24),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),

            // Footer: Indikator 4 Titik/Pil di Kiri + Tombol Lanjut/Mulai di Kanan
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              child: Row(
                children: [
                  Row(
                    children: List.generate(_slides.length, (dotIdx) {
                      final active = dotIdx == _currentIndex;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        margin: const EdgeInsets.only(right: 6),
                        width: active ? 24 : 7,
                        height: 6,
                        decoration: BoxDecoration(
                          color: active
                              ? _sageAccent
                              : textMuted.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      );
                    }),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: _onNextPressed,
                    style: FilledButton.styleFrom(
                      backgroundColor: _sageAccent,
                      foregroundColor: const Color(0xFF141613),
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 26,
                        vertical: 13,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: Text(
                      isLastSlide ? 'Mulai' : 'Lanjut',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSlideVisual({
    required int index,
    required Color cardBg,
    required Color cardBorder,
    required Color textPrimary,
    required Color textMuted,
  }) {
    switch (index) {
      case 0:
        return _buildSlide1Logo();
      case 1:
        return _buildSlide2TajwidCard(
          cardBg: cardBg,
          cardBorder: cardBorder,
          textPrimary: textPrimary,
          textMuted: textMuted,
        );
      case 2:
        return _buildSlide3ZeroAdsCard(
          cardBg: cardBg,
          cardBorder: cardBorder,
          textMuted: textMuted,
        );
      default:
        return _buildSlide4NotesCard(
          cardBg: cardBg,
          cardBorder: cardBorder,
          textPrimary: textPrimary,
          textMuted: textMuted,
        );
    }
  }

  // ─── SLIDE 1: HANYA LOGO SAKA TEGAS DENGAN RUANG KOSONG LEGA ────────────────

  Widget _buildSlide1Logo() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Image.asset(
            'assets/images/kita462logo.png',
            width: 100,
            height: 100,
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
  }

  // ─── SLIDE 2: SATU KARTU DATAR PRATINJAU AYAT TAJWID WARNA ──────────────────

  Widget _buildSlide2TajwidCard({
    required Color cardBg,
    required Color cardBorder,
    required Color textPrimary,
    required Color textMuted,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Directionality(
            textDirection: TextDirection.rtl,
            child: RichText(
              textAlign: TextAlign.right,
              text: TextSpan(
                style: TextStyle(
                  fontFamily: 'LPMQ',
                  fontSize: 27,
                  height: 1.85,
                  color: textPrimary,
                ),
                children: const [
                  TextSpan(text: 'فَإِ'),
                  TextSpan(
                    text: 'نَّ',
                    style: TextStyle(color: Color(0xFF2ECC71)),
                  ),
                  TextSpan(text: ' مَعَ الْعُسْرِ يُسْ'),
                  TextSpan(
                    text: 'رًا',
                    style: TextStyle(color: Color(0xFFD1B085)),
                  ),
                  TextSpan(text: '  •  وَلَسَوْفَ يُعْطِيْكَ رَ'),
                  TextSpan(
                    text: 'بُّ',
                    style: TextStyle(color: Color(0xFF87A7BE)),
                  ),
                  TextSpan(text: 'كَ فَتَرْضَ'),
                  TextSpan(
                    text: 'ىٰ',
                    style: TextStyle(color: Color(0xFFC48682)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Divider(height: 1, thickness: 1, color: cardBorder),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _tajwidLegendItem('Ghunnah', const Color(0xFF2ECC71), textMuted),
              _tajwidLegendItem('Mad', const Color(0xFFC48682), textMuted),
              _tajwidLegendItem('Qalqalah', const Color(0xFF87A7BE), textMuted),
              _tajwidLegendItem('Ikhfa\'', const Color(0xFFD1B085), textMuted),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tajwidLegendItem(String label, Color dotColor, Color textColor) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: textColor,
          ),
        ),
      ],
    );
  }

  // ─── SLIDE 3: TIPOGRAFI EDITORIAL TEGAS "0%" (TANPA IKON) ───────────────────

  Widget _buildSlide3ZeroAdsCard({
    required Color cardBg,
    required Color cardBorder,
    required Color textMuted,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '0%',
            style: TextStyle(
              fontSize: 76,
              fontWeight: FontWeight.w700,
              letterSpacing: -2,
              height: 1.0,
              color: _sageAccent,
            ),
          ),
          const SizedBox(height: 18),
          Divider(height: 1, thickness: 1, color: cardBorder),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _strikethroughLabel('Spanduk & Pop-up', textMuted),
              Text('·', style: TextStyle(color: textMuted, fontSize: 13)),
              _strikethroughLabel('Iklan Video Mengganggu', textMuted),
              Text('·', style: TextStyle(color: textMuted, fontSize: 13)),
              _strikethroughLabel('Pelacakan Data', textMuted),
            ],
          ),
        ],
      ),
    );
  }

  Widget _strikethroughLabel(String text, Color mutedColor) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
        color: mutedColor.withValues(alpha: 0.7),
        decoration: TextDecoration.lineThrough,
        decorationColor: mutedColor.withValues(alpha: 0.7),
      ),
    );
  }

  // ─── SLIDE 4: SATU KARTU CATATAN ALA APPLE NOTES + CHECKMARK CUSTOMPAINTER ──

  Widget _buildSlide4NotesCard({
    required Color cardBg,
    required Color cardBorder,
    required Color textPrimary,
    required Color textMuted,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Catatan Kajian Pagi',
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 20,
                height: 20,
                decoration: const BoxDecoration(
                  color: _sageAccent,
                  shape: BoxShape.circle,
                ),
                child: const CustomPaint(
                  painter: _CleanCheckmarkPainter(color: Color(0xFF141613)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Dzikir pagi & PR 13',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: textMuted,
                    decoration: TextDecoration.lineThrough,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              color: textPrimary.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(10),
              border: const Border(
                left: BorderSide(color: _sageAccent, width: 3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'QS. Al-Insyirah: 5',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: _sageAccent,
                  ),
                ),
                const SizedBox(height: 6),
                Directionality(
                  textDirection: TextDirection.rtl,
                  child: Text(
                    'فَإِنَّ مَعَ الْعُسْرِ يُسْرًا',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontFamily: 'LPMQ',
                      fontSize: 19,
                      height: 1.6,
                      color: textPrimary,
                    ),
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

class _OnboardingSlideData {
  final String title;
  final String subtitle;

  const _OnboardingSlideData({
    required this.title,
    required this.subtitle,
  });
}

class _CleanCheckmarkPainter extends CustomPainter {
  final Color color;

  const _CleanCheckmarkPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(size.width * 0.27, size.height * 0.52)
      ..lineTo(size.width * 0.44, size.height * 0.68)
      ..lineTo(size.width * 0.74, size.height * 0.34);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CleanCheckmarkPainter oldDelegate) =>
      oldDelegate.color != color;
}
