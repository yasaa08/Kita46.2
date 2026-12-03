import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/haptic_service.dart';
import 'app_settings.dart';
import 'main.dart';
import 'notes_service.dart';
import 'note_editor_page.dart';
import 'widgets/top_notification.dart';

class NotesListPage extends StatefulWidget {
  final Stream<List<KajianNote>>? notesStreamOverride;

  const NotesListPage({super.key, this.notesStreamOverride});

  @override
  State<NotesListPage> createState() => _NotesListPageState();
}

class _NotesListPageState extends State<NotesListPage> {
  final NotesService _notesService = NotesService();
  final AppSettings _settings = AppSettings();
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  static const Color _bgDark = Color(0xFF1A1C19);
  static const Color _cardDark = Color(0xFF242822);
  static const Color _sageAccent = Color(0xFFB2C8BA);
  static const Color _textPrimary = Color(0xFFF4F6F4);
  static const Color _textMuted = Color(0xFF9EA59B);

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  String _formatAppleTimestamp(DateTime date) {
    if (_isToday(date)) {
      final hh = date.hour.toString().padLeft(2, '0');
      final mm = date.minute.toString().padLeft(2, '0');
      return '$hh.$mm';
    }
    final dd = date.day.toString().padLeft(2, '0');
    final mm = date.month.toString().padLeft(2, '0');
    final yy = (date.year % 100).toString().padLeft(2, '0');
    return '$dd/$mm/$yy';
  }

  void _openEditor({KajianNote? note}) {
    if (_settings.hapticEnabled) AppHaptics.light();
    Navigator.push(
      context,
      buildVerticalFadeRoute(NoteEditorPage(note: note)),
    );
  }

  Widget _buildGroupedSection({
    required String header,
    required List<KajianNote> notes,
    required Color cardColor,
    required Color textColor,
    required Color mutedColor,
    required Color accentColor,
    required Color errorColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            header,
            style: TextStyle(
              color: mutedColor,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Container(
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                for (int i = 0; i < notes.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 0.7,
                      indent: 16,
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  _buildNoteRow(
                    note: notes[i],
                    textColor: textColor,
                    mutedColor: mutedColor,
                    accentColor: accentColor,
                    errorColor: errorColor,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNoteRow({
    required KajianNote note,
    required Color textColor,
    required Color mutedColor,
    required Color accentColor,
    required Color errorColor,
  }) {
    return Dismissible(
      key: ValueKey(note.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: errorColor.withValues(alpha: 0.20),
        child: Icon(
          Icons.delete_outline_rounded,
          color: errorColor,
          size: 22,
        ),
      ),
      onDismissed: (_) async {
        if (_settings.hapticEnabled) AppHaptics.medium();
        await _notesService.deleteNote(note.id);
        if (mounted) {
          showTopNotification(
            context,
            'Catatan dihapus',
            icon: Icons.delete_outline_rounded,
          );
        }
      },
      child: InkWell(
        onTap: () => _openEditor(note: note),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Baris 1: Judul Catatan
              Text(
                note.title.isEmpty ? 'Catatan Tanpa Judul' : note.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: textColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 3),

              // Baris 2: Timestamp + cuplikan isi
              Row(
                children: [
                  Text(
                    _formatAppleTimestamp(note.updatedAt),
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      note.previewText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: mutedColor.withValues(alpha: 0.85),
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final bgColor = isDark ? _bgDark : theme.scaffoldBackgroundColor;
    final cardColor = isDark ? _cardDark : colorScheme.surfaceContainer;
    final textColor = isDark ? _textPrimary : colorScheme.onSurface;
    final mutedColor = isDark ? _textMuted : colorScheme.onSurfaceVariant;
    final accentColor = isDark ? _sageAccent : colorScheme.primary;
    final stream = widget.notesStreamOverride ?? _notesService.watchNotes();

    return Scaffold(
      backgroundColor: bgColor,
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openEditor(),
        tooltip: 'Catatan Baru',
        backgroundColor: accentColor,
        foregroundColor: isDark ? _bgDark : colorScheme.onPrimary,
        elevation: 2,
        shape: const CircleBorder(),
        child: const Icon(Icons.add_rounded, size: 28),
      ),
      appBar: AppBar(
        backgroundColor: bgColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 44,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 20,
            color: accentColor,
          ),
          onPressed: () => Navigator.pop(context),
          tooltip: 'Kembali',
        ),
      ),
      body: StreamBuilder<List<KajianNote>>(
        stream: stream,
        builder: (context, snapshot) {
          final allNotes = snapshot.data ?? const <KajianNote>[];
          final q = _searchQuery.trim().toLowerCase();
          final filtered = q.isEmpty
              ? allNotes
              : allNotes.where((n) {
                  return n.title.toLowerCase().contains(q) ||
                      n.content.toLowerCase().contains(q);
                }).toList();

          final todayNotes =
              filtered.where((n) => _isToday(n.updatedAt)).toList();
          final earlierNotes =
              filtered.where((n) => !_isToday(n.updatedAt)).toList();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── LARGE TITLE + APPLE NOTES SEARCH BAR ─────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Catatan',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.7,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 38,
                      child: TextField(
                        controller: _searchController,
                        onChanged: (v) => setState(() => _searchQuery = v),
                        cursorColor: accentColor,
                        style: TextStyle(color: textColor, fontSize: 14),
                        decoration: InputDecoration(
                          hintText: 'Cari',
                          hintStyle: TextStyle(
                            color: mutedColor.withValues(alpha: 0.78),
                            fontSize: 14,
                          ),
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            size: 18,
                            color: mutedColor.withValues(alpha: 0.8),
                          ),
                          prefixIconConstraints: const BoxConstraints(
                            minWidth: 36,
                            minHeight: 36,
                          ),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  padding: EdgeInsets.zero,
                                  icon: Icon(
                                    Icons.cancel_rounded,
                                    size: 16,
                                    color: mutedColor,
                                  ),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor: cardColor,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 0,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(11),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(11),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(11),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ── GROUPED INSET LIST ───────────────────────────────────────
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                q.isEmpty
                                    ? 'Belum ada catatan'
                                    : 'Catatan tidak ditemukan',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: textColor,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                q.isEmpty
                                    ? 'Ketuk tombol tulis di kanan bawah untuk mencatat kajian.'
                                    : 'Coba kata kunci lain.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: mutedColor,
                                  fontSize: 13,
                                  height: 1.45,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                        children: [
                          if (todayNotes.isNotEmpty) ...[
                            _buildGroupedSection(
                              header: 'HARI INI',
                              notes: todayNotes,
                              cardColor: cardColor,
                              textColor: textColor,
                              mutedColor: mutedColor,
                              accentColor: accentColor,
                              errorColor: colorScheme.error,
                            ),
                            if (earlierNotes.isNotEmpty)
                              const SizedBox(height: 20),
                          ],
                          if (earlierNotes.isNotEmpty)
                            _buildGroupedSection(
                              header: 'SEBELUMNYA',
                              notes: earlierNotes,
                              cardColor: cardColor,
                              textColor: textColor,
                              mutedColor: mutedColor,
                              accentColor: accentColor,
                              errorColor: colorScheme.error,
                            ),
                        ],
                      ),
              ),

              // ── FOOTER RINGKAS JUMLAH CATATAN ─────────────────────────────
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 14, top: 6),
                  child: Text(
                    '${allNotes.length} Catatan',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
