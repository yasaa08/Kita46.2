import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'app_settings.dart';

class _PrivacySection {
  final String number;
  final String title;
  final String body;
  final bool hasEmail;

  const _PrivacySection({
    required this.number,
    required this.title,
    required this.body,
    this.hasEmail = false,
  });
}

class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  static const List<_PrivacySection> _sections = [
    _PrivacySection(
      number: "1",
      title: "Pendahuluan",
      body: "Kita46.2 menghormati privasi Anda dan berkomitmen untuk melindunginya. Kebijakan Privasi ini menjelaskan bagaimana kami mengumpulkan, menggunakan, dan menjaga informasi Anda saat menggunakan aplikasi mobile kami.",
    ),
    _PrivacySection(
      number: "2",
      title: "Informasi yang Kami Kumpulkan",
      body: "Kami tidak mengumpulkan data pribadi (seperti nama, email, nomor telepon) ke server eksternal kami. Data yang Anda masukkan (seperti nama profil, riwayat ibadah, dan pengaturan) disimpan secara lokal di perangkat Anda (LocalStorage).",
    ),
    _PrivacySection(
      number: "3",
      title: "Akses & Privasi Lokasi (Jadwal Sholat)",
      body: "Aplikasi Kita46.2 meminta akses izin lokasi perangkat (GPS / Jaringan) secara opsional hanya untuk mendeteksi posisi geografis Anda guna menghitung jadwal sholat dan arah kiblat yang akurat secara langsung di perangkat Anda. Data koordinat maupun nama kota Anda tidak pernah diunggah, disimpan di server eksternal, ataupun dibagikan kepada pihak ketiga mana pun. Anda tetap dapat memilih kota secara manual tanpa harus mengaktifkan izin lokasi.",
    ),
    _PrivacySection(
      number: "4",
      title: "Penyimpanan Data",
      body: "Semua data preferensi pengguna, catatan ibadah harian, riwayat zakat, dan penanda Al-Qur'an disimpan di memori internal perangkat Anda. Jika Anda menghapus aplikasi atau membersihkan data (Clear Data), informasi tersebut akan hilang dan tidak dapat dipulihkan oleh kami karena kami tidak memiliki salinan di server cloud.",
    ),
    _PrivacySection(
      number: "5",
      title: "Keamanan",
      body: "Kami berupaya menjaga keamanan aplikasi. Namun, harap diingat bahwa tidak ada metode transmisi melalui internet atau metode penyimpanan elektronik yang 100% aman. Kami menyarankan Anda untuk menjaga keamanan perangkat Anda.",
    ),
    _PrivacySection(
      number: "6",
      title: "Perubahan Kebijakan",
      body: "Kami dapat memperbarui Kebijakan Privasi ini dari waktu ke waktu. Perubahan akan diberitahukan melalui pembaruan aplikasi. Kami menyarankan Anda untuk meninjau halaman ini secara berkala.",
    ),
    _PrivacySection(
      number: "7",
      title: "Hubungi Kami",
      body: "Jika Anda memiliki pertanyaan atau saran mengenai Kebijakan Privasi kami, jangan ragu untuk menghubungi kami melalui email di: kennanelyasa@gmail.com",
      hasEmail: true,
    ),
  ];

  void _launchEmail() async {
    final Uri emailLaunchUri = Uri(
      scheme: 'mailto',
      path: 'kennanelyasa@gmail.com',
    );
    if (await canLaunchUrl(emailLaunchUri)) {
      await launchUrl(emailLaunchUri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings();
    final sageColor = settings.sageColor;
    final surfaceColor = settings.surfaceColor;
    final bgColor = settings.bgColor;
    final textColor = settings.textColor;
    final onSageColor = settings.isDarkMode ? const Color(0xFF1A1C19) : Colors.white;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: surfaceColor,
        iconTheme: IconThemeData(color: textColor),
        title: Text('Kebijakan Privasi', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _sections.length,
        itemBuilder: (context, index) {
          final section = _sections[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: sageColor,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        section.number,
                        style: TextStyle(color: onSageColor, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        section.title,
                        style: TextStyle(color: sageColor, fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.only(left: 40),
                  child: section.hasEmail
                      ? RichText(
                          text: TextSpan(
                            style: TextStyle(color: textColor.withOpacity(0.75), height: 1.5, fontSize: 14),
                            children: [
                              const TextSpan(text: "Jika Anda memiliki pertanyaan atau saran mengenai Kebijakan Privasi kami, jangan ragu untuk menghubungi kami melalui email di: "),
                              TextSpan(
                                text: "kennanelyasa@gmail.com",
                                style: TextStyle(color: sageColor, decoration: TextDecoration.underline),
                                recognizer: TapGestureRecognizer()..onTap = _launchEmail,
                              ),
                            ],
                          ),
                        )
                      : Text(
                          section.body,
                          style: TextStyle(color: textColor.withOpacity(0.75), height: 1.5, fontSize: 14),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
