import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum NoteBlockType {
  paragraph,
  heading,
  subheading,
  bullet,
  numbered,
  checklist,
  ayah,
}

class InlineStyleSpan {
  final int start;
  final int end;
  final bool bold;
  final bool italic;
  final bool underline;

  const InlineStyleSpan({
    required this.start,
    required this.end,
    this.bold = false,
    this.italic = false,
    this.underline = false,
  });

  bool get hasAnyStyle => bold || italic || underline;

  InlineStyleSpan copyWith({
    int? start,
    int? end,
    bool? bold,
    bool? italic,
    bool? underline,
  }) {
    return InlineStyleSpan(
      start: start ?? this.start,
      end: end ?? this.end,
      bold: bold ?? this.bold,
      italic: italic ?? this.italic,
      underline: underline ?? this.underline,
    );
  }

  Map<String, dynamic> toJson() => {
        'start': start,
        'end': end,
        if (bold) 'bold': true,
        if (italic) 'italic': true,
        if (underline) 'underline': true,
      };

  factory InlineStyleSpan.fromJson(Map<String, dynamic> json) {
    return InlineStyleSpan(
      start: (json['start'] as num?)?.toInt() ?? 0,
      end: (json['end'] as num?)?.toInt() ?? 0,
      bold: json['bold'] == true,
      italic: json['italic'] == true,
      underline: json['underline'] == true,
    );
  }
}

class NoteBlock {
  final String id;
  final NoteBlockType type;
  final String text;
  final List<InlineStyleSpan> spans;
  final bool checked;

  // Metadata khusus blok kutipan ayat Al-Qur'an (`NoteBlockType.ayah`)
  final int? surahNumber;
  final String? surahName;
  final int? ayahNumber;
  final String? arabic;
  final String? translation;

  const NoteBlock({
    required this.id,
    this.type = NoteBlockType.paragraph,
    this.text = '',
    this.spans = const [],
    this.checked = false,
    this.surahNumber,
    this.surahName,
    this.ayahNumber,
    this.arabic,
    this.translation,
  });

  NoteBlock copyWith({
    String? id,
    NoteBlockType? type,
    String? text,
    List<InlineStyleSpan>? spans,
    bool? checked,
    int? surahNumber,
    String? surahName,
    int? ayahNumber,
    String? arabic,
    String? translation,
  }) {
    return NoteBlock(
      id: id ?? this.id,
      type: type ?? this.type,
      text: text ?? this.text,
      spans: spans ?? List<InlineStyleSpan>.from(this.spans),
      checked: checked ?? this.checked,
      surahNumber: surahNumber ?? this.surahNumber,
      surahName: surahName ?? this.surahName,
      ayahNumber: ayahNumber ?? this.ayahNumber,
      arabic: arabic ?? this.arabic,
      translation: translation ?? this.translation,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'id': id,
      'type': type.name,
    };
    if (type == NoteBlockType.ayah) {
      map['surahNumber'] = surahNumber;
      map['surahName'] = surahName ?? '';
      map['ayahNumber'] = ayahNumber;
      map['arabic'] = arabic ?? '';
      map['translation'] = translation ?? '';
    } else {
      map['text'] = text;
      if (spans.isNotEmpty) {
        map['spans'] = spans.map((s) => s.toJson()).toList();
      }
      if (type == NoteBlockType.checklist) {
        map['checked'] = checked;
      }
    }
    return map;
  }

  factory NoteBlock.fromJson(Map<String, dynamic> json) {
    final typeName = (json['type'] ?? 'paragraph').toString();
    final type = NoteBlockType.values.firstWhere(
      (t) => t.name == typeName,
      orElse: () => NoteBlockType.paragraph,
    );
    final rawSpans = json['spans'];
    final spans = (rawSpans is List)
        ? rawSpans
            .whereType<Map>()
            .map((e) => InlineStyleSpan.fromJson(Map<String, dynamic>.from(e)))
            .where((s) => s.end > s.start && s.hasAnyStyle)
            .toList()
        : const <InlineStyleSpan>[];

    return NoteBlock(
      id: (json['id'] ?? 'blk_${DateTime.now().microsecondsSinceEpoch}')
          .toString(),
      type: type,
      text: (json['text'] ?? '').toString(),
      spans: spans,
      checked: json['checked'] == true,
      surahNumber: (json['surahNumber'] as num?)?.toInt(),
      surahName: json['surahName']?.toString(),
      ayahNumber: (json['ayahNumber'] as num?)?.toInt(),
      arabic: json['arabic']?.toString(),
      translation: json['translation']?.toString(),
    );
  }

  /// Konversi catatan teks polos lama menjadi daftar blok terstruktur secara aman.
  static List<NoteBlock> fromLegacyPlainText(String content) {
    if (content.trim().isEmpty) {
      return [
        NoteBlock(
          id: 'blk_init_0',
          type: NoteBlockType.paragraph,
          text: '',
        ),
      ];
    }

    final lines = content.split('\n');
    final List<NoteBlock> blocks = [];
    int seq = 0;

    for (final rawLine in lines) {
      final id = 'blk_legacy_${seq++}';
      final trimmed = rawLine.trimLeft();

      if (trimmed.startsWith('- [x] ') || trimmed.startsWith('- [X] ')) {
        blocks.add(NoteBlock(
          id: id,
          type: NoteBlockType.checklist,
          text: trimmed.substring(6),
          checked: true,
        ));
      } else if (trimmed.startsWith('- [ ] ')) {
        blocks.add(NoteBlock(
          id: id,
          type: NoteBlockType.checklist,
          text: trimmed.substring(6),
          checked: false,
        ));
      } else if (trimmed.startsWith('• ') || trimmed.startsWith('- ')) {
        blocks.add(NoteBlock(
          id: id,
          type: NoteBlockType.bullet,
          text: trimmed.substring(2),
        ));
      } else if (trimmed.startsWith('## ')) {
        blocks.add(NoteBlock(
          id: id,
          type: NoteBlockType.subheading,
          text: trimmed.substring(3),
        ));
      } else if (trimmed.startsWith('# ')) {
        blocks.add(NoteBlock(
          id: id,
          type: NoteBlockType.heading,
          text: trimmed.substring(2),
        ));
      } else {
        // Konversi inline **bold** lama menjadi InlineStyleSpan nyata tanpa simbol markdown
        final parsed = _parseLegacyBold(rawLine);
        blocks.add(NoteBlock(
          id: id,
          type: NoteBlockType.paragraph,
          text: parsed.text,
          spans: parsed.spans,
        ));
      }
    }

    return blocks.isEmpty
        ? [const NoteBlock(id: 'blk_init_0', type: NoteBlockType.paragraph)]
        : blocks;
  }

  static ({String text, List<InlineStyleSpan> spans}) _parseLegacyBold(
      String raw) {
    if (!raw.contains('**')) {
      return (text: raw, spans: const []);
    }
    final regex = RegExp(r'\*\*(.+?)\*\*');
    final buf = StringBuffer();
    final List<InlineStyleSpan> spans = [];
    int lastEnd = 0;

    for (final m in regex.allMatches(raw)) {
      if (m.start > lastEnd) {
        buf.write(raw.substring(lastEnd, m.start));
      }
      final start = buf.length;
      final inner = m.group(1) ?? '';
      buf.write(inner);
      final end = buf.length;
      if (end > start) {
        spans.add(InlineStyleSpan(start: start, end: end, bold: true));
      }
      lastEnd = m.end;
    }
    if (lastEnd < raw.length) {
      buf.write(raw.substring(lastEnd));
    }
    return (text: buf.toString(), spans: spans);
  }

  static String toPlainText(List<NoteBlock> blocks) {
    final List<String> lines = [];
    for (final b in blocks) {
      if (b.type == NoteBlockType.ayah) {
        final ref = 'QS. ${b.surahName ?? 'Al-Qur\'an'}: ${b.ayahNumber ?? ''}';
        final tr = (b.translation ?? '').trim();
        lines.add(tr.isNotEmpty ? '$ref — "$tr"' : ref);
      } else if (b.text.trim().isNotEmpty) {
        lines.add(b.text.trim());
      }
    }
    return lines.join('\n');
  }
}

class KajianNote {
  final String id;
  final String title;
  final String content;
  final String category;
  final List<NoteBlock> blocks;
  final String plainText;
  final DateTime updatedAt;
  final DateTime createdAt;

  const KajianNote({
    required this.id,
    required this.title,
    required this.content,
    required this.category,
    this.blocks = const [],
    this.plainText = '',
    required this.updatedAt,
    required this.createdAt,
  });

  List<NoteBlock> get effectiveBlocks =>
      blocks.isNotEmpty ? blocks : NoteBlock.fromLegacyPlainText(content);

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'content': content,
        'plainText': plainText.isNotEmpty ? plainText : content,
        'blocks': blocks.map((b) => b.toJson()).toList(),
        'category': category,
        'created_at_ms': createdAt.millisecondsSinceEpoch,
        'updated_at_ms': updatedAt.millisecondsSinceEpoch,
      };

  static List<NoteBlock> _parseBlocks(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => NoteBlock.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  factory KajianNote.fromJson(Map<String, dynamic> json) {
    final createdMs = (json['created_at_ms'] as num?)?.toInt();
    final updatedMs = (json['updated_at_ms'] as num?)?.toInt();
    final now = DateTime.now();
    final parsedBlocks = _parseBlocks(json['blocks']);
    final content = (json['content'] ?? '').toString();
    final plain = (json['plainText'] ?? '').toString();
    return KajianNote(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      content: content.isNotEmpty ? content : plain,
      plainText: plain.isNotEmpty
          ? plain
          : (parsedBlocks.isNotEmpty
              ? NoteBlock.toPlainText(parsedBlocks)
              : content),
      blocks: parsedBlocks,
      category: (json['category'] ?? 'Pengajian').toString(),
      createdAt:
          createdMs != null ? DateTime.fromMillisecondsSinceEpoch(createdMs) : now,
      updatedAt:
          updatedMs != null ? DateTime.fromMillisecondsSinceEpoch(updatedMs) : now,
    );
  }

  factory KajianNote.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    DateTime parseDate(dynamic raw) {
      if (raw is Timestamp) return raw.toDate();
      if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
      return DateTime.now();
    }

    final parsedBlocks = _parseBlocks(data['blocks']);
    final content = (data['content'] ?? '').toString();
    final plain = (data['plainText'] ?? '').toString();

    return KajianNote(
      id: doc.id,
      title: (data['title'] ?? '').toString(),
      content: content.isNotEmpty ? content : plain,
      plainText: plain.isNotEmpty
          ? plain
          : (parsedBlocks.isNotEmpty
              ? NoteBlock.toPlainText(parsedBlocks)
              : content),
      blocks: parsedBlocks,
      category: (data['category'] ?? 'Pengajian').toString(),
      updatedAt: parseDate(data['updated_at']),
      createdAt: parseDate(data['created_at']),
    );
  }

  String get previewText {
    final source = plainText.isNotEmpty
        ? plainText
        : (blocks.isNotEmpty ? NoteBlock.toPlainText(blocks) : content);
    final cleaned = source
        .replaceAll('**', '')
        .replaceAll('\n', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return cleaned.isEmpty ? 'Tidak ada teks tambahan' : cleaned;
  }
}

/// Penyimpanan catatan Local-First (`SharedPreferences` per `uid`) + sinkronisasi
/// Firestore non-blocking di latar belakang agar penyimpanan selalu instan,
/// anti-gagal, dan tetap bekerja offline di masjid/majelis.
class NotesService {
  static final NotesService _instance = NotesService._internal();
  factory NotesService() => _instance;
  NotesService._internal();

  final StreamController<List<KajianNote>> _controller =
      StreamController<List<KajianNote>>.broadcast();

  String? _loadedUid;
  List<KajianNote> _cache = const [];

  String? get _uid {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.isAnonymous) return null;
      return user.uid;
    } catch (_) {
      return null;
    }
  }

  String _storageKey(String uid) => 'notes_$uid';

  Future<List<KajianNote>> _loadLocal(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey(uid));
      if (raw == null || raw.isEmpty) return [];
      final decoded = json.decode(raw) as List<dynamic>;
      final notes = decoded
          .whereType<Map<String, dynamic>>()
          .map(KajianNote.fromJson)
          .toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return notes;
    } catch (e) {
      debugPrint('[NotesService] loadLocal error: $e');
      return [];
    }
  }

  Future<void> _saveLocal(String uid, List<KajianNote> notes) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = json.encode(notes.map((n) => n.toJson()).toList());
    await prefs.setString(_storageKey(uid), encoded);
  }

  Future<void> _ensureLoaded() async {
    final uid = _uid;
    if (uid == null) {
      _loadedUid = null;
      _cache = const [];
      _controller.add(_cache);
      return;
    }
    if (_loadedUid == uid) return;
    _loadedUid = uid;
    _cache = await _loadLocal(uid);
    _controller.add(List.unmodifiable(_cache));
    unawaited(_syncFromCloudSilently(uid));
  }

  Future<void> _syncFromCloudSilently(String uid) async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('notes')
          .orderBy('updated_at', descending: true)
          .get();

      if (snap.docs.isEmpty || _loadedUid != uid) return;

      final mergedById = <String, KajianNote>{
        for (final local in _cache) local.id: local,
      };
      bool changed = false;
      for (final doc in snap.docs) {
        final cloudNote = KajianNote.fromDoc(doc);
        final existing = mergedById[cloudNote.id];
        if (existing == null ||
            cloudNote.updatedAt.isAfter(existing.updatedAt)) {
          mergedById[cloudNote.id] = cloudNote;
          changed = true;
        }
      }

      if (changed && _loadedUid == uid) {
        final merged = mergedById.values.toList()
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        _cache = merged;
        await _saveLocal(uid, _cache);
        _controller.add(List.unmodifiable(_cache));
      }
    } catch (e) {
      // Diam-diam abaikan jika offline atau aturan Firestore menolak
      debugPrint('[NotesService] silent cloud pull skipped: $e');
    }
  }

  Future<void> _pushNoteToCloudSilently(String uid, KajianNote note) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('notes')
          .doc(note.id)
          .set({
        'title': note.title,
        'content': note.content,
        'plainText': note.plainText,
        'blocks': note.blocks.map((b) => b.toJson()).toList(),
        'category': note.category,
        'created_at': Timestamp.fromDate(note.createdAt),
        'updated_at': Timestamp.fromDate(note.updatedAt),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[NotesService] silent cloud push skipped: $e');
    }
  }

  Future<void> _deleteNoteFromCloudSilently(String uid, String noteId) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('notes')
          .doc(noteId)
          .delete();
    } catch (e) {
      debugPrint('[NotesService] silent cloud delete skipped: $e');
    }
  }

  Stream<List<KajianNote>> watchNotes() async* {
    await _ensureLoaded();
    yield List.unmodifiable(_cache);
    yield* _controller.stream;
  }

  Stream<int> watchNotesCount() async* {
    await _ensureLoaded();
    yield _cache.length;
    yield* _controller.stream.map((list) => list.length);
  }

  /// Menyimpan catatan secara lokal terlebih dahulu (instan & anti-gagal),
  /// lalu menyinkronkan ke Firestore secara non-blocking di latar belakang.
  Future<KajianNote> saveNote({
    String? id,
    required String title,
    required String content,
    required String category,
    List<NoteBlock>? blocks,
    String? plainText,
    String? uidOverride,
  }) async {
    final uid = uidOverride ?? _uid ?? 'local_user';
    if (_loadedUid != uid) {
      _loadedUid = uid;
      _cache = await _loadLocal(uid);
    }

    final now = DateTime.now();
    final safeTitle =
        title.trim().isEmpty ? 'Catatan Tanpa Judul' : title.trim();
    final noteId = (id != null && id.isNotEmpty)
        ? id
        : 'note_${now.millisecondsSinceEpoch}';

    final existingIdx = _cache.indexWhere((n) => n.id == noteId);
    final createdAt = existingIdx >= 0 ? _cache[existingIdx].createdAt : now;

    final resolvedBlocks = blocks ?? NoteBlock.fromLegacyPlainText(content);
    final resolvedPlain = (plainText != null && plainText.isNotEmpty)
        ? plainText
        : (blocks != null ? NoteBlock.toPlainText(blocks) : content);

    final note = KajianNote(
      id: noteId,
      title: safeTitle,
      content: resolvedPlain,
      plainText: resolvedPlain,
      blocks: resolvedBlocks,
      category: category,
      createdAt: createdAt,
      updatedAt: now,
    );

    final updatedList = List<KajianNote>.from(_cache);
    if (existingIdx >= 0) {
      updatedList[existingIdx] = note;
    } else {
      updatedList.insert(0, note);
    }
    updatedList.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    _cache = updatedList;
    await _saveLocal(uid, _cache);
    _controller.add(List.unmodifiable(_cache));

    if (_uid != null) {
      unawaited(_pushNoteToCloudSilently(_uid!, note));
    }

    return note;
  }

  Future<void> deleteNote(String id, {String? uidOverride}) async {
    final uid = uidOverride ?? _uid ?? 'local_user';
    if (_loadedUid != uid) {
      _loadedUid = uid;
      _cache = await _loadLocal(uid);
    }

    _cache = _cache.where((n) => n.id != id).toList();
    await _saveLocal(uid, _cache);
    _controller.add(List.unmodifiable(_cache));

    if (_uid != null) {
      unawaited(_deleteNoteFromCloudSilently(_uid!, id));
    }
  }
}
