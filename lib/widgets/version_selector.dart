import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/haptic_service.dart';
import '../theme/app_typography.dart';

/// Split teks berisi marker "Versi N" (N = angka) menjadi list versi,
/// lalu bersihkan sisa marker "Versi N:" dari konten masing-masing.
List<Map<String, String>> extractTextVersions(String raw) {
  final result = <Map<String, String>>[];
  if (raw.isEmpty) return result;

  final regex = RegExp(r'Versi\s+(\d+)\b', caseSensitive: false);
  final matches = regex.allMatches(raw).toList();
  if (matches.isEmpty) {
    final trimmed = raw.trim();
    if (trimmed.isNotEmpty) {
      result.add({'version': '1', 'content': trimmed});
    }
    return result;
  }

  for (int i = 0; i < matches.length; i++) {
    final start = matches[i].end;
    final end = (i + 1 < matches.length) ? matches[i + 1].start : raw.length;
    var content = raw.substring(start, end).trim();

    // Hapus titik dua yang nyangkut setelah "Versi N"
    if (content.startsWith(':')) {
      content = content.substring(1).trim();
    }

    if (content.isNotEmpty) {
      result.add({
        'version': matches[i].group(1)!,
        'content': content,
      });
    }
  }
  return result;
}

/// Mengambil teks untuk indeks versi tertentu dari hasil [extractTextVersions].
/// Jika [fallbackToFirstWhenSingle] bernilai `true` dan field hanya memiliki
/// 1 entri (teks umum tanpa pembagian versi), konten tersebut tetap ditampilkan
/// di semua versi.
String resolveVersionText(
  List<Map<String, String>> versions,
  int versionIndex, {
  bool fallbackToFirstWhenSingle = false,
}) {
  if (versions.isEmpty) return '';
  if (versionIndex >= 0 && versionIndex < versions.length) {
    return versions[versionIndex]['content'] ?? '';
  }
  if (fallbackToFirstWhenSingle && versions.length == 1) {
    return versions.first['content'] ?? '';
  }
  return '';
}

/// Dropdown versi bentuk pil kecil — compact, konsisten dipakai di
/// Himpunan Doa dan Sholat Sunnah.
class VersionDropdownPill extends StatelessWidget {
  final int maxVersionCount;
  final int currentVersionIndex;
  final ValueChanged<int> onChanged;
  final bool hapticEnabled;

  const VersionDropdownPill({
    super.key,
    required this.maxVersionCount,
    required this.currentVersionIndex,
    required this.onChanged,
    this.hapticEnabled = true,
  });

  @override
  Widget build(BuildContext context) {
    if (maxVersionCount <= 1) return const SizedBox.shrink();

    final colorScheme = Theme.of(context).colorScheme;
    final items = List.generate(
      maxVersionCount,
      (i) => DropdownMenuItem<int>(
        value: i,
        child: Text(
          'Versi ${i + 1}',
          style: AppTypography.label(
            size: 12,
            weight: FontWeight.w600,
            color: colorScheme.primary,
          ),
        ),
      ),
    );

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 18),
        height: 32,
        padding: const EdgeInsets.only(left: 12, right: 6),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(999),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<int>(
            value: currentVersionIndex,
            items: items,
            isDense: true,
            style: AppTypography.label(
              size: 12,
              weight: FontWeight.w600,
              color: colorScheme.primary,
            ),
            selectedItemBuilder: (context) {
              return List.generate(maxVersionCount, (i) {
                return Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Versi ${i + 1}',
                    style: AppTypography.label(
                      size: 12,
                      weight: FontWeight.w600,
                      color: colorScheme.primary,
                    ),
                  ),
                );
              });
            },
            dropdownColor: colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(14),
            padding: EdgeInsets.zero,
            iconSize: 16,
            icon: Icon(
              Icons.keyboard_arrow_down_rounded,
              color: colorScheme.primary.withValues(alpha: 0.75),
              size: 16,
            ),
            onChanged: (int? v) {
              if (v == null || v == currentVersionIndex) return;
              if (hapticEnabled) AppHaptics.light();
              onChanged(v);
            },
          ),
        ),
      ),
    );
  }
}
