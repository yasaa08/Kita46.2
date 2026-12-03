import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/haptic_service.dart';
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
      "category": "IBADAH",
      "question": "Apa perbedaan Mode Biasa dan Mode Mushaf saat membaca Al-Qur'an?",
      "answer": "Mode Biasa menampilkan ayat per ayat lengkap dengan transliterasi, terjemahan Kemenag RI, dan tajwid berwarna. Ketuk ikon buku di kanan atas untuk beralih ke Mode Mushaf—tampilan 604 halaman standar Madinah yang digeser secara horizontal seperti kertas fisik."
    },
    {
      "category": "IBADAH",
      "question": "Bagaimana cara mengatur Audio Murottal dan volumenya?",
      "answer": "Buka menu Murottal atau ketuk ayat untuk memutar audio. Anda dapat memilih Qari, mengatur kecepatan putar, serta mengubah volume audio melalui ikon speaker di pemutar—tingkat volume pilihan Anda otomatis tersimpan meski berganti ayat atau surah."
    },
    {
      "category": "TEKNIS",
      "question": "Bagaimana cara menyinkronkan Jadwal Sholat & Notifikasi Adzan?",
      "answer": "Pilih kota atau gunakan deteksi lokasi di bagian atas Beranda, lalu aktifkan sakelar pengingat di Pengaturan > Notifikasi. Setiap kali lokasi di Beranda diubah, Saka otomatis menjadwalkan ulang notifikasi 5 waktu sholat hingga 10 hari ke depan. Pastikan izin alarm tepat waktu aktif dan aplikasi tidak dibatasi penghemat baterai."
    },
    {
      "category": "IBADAH",
      "question": "Bagaimana cara menggunakan Tasbih Digital dan Hold to Reset?",
      "answer": "Ketuk area panel tasbih pada halaman Dzikir PR 13 untuk menghitung. Gunakan ikon pengaturan di pojok kanan atas panel untuk mengubah posisi (Penuh, Kiri, Kanan) dan tinggi panel. Untuk mereset hitungan, tekan dan tahan ikon reset di pojok kiri atas panel selama ~1 detik hingga lingkaran penuh agar tidak tereset tanpa sengaja."
    },
    {
      "category": "UMUM",
      "question": "Bagaimana cara menulis Catatan Kajian dan menyisipkan ayat?",
      "answer": "Buka menu Catatan lalu buat catatan baru. Anda dapat memformat teks (Judul, Subjudul, Tebal, Miring, Garis Bawah, Poin, dan Checklist) dari bilah bawah, serta menekan tombol 'Sisipkan Ayat' untuk memilih surah dan ayat Al-Qur'an sebagai kartu kutipan rapi. Catatan tersimpan otomatis."
    },
    {
      "category": "TEKNIS",
      "question": "Bagaimana cara menambahkan Widget Saka di layar utama HP?",
      "answer": "Tekan lama ruang kosong di layar utama Android, pilih Widget, lalu cari Saka. Tambahkan Widget Riwayat (3×1) untuk melihat terakhir baca Al-Qur'an dan hitungan PR 13—mengetuk bagian Al-Qur'an akan langsung membuka ayat terakhir yang dibaca."
    },
    {
      "category": "UMUM",
      "question": "Apakah Saka bisa dipakai tanpa login, dan bagaimana keamanan data saya?",
      "answer": "Bisa. Saka dapat langsung digunakan dalam Mode Tamu. Jika Anda masuk ke akun, progres PR 13, penanda terakhir baca, akses cepat, dan Catatan Kajian disimpan terisolasi pada akun pribadi Anda di Firebase Firestore (users/{uid})."
    },
    {
      "category": "UMUM",
      "question": "Bagaimana cara menghubungi pengembang Saka?",
      "answer": "Anda dapat mengirim pertanyaan atau masukan ke kennanelyasa@gmail.com atau melalui tombol 'Hubungi Dukungan' di bagian bawah halaman ini."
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
    AppHaptics.medium();
    final Uri emailLaunchUri = Uri(
      scheme: 'mailto',
      path: 'kennanelyasa@gmail.com',
      queryParameters: {'subject': 'Dukungan Saka'}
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
                        AppHaptics.light();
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
