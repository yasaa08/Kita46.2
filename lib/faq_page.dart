import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'app_settings.dart';
import 'utils/search_helper.dart';

class FaqPage extends StatefulWidget {
  const FaqPage({super.key});

  @override
  _FaqPageState createState() => _FaqPageState();
}

class _FaqPageState extends State<FaqPage> {
  final AppSettings _settings = AppSettings();

  Color get sageColor => _settings.sageColor;
  Color get surfaceColor => _settings.surfaceColor;
  Color get bgColor => _settings.bgColor;
  Color get textColor => _settings.textColor;

  String _searchQuery = "";
  String _selectedCategory = "Semua";
  final List<String> _categories = ["Semua", "Umum", "Teknis", "Ibadah"];

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettingsChange);
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChange);
    super.dispose();
  }

  void _onSettingsChange() => setState(() {});

  final List<Map<String, String>> _allFaqs = [
    {
      "category": "UMUM",
      "question": "Bagaimana cara mengubah lokasi jadwal sholat?",
      "answer": "Buka halaman Beranda, ketuk tombol lokasi di bagian atas jadwal sholat, lalu pilih kota yang diinginkan dari daftar yang tersedia."
    },
    {
      "category": "TEKNIS",
      "question": "Mengapa notifikasi adzan tidak berbunyi?",
      "answer": "Pastikan notifikasi aplikasi diaktifkan di Pengaturan > Pengaturan Notifikasi. Juga periksa pengaturan notifikasi di Settings HP Anda dan pastikan aplikasi tidak dibatasi oleh Battery Saver."
    },
    {
      "category": "TEKNIS",
      "question": "Apakah arah kiblat bisa digunakan offline?",
      "answer": "Fitur arah kiblat memerlukan sensor kompas pada perangkat Anda. Fitur ini dapat bekerja tanpa koneksi internet selama sensor kompas tersedia."
    },
    {
      "category": "IBADAH",
      "question": "Bagaimana cara menghitung zakat profesi?",
      "answer": "Buka menu Kalkulator Zakat di halaman utama, pilih jenis zakat 'Profesi/Penghasilan', masukkan penghasilan bulanan Anda, dan aplikasi akan menghitung zakat yang harus dikeluarkan berdasarkan nisab."
    },
    {
      "category": "UMUM",
      "question": "Apakah data saya aman?",
      "answer": "Ya, semua data Anda (seperti riwayat bacaan, pengaturan, dan preferensi) disimpan secara lokal di perangkat Anda (LocalStorage). Kami tidak mengumpulkan atau mengirim data pribadi ke server eksternal."
    },
    {
      "category": "UMUM",
      "question": "Bagaimana cara menghubungi tim pengembang?",
      "answer": "Anda dapat menghubungi kami melalui email di kennanelyasa@gmail.com atau melalui tombol 'Hubungi Dukungan' di bagian bawah halaman ini."
    },
    {
      "category": "TEKNIS",
      "question": "Mengapa aplikasi membutuhkan izin internet?",
      "answer": "Izin internet digunakan untuk fitur login Google, sinkronisasi data riwayat bacaan, streaming murottal Al-Qur'an, dan mengunduh font Arab dari Google Fonts."
    },
    {
      "category": "IBADAH",
      "question": "Apa sumber terjemahan Al-Qur'an yang digunakan?",
      "answer": "Terjemahan Al-Qur'an yang digunakan bersumber dari Kementerian Agama Republik Indonesia (Kemenag RI)."
    }
  ];

  Color _getCategoryColor(String category) {
    switch (category) {
      case "UMUM": return const Color(0xFF2E6F50);
      case "TEKNIS": return const Color(0xFF1976D2);
      case "IBADAH": return const Color(0xFF00796B);
      default: return sageColor;
    }
  }

  void _launchEmail() async {
    HapticFeedback.mediumImpact();
    final Uri emailLaunchUri = Uri(
      scheme: 'mailto',
      path: 'kennanelyasa@gmail.com',
      queryParameters: {'subject': 'Dukungan Kita 46.2'}
    );
    if (await canLaunchUrl(emailLaunchUri)) {
      await launchUrl(emailLaunchUri);
    }
  }

  @override
  Widget build(BuildContext context) {
    List<Map<String, String>> filteredFaqs = _allFaqs.where((faq) {
      bool matchesCategory = _selectedCategory == "Semua" ||
          faq["category"] == _selectedCategory.toUpperCase();
      bool matchesSearch = SearchHelper.matchesGeneral(
        _searchQuery,
        title: faq["question"] ?? '',
        subtitle: faq["answer"] ?? '',
      );
      return matchesCategory && matchesSearch;
    }).toList();

    final onSageColor = _settings.isDarkMode ? const Color(0xFF1A1C19) : Colors.white;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: surfaceColor,
        leading: IconButton(
          icon: Icon(Icons.close, color: textColor),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Icon(Icons.help_outline, color: textColor),
            const SizedBox(width: 8),
            Text('Bantuan & FAQ', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              style: TextStyle(color: textColor),
              decoration: InputDecoration(
                hintText: "Cari pertanyaan...",
                hintStyle: TextStyle(color: textColor.withOpacity(0.4)),
                prefixIcon: Icon(Icons.search, color: textColor.withOpacity(0.5)),
                filled: true,
                fillColor: surfaceColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: textColor.withOpacity(0.08)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: textColor.withOpacity(0.08)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: sageColor),
                ),
              ),
              onChanged: (val) {
                setState(() {
                  _searchQuery = val;
                });
              },
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: _categories.map((cat) {
                bool isSelected = _selectedCategory == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(cat, style: TextStyle(color: isSelected ? onSageColor : textColor)),
                    selected: isSelected,
                    selectedColor: sageColor,
                    backgroundColor: surfaceColor,
                    shape: RoundedRectangleBorder(
                      side: BorderSide(color: isSelected ? sageColor : textColor.withOpacity(0.12)),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    onSelected: (selected) {
                      if (selected) {
                        HapticFeedback.lightImpact();
                        setState(() {
                          _selectedCategory = cat;
                        });
                      }
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: filteredFaqs.length,
              itemBuilder: (context, index) {
                final faq = filteredFaqs[index];
                return Card(
                  color: surfaceColor,
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: textColor.withOpacity(0.06)),
                  ),
                  child: ExpansionTile(
                    iconColor: sageColor,
                    collapsedIconColor: textColor.withOpacity(0.4),
                    title: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: _getCategoryColor(faq["category"]!).withOpacity(0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            faq["category"]!,
                            style: TextStyle(color: _getCategoryColor(faq["category"]!), fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          faq["question"]!,
                          style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ],
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16.0).copyWith(top: 0),
                        child: Text(
                          faq["answer"]!,
                          style: TextStyle(color: textColor.withOpacity(0.75), height: 1.5),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: sageColor,
                  foregroundColor: onSageColor,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.mail),
                label: const Text("Hubungi Dukungan", style: TextStyle(fontWeight: FontWeight.bold)),
                onPressed: _launchEmail,
              ),
            ),
          )
        ],
      ),
    );
  }
}
