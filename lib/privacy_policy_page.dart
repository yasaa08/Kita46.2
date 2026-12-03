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
      body: "Saka menghormati privasi Anda. Kebijakan ini menjelaskan secara ringkas bagaimana izin perangkat dan data ibadah Anda dikelola saat menggunakan aplikasi Saka.",
    ),
    _PrivacySection(
      number: "2",
      title: "Izin Lokasi",
      body: "Izin lokasi bersifat opsional dan digunakan semata-mata untuk menghitung jadwal sholat dan arah kiblat sesuai kota atau koordinat Anda. Saka tidak melakukan pelacakan lokasi di latar belakang untuk iklan dan tidak membagikan lokasi Anda ke pihak ketiga. Anda juga tetap dapat memilih kota secara manual di Beranda.",
    ),
    _PrivacySection(
      number: "3",
      title: "Penyimpanan Data & Sinkronisasi Akun",
      body: "Saka dapat langsung digunakan tanpa login (Mode Tamu) dengan data tersimpan di perangkat Anda. Jika Anda masuk ke akun, progres Dzikir PR 13, penanda terakhir baca Al-Qur'an, akses cepat, dan Catatan Kajian disimpan secara terisolasi pada akun pribadi Anda di Firebase Firestore (users/{uid}) agar tetap sinkron antar-perangkat.",
    ),
    _PrivacySection(
      number: "4",
      title: "Izin Notifikasi & Alarm",
      body: "Izin notifikasi dan alarm tepat waktu hanya digunakan untuk menjadwalkan serta mengirim pengingat waktu sholat sesuai lokasi yang Anda pilih di Beranda. Saka tidak mengirimkan notifikasi promosi.",
    ),
    _PrivacySection(
      number: "5",
      title: "Keamanan & Pembaruan",
      body: "Kami menjaga keamanan data dan tidak menjual informasi pengguna kepada pihak mana pun. Kebijakan ini dapat diperbarui sewaktu-waktu mengikuti perkembangan fitur Saka.",
    ),
    _PrivacySection(
      number: "6",
      title: "Hubungi Kami",
      body: "Jika Anda memiliki pertanyaan atau masukan mengenai privasi di Saka, hubungi kami melalui email di: kennanelyasa@gmail.com",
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
