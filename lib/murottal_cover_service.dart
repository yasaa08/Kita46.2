import 'package:flutter/material.dart';
import 'murottal_audio_service.dart';

class MurottalCoverService {
  static const Map<int, String> _coverMap = {
    1: 'assets/images/covermurotal/1pintuterbuka.jpg',
    2: 'assets/images/covermurotal/2sapibetina.jpg',
    3: 'assets/images/covermurotal/3keluargaimran.jpg',
    4: 'assets/images/covermurotal/4perempuan.jpg',
    5: 'assets/images/covermurotal/5hidangan.jpg',
    6: 'assets/images/covermurotal/6binatangternak.jpg',
    7: 'assets/images/covermurotal/7dinding.jpg',
    8: 'assets/images/covermurotal/8rampasanperang.jpg',
    9: 'assets/images/covermurotal/9pengampunan.jpg',
    10: 'assets/images/covermurotal/10nabiyunus.jpg',
    11: 'assets/images/covermurotal/11nabihud.jpg',
    12: 'assets/images/covermurotal/12nabiyusuf.jpg',
    13: 'assets/images/covermurotal/13awanpetiratauguruh.jpg',
    14: 'assets/images/covermurotal/14api.jpg',
    15: 'assets/images/covermurotal/15gununghijr.jpg',
    16: 'assets/images/covermurotal/16lebah.jpg',
    17: 'assets/images/covermurotal/17perjalanan.jpg',
    18: 'assets/images/covermurotal/18goa.jpg',
    19: 'assets/images/covermurotal/19tangkaikurma.jpg',
    20: 'assets/images/covermurotal/20tongkat.jpg',
    21: 'assets/images/covermurotal/21banyakorangataunabi.jpg',
    22: 'assets/images/covermurotal/22kabah.jpg',
    23: 'assets/images/covermurotal/23hati.jpg',
    24: 'assets/images/covermurotal/24cahaya.jpg',
    25: 'assets/images/covermurotal/25kambinghitam.jpg',
    26: 'assets/images/covermurotal/26penyair.jpg',
    27: 'assets/images/covermurotal/27semut.jpg',
    28: 'assets/images/covermurotal/28cerita.jpg',
    29: 'assets/images/covermurotal/29labalaba.jpg',
    30: 'assets/images/covermurotal/30romawi.jpg',
    31: 'assets/images/covermurotal/31lentera.jpg',
    32: 'assets/images/covermurotal/32sujud.jpg',
    33: 'assets/images/covermurotal/33perisai.jpg',
    34: 'assets/images/covermurotal/34bendungan.jpg',
    35: 'assets/images/covermurotal/35pencipta.jpg',
    36: 'assets/images/covermurotal/36zaitun.jpg',
    37: 'assets/images/covermurotal/37baris.jpg',
    38: 'assets/images/covermurotal/38kambingberhadapan.jpg',
    39: 'assets/images/covermurotal/39rombongan.jpg',
    40: 'assets/images/covermurotal/40gelombangair.jpg',
    41: 'assets/images/covermurotal/41menjelaskan.jpg',
    42: 'assets/images/covermurotal/42musyawarah.jpg',
    43: 'assets/images/covermurotal/43perhiasan.jpg',
    44: 'assets/images/covermurotal/44kabut.jpg',
    45: 'assets/images/covermurotal/45berlutut.jpg',
    46: 'assets/images/covermurotal/46bukitpasir.jpg',
    47: 'assets/images/covermurotal/47muhammad.jpg',
    48: 'assets/images/covermurotal/48kemenangan.jpg',
    49: 'assets/images/covermurotal/49kamar.jpg',
    50: 'assets/images/covermurotal/50kaf.jpg',
    51: 'assets/images/covermurotal/51anginmenerbangkan.jpg',
    52: 'assets/images/covermurotal/52bukit.jpg',
    53: 'assets/images/covermurotal/53bintang.jpg',
    54: 'assets/images/covermurotal/54bulan.jpg',
    55: 'assets/images/covermurotal/55memberi.jpg',
    56: 'assets/images/covermurotal/56kiamat.jpg',
    57: 'assets/images/covermurotal/57besi.jpg',
    58: 'assets/images/covermurotal/58gugatan.jpg',
    59: 'assets/images/covermurotal/59diusir.jpg',
    60: 'assets/images/covermurotal/60wanitadiuji.jpg',
    61: 'assets/images/covermurotal/61bersaf.jpg',
    62: 'assets/images/covermurotal/62jumaat.jpg',
    63: 'assets/images/covermurotal/63alterego.jpg',
    64: 'assets/images/covermurotal/64bersalah.jpg',
    65: 'assets/images/covermurotal/65talak.jpg',
    66: 'assets/images/covermurotal/66haram.jpg',
    67: 'assets/images/covermurotal/67kerajaan.jpg',
    68: 'assets/images/covermurotal/68pena.jpg',
    69: 'assets/images/covermurotal/69harikiamat.jpg',
    70: 'assets/images/covermurotal/70tempatnaik.jpg',
    71: 'assets/images/covermurotal/71nabinuh.jpg',
    72: 'assets/images/covermurotal/72jin.jpg',
    73: 'assets/images/covermurotal/73berselimut.jpg',
    74: 'assets/images/covermurotal/74berkemul.jpg',
    75: 'assets/images/covermurotal/75harikebangkitan.jpg',
    76: 'assets/images/covermurotal/76manusia.jpg',
    77: 'assets/images/covermurotal/77malaikatdiutus.jpg',
    78: 'assets/images/covermurotal/78beritabesar.jpg',
    79: 'assets/images/covermurotal/79malaikatmencabut.jpg',
    80: 'assets/images/covermurotal/80bermukamasam.jpg',
    81: 'assets/images/covermurotal/81menggulungmatahari.jpg',
    82: 'assets/images/covermurotal/82langitterbelah.jpg',
    83: 'assets/images/covermurotal/83orangcurang.jpg',
    84: 'assets/images/covermurotal/84langitterbelahdua.jpg',
    85: 'assets/images/covermurotal/85gugusanbintang.jpg',
    86: 'assets/images/covermurotal/86bintangmenembus.jpg',
    87: 'assets/images/covermurotal/87yangmahatinggi.jpg',
    88: 'assets/images/covermurotal/88haripembalasan.jpg',
    89: 'assets/images/covermurotal/89fajar.jpg',
    90: 'assets/images/covermurotal/90negerimakkah.jpg',
    91: 'assets/images/covermurotal/91matahari.jpg',
    92: 'assets/images/covermurotal/92malam.jpg',
    93: 'assets/images/covermurotal/93waktudhuha.jpg',
    94: 'assets/images/covermurotal/94kelapangandada.jpg',
    95: 'assets/images/covermurotal/95buahtin.jpg',
    96: 'assets/images/covermurotal/96segumpaldarah.jpg',
    97: 'assets/images/covermurotal/97malamkemuliaan.jpg',
    98: 'assets/images/covermurotal/98buktinyata.jpg',
    99: 'assets/images/covermurotal/99goncanganbumi.jpg',
    100: 'assets/images/covermurotal/100kudaperang.jpg',
    101: 'assets/images/covermurotal/101harikiamatdahsyat.jpg',
    102: 'assets/images/covermurotal/102bermegahmegahan.jpg',
    103: 'assets/images/covermurotal/103demimasa.jpg',
    104: 'assets/images/covermurotal/104pengumpat.jpg',
    105: 'assets/images/covermurotal/105gajah.jpg',
    106: 'assets/images/covermurotal/106sukuquraisy.jpg',
    107: 'assets/images/covermurotal/107barangberguna.jpg',
    108: 'assets/images/covermurotal/108nikmatberlimpah.jpg',
    109: 'assets/images/covermurotal/109orangkafir.jpg',
    110: 'assets/images/covermurotal/110pertolongan.jpg',
    111: 'assets/images/covermurotal/111gejolakapi.jpg',
    112: 'assets/images/covermurotal/112kemurniaintauhid.jpg',
    113: 'assets/images/covermurotal/113waktusubuh.jpg',
    114: 'assets/images/covermurotal/114manusia.jpg',
  };

  /// Returns the asset path of the cover image for a given surah number (1-114).
  static String getCoverAsset(int surahNumber) {
    return _coverMap[surahNumber] ?? 'assets/images/covermurotal/1pintuterbuka.jpg';
  }

  /// Check if a custom cover exists for the surah
  static bool hasCover(int surahNumber) {
    return _coverMap.containsKey(surahNumber);
  }
}

/// A stylish widget to render Murottal Cover Art (Photo of Syeikh / Reciter)
class MurottalCoverWidget extends StatelessWidget {
  final int surahNumber;
  final String? qariAvatar;
  final double size;
  final double borderRadius;
  final BoxBorder? border;
  final List<BoxShadow>? boxShadow;
  final BoxFit fit;

  const MurottalCoverWidget({
    super.key,
    required this.surahNumber,
    this.qariAvatar,
    this.size = 52,
    this.borderRadius = 14,
    this.border,
    this.boxShadow,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    const sageColor = Color(0xFFB2C8BA);
    final audioService = MurottalAudioService();
    final assetPath = qariAvatar ??
        (audioService.selectedQari.avatar.isNotEmpty
            ? audioService.selectedQari.avatar
            : 'assets/images/qari/alafasy.jpg');

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF1E2822),
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: boxShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.asset(
          assetPath,
          width: size,
          height: size,
          fit: fit,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              color: const Color(0xFF242822),
              child: Center(
                child: Icon(
                  Icons.person_rounded,
                  color: sageColor,
                  size: size * 0.45,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
