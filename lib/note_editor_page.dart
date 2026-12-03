import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/haptic_service.dart';
import 'app_settings.dart';
import 'notes_service.dart';
import 'utils/quran_text_helper.dart';

/// Controller rich-text inline per blok yang merender Bold, Italic, dan Underline
/// secara visual langsung (WYSIWYG) tanpa simbol markdown mentah di layar.
class _StyledBlockTextController extends TextEditingController {
  List<InlineStyleSpan> _spans;
  String _prevText;

  bool typingBold = false;
  bool typingItalic = false;
  bool typingUnderline = false;
  bool isStrikethrough = false;

  _StyledBlockTextController({
    super.text,
    List<InlineStyleSpan> spans = const [],
    this.isStrikethrough = false,
  })  : _spans = List<InlineStyleSpan>.from(spans),
        _prevText = text ?? '';

  List<InlineStyleSpan> get spans => List.unmodifiable(_spans);

  void replaceContent(
    String newText,
    List<InlineStyleSpan> newSpans, {
    TextSelection? newSelection,
  }) {
    _spans = _normalizeSpans(newSpans, newText.length);
    _prevText = newText;
    super.value = TextEditingValue(
      text: newText,
      selection: newSelection ??
          TextSelection.collapsed(offset: newText.length),
    );
  }

  @override
  set value(TextEditingValue newValue) {
    final oldText = _prevText;
    final newText = newValue.text;
    if (oldText != newText) {
      _adjustSpansForTextDiff(oldText, newText);
      _prevText = newText;
    } else if (newValue.selection != super.value.selection) {
      _syncTypingFlagsFromSelection(newValue.selection, newText.length);
    }
    super.value = newValue;
  }

  void _syncTypingFlagsFromSelection(TextSelection sel, int textLen) {
    if (!sel.isValid || sel.start < 0 || sel.end > textLen) return;
    if (sel.isCollapsed) {
      final probe = sel.start > 0 ? sel.start - 1 : sel.start;
      final styleAt = _styleAtOffset(probe);
      typingBold = styleAt.bold;
      typingItalic = styleAt.italic;
      typingUnderline = styleAt.underline;
    }
  }

  ({bool bold, bool italic, bool underline}) _styleAtOffset(int offset) {
    for (final s in _spans) {
      if (offset >= s.start && offset < s.end) {
        return (bold: s.bold, italic: s.italic, underline: s.underline);
      }
    }
    return (bold: false, italic: false, underline: false);
  }

  bool _isAttributeActiveInSelection(String attr) {
    final sel = selection;
    final len = text.length;
    if (!sel.isValid || sel.start < 0 || sel.end > len) {
      return _typingFlag(attr);
    }
    if (sel.isCollapsed) {
      return _typingFlag(attr);
    }
    final start = sel.start < sel.end ? sel.start : sel.end;
    final end = sel.start < sel.end ? sel.end : sel.start;
    if (start >= end) return _typingFlag(attr);

    for (int i = start; i < end; i++) {
      final st = _styleAtOffset(i);
      final has = switch (attr) {
        'bold' => st.bold,
        'italic' => st.italic,
        _ => st.underline,
      };
      if (!has) return false;
    }
    return true;
  }

  bool _typingFlag(String attr) {
    return switch (attr) {
      'bold' => typingBold,
      'italic' => typingItalic,
      _ => typingUnderline,
    };
  }

  bool get isBoldActive => _isAttributeActiveInSelection('bold');
  bool get isItalicActive => _isAttributeActiveInSelection('italic');
  bool get isUnderlineActive => _isAttributeActiveInSelection('underline');

  void toggleInlineAttribute(String attr) {
    final sel = selection;
    final len = text.length;
    final hasRange =
        sel.isValid && sel.start >= 0 && sel.end <= len && sel.start != sel.end;

    if (!hasRange) {
      switch (attr) {
        case 'bold':
          typingBold = !typingBold;
          break;
        case 'italic':
          typingItalic = !typingItalic;
          break;
        case 'underline':
          typingUnderline = !typingUnderline;
          break;
      }
      notifyListeners();
      return;
    }

    final start = sel.start < sel.end ? sel.start : sel.end;
    final end = sel.start < sel.end ? sel.end : sel.start;
    final turnOn = !_isAttributeActiveInSelection(attr);

    // Bangun peta gaya per karakter pada rentang teks lalu kompresi kembali
    final boldArr = List<bool>.filled(len, false);
    final italicArr = List<bool>.filled(len, false);
    final underlineArr = List<bool>.filled(len, false);

    for (final s in _spans) {
      final sStart = s.start.clamp(0, len);
      final sEnd = s.end.clamp(0, len);
      for (int i = sStart; i < sEnd; i++) {
        if (s.bold) boldArr[i] = true;
        if (s.italic) italicArr[i] = true;
        if (s.underline) underlineArr[i] = true;
      }
    }

    for (int i = start; i < end; i++) {
      switch (attr) {
        case 'bold':
          boldArr[i] = turnOn;
          break;
        case 'italic':
          italicArr[i] = turnOn;
          break;
        case 'underline':
          underlineArr[i] = turnOn;
          break;
      }
    }

    _spans = _compressArrays(boldArr, italicArr, underlineArr);
    switch (attr) {
      case 'bold':
        typingBold = turnOn;
        break;
      case 'italic':
        typingItalic = turnOn;
        break;
      case 'underline':
        typingUnderline = turnOn;
        break;
    }
    notifyListeners();
  }

  void _adjustSpansForTextDiff(String oldText, String newText) {
    final oldLen = oldText.length;
    final newLen = newText.length;

    int prefix = 0;
    while (prefix < oldLen &&
        prefix < newLen &&
        oldText.codeUnitAt(prefix) == newText.codeUnitAt(prefix)) {
      prefix++;
    }

    int oldSuffix = oldLen;
    int newSuffix = newLen;
    while (oldSuffix > prefix &&
        newSuffix > prefix &&
        oldText.codeUnitAt(oldSuffix - 1) ==
            newText.codeUnitAt(newSuffix - 1)) {
      oldSuffix--;
      newSuffix--;
    }

    final deletedCount = oldSuffix - prefix;
    final insertedCount = newSuffix - prefix;
    final delta = insertedCount - deletedCount;

    final List<InlineStyleSpan> next = [];
    for (final s in _spans) {
      if (s.end <= prefix) {
        next.add(s);
      } else if (s.start >= oldSuffix) {
        next.add(s.copyWith(start: s.start + delta, end: s.end + delta));
      } else {
        // Beririsan dengan rentang perubahan
        if (s.start < prefix) {
          next.add(s.copyWith(start: s.start, end: prefix));
        }
        if (s.end > oldSuffix) {
          next.add(s.copyWith(start: newSuffix, end: s.end + delta));
        }
      }
    }

    if (insertedCount > 0 && (typingBold || typingItalic || typingUnderline)) {
      next.add(InlineStyleSpan(
        start: prefix,
        end: newSuffix,
        bold: typingBold,
        italic: typingItalic,
        underline: typingUnderline,
      ));
    }

    _spans = _normalizeSpans(next, newLen);
  }

  List<InlineStyleSpan> _normalizeSpans(
      List<InlineStyleSpan> raw, int textLen) {
    if (textLen <= 0 || raw.isEmpty) return [];
    final boldArr = List<bool>.filled(textLen, false);
    final italicArr = List<bool>.filled(textLen, false);
    final underlineArr = List<bool>.filled(textLen, false);

    for (final s in raw) {
      final a = s.start.clamp(0, textLen);
      final b = s.end.clamp(0, textLen);
      for (int i = a; i < b; i++) {
        if (s.bold) boldArr[i] = true;
        if (s.italic) italicArr[i] = true;
        if (s.underline) underlineArr[i] = true;
      }
    }
    return _compressArrays(boldArr, italicArr, underlineArr);
  }

  List<InlineStyleSpan> _compressArrays(
    List<bool> boldArr,
    List<bool> italicArr,
    List<bool> underlineArr,
  ) {
    final len = boldArr.length;
    final List<InlineStyleSpan> result = [];
    int i = 0;
    while (i < len) {
      final b = boldArr[i];
      final it = italicArr[i];
      final u = underlineArr[i];
      if (!b && !it && !u) {
        i++;
        continue;
      }
      int j = i + 1;
      while (j < len &&
          boldArr[j] == b &&
          italicArr[j] == it &&
          underlineArr[j] == u) {
        j++;
      }
      result.add(InlineStyleSpan(
        start: i,
        end: j,
        bold: b,
        italic: it,
        underline: u,
      ));
      i = j;
    }
    return result;
  }

  /// Memisahkan teks & span saat pengguna menekan Enter pada [splitAt].
  ({
    String leftText,
    List<InlineStyleSpan> leftSpans,
    String rightText,
    List<InlineStyleSpan> rightSpans,
  }) splitAtOffset(int splitAt, {int skipChars = 1}) {
    final len = text.length;
    final leftEnd = splitAt.clamp(0, len);
    final rightStart = (splitAt + skipChars).clamp(0, len);

    final leftText = text.substring(0, leftEnd);
    final rightText = text.substring(rightStart);

    final List<InlineStyleSpan> leftSpans = [];
    final List<InlineStyleSpan> rightSpans = [];

    for (final s in _spans) {
      if (s.start < leftEnd) {
        final e = s.end < leftEnd ? s.end : leftEnd;
        if (e > s.start) {
          leftSpans.add(s.copyWith(start: s.start, end: e));
        }
      }
      if (s.end > rightStart) {
        final st = s.start > rightStart ? s.start : rightStart;
        if (s.end > st) {
          rightSpans.add(
            s.copyWith(start: st - rightStart, end: s.end - rightStart),
          );
        }
      }
    }

    return (
      leftText: leftText,
      leftSpans: leftSpans,
      rightText: rightText,
      rightSpans: rightSpans,
    );
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final baseStyle = style ?? const TextStyle();
    final t = text;

    TextDecoration? combineDeco(bool underline) {
      if (underline && isStrikethrough) {
        return TextDecoration.combine([
          TextDecoration.underline,
          TextDecoration.lineThrough,
        ]);
      }
      if (underline) return TextDecoration.underline;
      if (isStrikethrough) return TextDecoration.lineThrough;
      return baseStyle.decoration;
    }

    if (t.isEmpty || _spans.isEmpty) {
      return TextSpan(
        text: t,
        style: baseStyle.copyWith(decoration: combineDeco(false)),
      );
    }

    final List<InlineSpan> children = [];
    int cursor = 0;

    for (final s in _spans) {
      final start = s.start.clamp(0, t.length);
      final end = s.end.clamp(0, t.length);
      if (start >= end) continue;

      if (start > cursor) {
        children.add(TextSpan(
          text: t.substring(cursor, start),
          style: baseStyle.copyWith(decoration: combineDeco(false)),
        ));
      }

      children.add(TextSpan(
        text: t.substring(start, end),
        style: baseStyle.copyWith(
          fontWeight: s.bold ? FontWeight.w700 : baseStyle.fontWeight,
          fontStyle: s.italic ? FontStyle.italic : baseStyle.fontStyle,
          decoration: combineDeco(s.underline),
        ),
      ));
      cursor = end;
    }

    if (cursor < t.length) {
      children.add(TextSpan(
        text: t.substring(cursor),
        style: baseStyle.copyWith(decoration: combineDeco(false)),
      ));
    }

    return TextSpan(style: baseStyle, children: children);
  }
}

class _EditorSnapshot {
  final String title;
  final List<NoteBlock> blocks;
  final int activeBlockIndex;

  const _EditorSnapshot({
    required this.title,
    required this.blocks,
    required this.activeBlockIndex,
  });
}

class NoteEditorPage extends StatefulWidget {
  final KajianNote? note;
  final String? initialTitle;
  final String initialCategory;
  final Future<void> Function({
    String? id,
    required String title,
    required String content,
    required String category,
  })? onSaveOverride;

  const NoteEditorPage({
    super.key,
    this.note,
    this.initialTitle,
    this.initialCategory = '',
    this.onSaveOverride,
  });

  @override
  State<NoteEditorPage> createState() => _NoteEditorPageState();
}

class _NoteEditorPageState extends State<NoteEditorPage> {
  static const Color _bgDark = Color(0xFF1A1C19);
  static const Color _cardDark = Color(0xFF242822);
  static const Color _sageAccent = Color(0xFF8FA38A);
  static const Color _textPrimaryDark = Color(0xFFF4F6F4);
  static const Color _textMutedDark = Color(0xFF9EA59B);

  final NotesService _notesService = NotesService();
  final AppSettings _settings = AppSettings();

  late final TextEditingController _titleController;
  final FocusNode _titleFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  String? _noteId;
  late String _selectedCategory;
  late DateTime _lastEditedAt;

  final List<NoteBlock> _blocks = [];
  final Map<String, _StyledBlockTextController> _blockControllers = {};
  final Map<String, FocusNode> _blockFocusNodes = {};

  int _activeBlockIndex = 0;
  bool _isEditing = false;
  bool _showFormatPanel = false;
  bool _isSaving = false;
  bool _isClosing = false;
  bool _hasUnsavedChanges = false;
  bool _isRestoringSnapshot = false;
  int _idSeq = 0;

  final List<_EditorSnapshot> _undoStack = [];
  final List<_EditorSnapshot> _redoStack = [];
  Timer? _autoSaveTimer;
  Timer? _typingSnapshotTimer;

  String _nextBlockId() =>
      'blk_${DateTime.now().microsecondsSinceEpoch}_${_idSeq++}';

  @override
  void initState() {
    super.initState();
    _noteId = widget.note?.id;
    _selectedCategory = widget.note?.category ?? widget.initialCategory;
    _lastEditedAt = widget.note?.updatedAt ?? DateTime.now();

    _titleController = TextEditingController(
      text: widget.note?.title ?? widget.initialTitle ?? '',
    );
    _titleFocusNode.addListener(_onFocusChanged);
    _titleController.addListener(_onTitleChanged);

    final initialBlocks = widget.note != null
        ? widget.note!.effectiveBlocks
        : [
            NoteBlock(
              id: _nextBlockId(),
              type: NoteBlockType.paragraph,
              text: '',
            ),
          ];

    for (final b in initialBlocks) {
      _blocks.add(b);
      if (b.type != NoteBlockType.ayah) {
        _ensureBlockResources(b);
      }
    }
    if (_blocks.isEmpty) {
      final first = NoteBlock(id: _nextBlockId());
      _blocks.add(first);
      _ensureBlockResources(first);
    }
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    _typingSnapshotTimer?.cancel();
    _titleFocusNode.removeListener(_onFocusChanged);
    _titleController.removeListener(_onTitleChanged);
    _titleController.dispose();
    _titleFocusNode.dispose();
    _scrollController.dispose();
    for (final c in _blockControllers.values) {
      c.dispose();
    }
    for (final f in _blockFocusNodes.values) {
      f.dispose();
    }
    super.dispose();
  }

  _StyledBlockTextController _ensureBlockResources(NoteBlock block) {
    final existing = _blockControllers[block.id];
    if (existing != null) {
      existing.isStrikethrough =
          block.type == NoteBlockType.checklist && block.checked;
      return existing;
    }

    final ctrl = _StyledBlockTextController(
      text: block.text,
      spans: block.spans,
      isStrikethrough: block.type == NoteBlockType.checklist && block.checked,
    );
    ctrl.addListener(() {
      if (!_isRestoringSnapshot && mounted) {
        setState(() {});
      }
    });
    _blockControllers[block.id] = ctrl;

    final focus = FocusNode(
      onKeyEvent: (node, event) => _handleBlockKeyEvent(block.id, event),
    );
    focus.addListener(() {
      if (focus.hasFocus) {
        final idx = _blocks.indexWhere((b) => b.id == block.id);
        if (idx >= 0 && mounted) {
          setState(() {
            _activeBlockIndex = idx;
            _isEditing = true;
          });
        }
      } else {
        _onFocusChanged();
      }
    });
    _blockFocusNodes[block.id] = focus;
    return ctrl;
  }

  void _onFocusChanged() {
    if (!mounted) return;
    final anyFocused = _titleFocusNode.hasFocus ||
        _blockFocusNodes.values.any((f) => f.hasFocus);
    if (anyFocused != _isEditing) {
      setState(() => _isEditing = anyFocused);
    }
  }

  void _onTitleChanged() {
    if (_isRestoringSnapshot) return;
    _markDirtyAndScheduleTypingSnapshot();
  }

  void _syncModelFromControllers() {
    for (int i = 0; i < _blocks.length; i++) {
      final b = _blocks[i];
      if (b.type == NoteBlockType.ayah) continue;
      final ctrl = _blockControllers[b.id];
      if (ctrl != null) {
        _blocks[i] = b.copyWith(text: ctrl.text, spans: ctrl.spans);
      }
    }
  }

  _EditorSnapshot _captureSnapshot() {
    _syncModelFromControllers();
    return _EditorSnapshot(
      title: _titleController.text,
      blocks: _blocks.map((b) => b.copyWith()).toList(),
      activeBlockIndex: _activeBlockIndex.clamp(0, _blocks.length - 1),
    );
  }

  void _pushUndoSnapshot() {
    if (_isRestoringSnapshot) return;
    _typingSnapshotTimer?.cancel();
    _undoStack.add(_captureSnapshot());
    if (_undoStack.length > 60) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
  }

  void _markDirtyAndScheduleTypingSnapshot() {
    _hasUnsavedChanges = true;
    _lastEditedAt = DateTime.now();

    // Simpan snapshot awal sebelum burst ketikan
    if (_typingSnapshotTimer == null || !_typingSnapshotTimer!.isActive) {
      _undoStack.add(_captureSnapshot());
      if (_undoStack.length > 60) _undoStack.removeAt(0);
      _redoStack.clear();
    }
    _typingSnapshotTimer?.cancel();
    _typingSnapshotTimer = Timer(const Duration(milliseconds: 650), () {});

    _scheduleAutoSave();
  }

  void _scheduleAutoSave() {
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(milliseconds: 1000), () {
      if (mounted && _hasUnsavedChanges) {
        _persistNote(silent: true);
      }
    });
  }

  void _restoreSnapshot(_EditorSnapshot snap) {
    _isRestoringSnapshot = true;
    try {
      _titleController.text = snap.title;
      _titleController.selection =
          TextSelection.collapsed(offset: snap.title.length);

      // Bersihkan controller yang sudah tidak dipakai
      final keepIds = snap.blocks.map((b) => b.id).toSet();
      final deadIds =
          _blockControllers.keys.where((id) => !keepIds.contains(id)).toList();
      for (final id in deadIds) {
        _blockControllers.remove(id)?.dispose();
        _blockFocusNodes.remove(id)?.dispose();
      }

      _blocks
        ..clear()
        ..addAll(snap.blocks.map((b) => b.copyWith()));

      for (final b in _blocks) {
        if (b.type != NoteBlockType.ayah) {
          final ctrl = _ensureBlockResources(b);
          ctrl.isStrikethrough =
              b.type == NoteBlockType.checklist && b.checked;
          ctrl.replaceContent(b.text, b.spans);
        }
      }

      _activeBlockIndex = snap.activeBlockIndex.clamp(0, _blocks.length - 1);
      _hasUnsavedChanges = true;
      _lastEditedAt = DateTime.now();
    } finally {
      _isRestoringSnapshot = false;
    }

    if (mounted) {
      setState(() {});
      _focusBlockAt(_activeBlockIndex);
    }
    _scheduleAutoSave();
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    if (_settings.hapticEnabled) AppHaptics.selection();
    _redoStack.add(_captureSnapshot());
    final prev = _undoStack.removeLast();
    _restoreSnapshot(prev);
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    if (_settings.hapticEnabled) AppHaptics.selection();
    _undoStack.add(_captureSnapshot());
    final next = _redoStack.removeLast();
    _restoreSnapshot(next);
  }

  void _focusBlockAt(int index, {int? cursorOffset}) {
    if (index < 0 || index >= _blocks.length) return;
    final b = _blocks[index];
    if (b.type == NoteBlockType.ayah) return;
    final ctrl = _ensureBlockResources(b);
    final focus = _blockFocusNodes[b.id];
    setState(() {
      _activeBlockIndex = index;
      _isEditing = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      focus?.requestFocus();
      final pos = (cursorOffset ?? ctrl.text.length).clamp(0, ctrl.text.length);
      ctrl.selection = TextSelection.collapsed(offset: pos);
    });
  }

  void _focusLastBlockOrAppend() {
    if (_blocks.isEmpty) {
      final b = NoteBlock(id: _nextBlockId());
      _blocks.add(b);
      _ensureBlockResources(b);
      setState(() {});
      _focusBlockAt(0);
      return;
    }

    final lastIdx = _blocks.length - 1;
    if (_blocks[lastIdx].type == NoteBlockType.ayah) {
      _pushUndoSnapshot();
      final newBlock = NoteBlock(id: _nextBlockId());
      setState(() {
        _blocks.add(newBlock);
        _ensureBlockResources(newBlock);
      });
      _focusBlockAt(_blocks.length - 1);
    } else {
      _focusBlockAt(lastIdx);
    }
  }

  KeyEventResult _handleBlockKeyEvent(String blockId, KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.backspace) {
      return KeyEventResult.ignored;
    }

    final idx = _blocks.indexWhere((b) => b.id == blockId);
    if (idx < 0) return KeyEventResult.ignored;
    final block = _blocks[idx];
    final ctrl = _blockControllers[blockId];
    if (ctrl == null) return KeyEventResult.ignored;

    final sel = ctrl.selection;
    final atStart = sel.isValid && sel.isCollapsed && sel.start == 0;

    // 1. Backspace pada blok list/heading kosong -> ubah kembali ke paragraf biasa
    if (ctrl.text.isEmpty && block.type != NoteBlockType.paragraph) {
      _pushUndoSnapshot();
      setState(() {
        _blocks[idx] = block.copyWith(
          type: NoteBlockType.paragraph,
          checked: false,
        );
        ctrl.isStrikethrough = false;
      });
      _hasUnsavedChanges = true;
      _scheduleAutoSave();
      return KeyEventResult.handled;
    }

    // 2. Backspace di awal paragraf (idx > 0) -> gabungkan dengan blok teks sebelumnya
    if (atStart && idx > 0) {
      final prev = _blocks[idx - 1];
      if (prev.type == NoteBlockType.ayah) {
        if (ctrl.text.isEmpty) {
          _pushUndoSnapshot();
          setState(() {
            _blocks.removeAt(idx);
            _blockControllers.remove(blockId)?.dispose();
            _blockFocusNodes.remove(blockId)?.dispose();
          });
          _hasUnsavedChanges = true;
          _scheduleAutoSave();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      }

      final prevCtrl = _blockControllers[prev.id];
      if (prevCtrl != null) {
        _pushUndoSnapshot();
        final prevLen = prevCtrl.text.length;
        final mergedText = prevCtrl.text + ctrl.text;
        final shiftedSpans = ctrl.spans
            .map((s) => s.copyWith(
                  start: s.start + prevLen,
                  end: s.end + prevLen,
                ))
            .toList();
        final mergedSpans = [...prevCtrl.spans, ...shiftedSpans];

        prevCtrl.replaceContent(
          mergedText,
          mergedSpans,
          newSelection: TextSelection.collapsed(offset: prevLen),
        );
        setState(() {
          _blocks[idx - 1] =
              prev.copyWith(text: mergedText, spans: mergedSpans);
          _blocks.removeAt(idx);
          _blockControllers.remove(blockId)?.dispose();
          _blockFocusNodes.remove(blockId)?.dispose();
          _activeBlockIndex = idx - 1;
        });
        _focusBlockAt(idx - 1, cursorOffset: prevLen);
        _hasUnsavedChanges = true;
        _scheduleAutoSave();
        return KeyEventResult.handled;
      }
    }

    return KeyEventResult.ignored;
  }

  void _onBlockTextChanged(int index, String newValue) {
    if (_isRestoringSnapshot || index < 0 || index >= _blocks.length) return;
    final block = _blocks[index];
    final ctrl = _blockControllers[block.id];
    if (ctrl == null) return;

    // Deteksi penekanan Enter ('\n') untuk membuat blok baru ala Apple Notes
    final newlineIdx = newValue.indexOf('\n');
    if (newlineIdx >= 0) {
      _handleEnterInBlock(index, newlineIdx);
      return;
    }

    _blocks[index] = block.copyWith(text: newValue, spans: ctrl.spans);
    _markDirtyAndScheduleTypingSnapshot();
  }

  void _handleEnterInBlock(int index, int newlineIdx) {
    final block = _blocks[index];
    final ctrl = _blockControllers[block.id];
    if (ctrl == null) return;

    _pushUndoSnapshot();

    final split = ctrl.splitAtOffset(newlineIdx, skipChars: 1);
    final isListBlock = block.type == NoteBlockType.checklist ||
        block.type == NoteBlockType.bullet ||
        block.type == NoteBlockType.numbered;

    // Enter pada baris checklist/bullet/numbered yang masih kosong -> kembali ke paragraf biasa
    if (isListBlock &&
        split.leftText.trim().isEmpty &&
        split.rightText.trim().isEmpty) {
      ctrl.isStrikethrough = false;
      ctrl.replaceContent('', const [],
          newSelection: const TextSelection.collapsed(offset: 0));
      setState(() {
        _blocks[index] = block.copyWith(
          type: NoteBlockType.paragraph,
          text: '',
          spans: const [],
          checked: false,
        );
      });
      _hasUnsavedChanges = true;
      _scheduleAutoSave();
      return;
    }

    // Perbarui blok saat ini dengan bagian kiri sebelum Enter
    ctrl.replaceContent(
      split.leftText,
      split.leftSpans,
      newSelection: TextSelection.collapsed(offset: split.leftText.length),
    );
    _blocks[index] = block.copyWith(
      text: split.leftText,
      spans: split.leftSpans,
    );

    // Tentukan tipe blok baru: checklist/bullet/numbered berlanjut; heading/subheading -> paragraph
    final nextType = isListBlock ? block.type : NoteBlockType.paragraph;
    final newBlock = NoteBlock(
      id: _nextBlockId(),
      type: nextType,
      text: split.rightText,
      spans: split.rightSpans,
      checked: false,
    );

    setState(() {
      _blocks.insert(index + 1, newBlock);
      _ensureBlockResources(newBlock);
      _activeBlockIndex = index + 1;
    });

    _focusBlockAt(index + 1, cursorOffset: 0);
    _hasUnsavedChanges = true;
    _scheduleAutoSave();
  }

  // ─── FORMAT & BLOK ACTIONS ───────────────────────────────────────────────────

  _StyledBlockTextController? get _activeController {
    if (_activeBlockIndex < 0 || _activeBlockIndex >= _blocks.length) {
      return null;
    }
    final b = _blocks[_activeBlockIndex];
    if (b.type == NoteBlockType.ayah) return null;
    return _blockControllers[b.id];
  }

  NoteBlock? get _activeBlock {
    if (_activeBlockIndex < 0 || _activeBlockIndex >= _blocks.length) {
      return null;
    }
    return _blocks[_activeBlockIndex];
  }

  void _setActiveBlockType(NoteBlockType targetType) {
    if (_settings.hapticEnabled) AppHaptics.selection();
    if (_blocks.isEmpty) return;

    int idx = _activeBlockIndex.clamp(0, _blocks.length - 1);
    if (_blocks[idx].type == NoteBlockType.ayah) {
      _pushUndoSnapshot();
      final newBlock = NoteBlock(id: _nextBlockId(), type: targetType);
      setState(() {
        _blocks.insert(idx + 1, newBlock);
        _ensureBlockResources(newBlock);
        _activeBlockIndex = idx + 1;
      });
      _focusBlockAt(idx + 1);
      _hasUnsavedChanges = true;
      _scheduleAutoSave();
      return;
    }

    final current = _blocks[idx];
    final nextType = current.type == targetType &&
            (targetType == NoteBlockType.checklist ||
                targetType == NoteBlockType.bullet ||
                targetType == NoteBlockType.numbered)
        ? NoteBlockType.paragraph
        : targetType;

    _pushUndoSnapshot();
    final ctrl = _ensureBlockResources(current);
    final nextChecked =
        nextType == NoteBlockType.checklist ? current.checked : false;
    ctrl.isStrikethrough =
        nextType == NoteBlockType.checklist && nextChecked;

    setState(() {
      _blocks[idx] = current.copyWith(
        type: nextType,
        checked: nextChecked,
        text: ctrl.text,
        spans: ctrl.spans,
      );
    });
    _blockFocusNodes[current.id]?.requestFocus();
    _hasUnsavedChanges = true;
    _scheduleAutoSave();
  }

  void _toggleInlineStyle(String attr) {
    if (_settings.hapticEnabled) AppHaptics.selection();
    final ctrl = _activeController;
    if (ctrl == null) {
      _focusLastBlockOrAppend();
      return;
    }
    _pushUndoSnapshot();
    ctrl.toggleInlineAttribute(attr);
    final idx = _activeBlockIndex;
    if (idx >= 0 && idx < _blocks.length) {
      _blocks[idx] = _blocks[idx].copyWith(text: ctrl.text, spans: ctrl.spans);
    }
    setState(() {});
    _blockFocusNodes[_blocks[idx].id]?.requestFocus();
    _hasUnsavedChanges = true;
    _scheduleAutoSave();
  }

  void _toggleChecklistItem(int index) {
    if (index < 0 || index >= _blocks.length) return;
    final b = _blocks[index];
    if (b.type != NoteBlockType.checklist) return;

    if (_settings.hapticEnabled) AppHaptics.light();
    _pushUndoSnapshot();

    final nextChecked = !b.checked;
    final ctrl = _blockControllers[b.id];
    if (ctrl != null) {
      ctrl.isStrikethrough = nextChecked;
    }
    setState(() {
      _blocks[index] = b.copyWith(checked: nextChecked);
    });
    _hasUnsavedChanges = true;
    _scheduleAutoSave();
  }

  void _insertAyahBlock({
    required int surahNumber,
    required String surahName,
    required int ayahNumber,
    required String arabic,
    required String translation,
  }) {
    _pushUndoSnapshot();
    _syncModelFromControllers();

    final ayahBlock = NoteBlock(
      id: _nextBlockId(),
      type: NoteBlockType.ayah,
      surahNumber: surahNumber,
      surahName: surahName,
      ayahNumber: ayahNumber,
      arabic: arabic,
      translation: translation,
    );

    final insertAfter = _activeBlockIndex.clamp(0, _blocks.length - 1);
    final current = _blocks[insertAfter];
    final currentIsEmptyParagraph = current.type == NoteBlockType.paragraph &&
        current.text.trim().isEmpty;

    int ayahIndex;
    if (currentIsEmptyParagraph) {
      _blockControllers.remove(current.id)?.dispose();
      _blockFocusNodes.remove(current.id)?.dispose();
      _blocks[insertAfter] = ayahBlock;
      ayahIndex = insertAfter;
    } else {
      _blocks.insert(insertAfter + 1, ayahBlock);
      ayahIndex = insertAfter + 1;
    }

    // Pastikan selalu ada blok paragraf siap ketik tepat di bawah kutipan ayat
    int nextFocusIndex = ayahIndex + 1;
    if (nextFocusIndex >= _blocks.length ||
        _blocks[nextFocusIndex].type == NoteBlockType.ayah) {
      final afterBlock = NoteBlock(id: _nextBlockId());
      _blocks.insert(nextFocusIndex, afterBlock);
      _ensureBlockResources(afterBlock);
    }

    setState(() {
      _activeBlockIndex = nextFocusIndex;
    });
    _focusBlockAt(nextFocusIndex, cursorOffset: 0);
    _hasUnsavedChanges = true;
    _scheduleAutoSave();
  }

  void _removeBlockAt(int index) {
    if (index < 0 || index >= _blocks.length) return;
    if (_settings.hapticEnabled) AppHaptics.light();
    _pushUndoSnapshot();

    final removed = _blocks[index];
    setState(() {
      _blocks.removeAt(index);
      _blockControllers.remove(removed.id)?.dispose();
      _blockFocusNodes.remove(removed.id)?.dispose();
      if (_blocks.isEmpty) {
        final fallback = NoteBlock(id: _nextBlockId());
        _blocks.add(fallback);
        _ensureBlockResources(fallback);
      }
      _activeBlockIndex = _activeBlockIndex.clamp(0, _blocks.length - 1);
    });
    _hasUnsavedChanges = true;
    _scheduleAutoSave();
  }

  // ─── SIMPAN CATATAN ──────────────────────────────────────────────────────────

  bool _isNoteEmpty() {
    _syncModelFromControllers();
    if (_titleController.text.trim().isNotEmpty) return false;
    for (final b in _blocks) {
      if (b.type == NoteBlockType.ayah) return false;
      if (b.text.trim().isNotEmpty) return false;
    }
    return true;
  }

  Future<void> _persistNote({bool silent = false}) async {
    if (_isSaving) return;
    if (_isNoteEmpty()) {
      _hasUnsavedChanges = false;
      return;
    }

    _syncModelFromControllers();
    final title = _titleController.text.trim();
    final plain = NoteBlock.toPlainText(_blocks);
    final snapshotBlocks = _blocks.map((b) => b.copyWith()).toList();

    _isSaving = true;
    try {
      if (widget.onSaveOverride != null) {
        await widget.onSaveOverride!(
          id: _noteId,
          title: title,
          content: plain,
          category: _selectedCategory,
        );
      } else {
        final saved = await _notesService.saveNote(
          id: _noteId,
          title: title,
          content: plain,
          plainText: plain,
          blocks: snapshotBlocks,
          category: _selectedCategory,
        );
        _noteId = saved.id;
      }
      _hasUnsavedChanges = false;
      _lastEditedAt = DateTime.now();
    } catch (e) {
      debugPrint('[NoteEditorPage] save error: $e');
    } finally {
      _isSaving = false;
      if (!silent && mounted) setState(() {});
    }
  }

  Future<void> _closeAndSave() async {
    if (_isClosing) return;
    _isClosing = true;
    _autoSaveTimer?.cancel();
    FocusManager.instance.primaryFocus?.unfocus();
    await _persistNote(silent: true);
    if (mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _handleDone() async {
    if (_settings.hapticEnabled) AppHaptics.light();
    await _closeAndSave();
  }

  Future<void> _handleBack() async {
    if (_settings.hapticEnabled) AppHaptics.light();
    await _closeAndSave();
  }

  // ─── TIMESTAMP FORMATTER ─────────────────────────────────────────────────────

  String _formatTimestamp(DateTime dt) {
    final now = DateTime.now();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');

    final isToday =
        dt.year == now.year && dt.month == now.month && dt.day == now.day;
    if (isToday) return 'Hari ini, $hh:$mm';

    final yesterday = now.subtract(const Duration(days: 1));
    final isYesterday = dt.year == yesterday.year &&
        dt.month == yesterday.month &&
        dt.day == yesterday.day;
    if (isYesterday) return 'Kemarin, $hh:$mm';

    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}, $hh:$mm';
  }

  int _numberedIndexFor(int index) {
    int count = 1;
    for (int i = index - 1; i >= 0; i--) {
      if (_blocks[i].type == NoteBlockType.numbered) {
        count++;
      } else {
        break;
      }
    }
    return count;
  }

  // ─── BUILD ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = _settings.isDarkMode;
    final bg = isDark ? _bgDark : _settings.bgColor;
    final cardBg = isDark ? _cardDark : _settings.surfaceColor;
    final textColor = isDark ? _textPrimaryDark : _settings.textColor;
    final mutedColor = isDark ? _textMutedDark : _settings.mutedTextColor;
    final accent = _sageAccent;

    final canUndo = _undoStack.isNotEmpty;
    final canRedo = _redoStack.isNotEmpty;
    final showUndoRedo = _isEditing || canUndo || canRedo;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _closeAndSave();
      },
      child: Scaffold(
        backgroundColor: bg,
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: bg,
          foregroundColor: textColor,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          titleSpacing: 6,
          title: Row(
            children: [
              // Kiri: < Catatan
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: _handleBack,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.chevron_left_rounded,
                        size: 26,
                        color: accent,
                      ),
                      Text(
                        'Catatan',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              // Kanan: Undo, Redo, Selesai
              if (showUndoRedo) ...[
                IconButton(
                  tooltip: 'Urungkan',
                  icon: Icon(
                    Icons.undo_rounded,
                    size: 21,
                    color: canUndo
                        ? textColor.withValues(alpha: 0.88)
                        : mutedColor.withValues(alpha: 0.35),
                  ),
                  onPressed: canUndo ? _undo : null,
                ),
                IconButton(
                  tooltip: 'Ulangi',
                  icon: Icon(
                    Icons.redo_rounded,
                    size: 21,
                    color: canRedo
                        ? textColor.withValues(alpha: 0.88)
                        : mutedColor.withValues(alpha: 0.35),
                  ),
                  onPressed: canRedo ? _redo : null,
                ),
              ],
              TextButton(
                onPressed: _handleDone,
                style: TextButton.styleFrom(
                  foregroundColor: accent,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: Text(
                  'Selesai',
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        body: Column(
          children: [
            // Area Editor Utama (Timestamp + Judul + Daftar Blok + Tap-Anywhere Canvas)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _focusLastBlockOrAppend,
                child: SingleChildScrollView(
                  controller: _scrollController,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Timestamp halus terpusat di bawah AppBar
                      Center(
                        child: Text(
                          _formatTimestamp(_lastEditedAt),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                            color: mutedColor.withValues(alpha: 0.72),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Field Judul Besar & Tegas (25sp, bold)
                      TextField(
                        controller: _titleController,
                        focusNode: _titleFocusNode,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.sentences,
                        maxLines: null,
                        onSubmitted: (_) => _focusBlockAt(0, cursorOffset: 0),
                        style: TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                          height: 1.25,
                          color: textColor,
                        ),
                        cursorColor: accent,
                        decoration: InputDecoration(
                          hintText: 'Judul',
                          hintStyle: TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w700,
                            color: mutedColor.withValues(alpha: 0.42),
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.only(bottom: 12),
                        ),
                      ),

                      // Daftar Blok Terstruktur
                      for (int i = 0; i < _blocks.length; i++)
                        _buildBlockWidget(
                          index: i,
                          block: _blocks[i],
                          textColor: textColor,
                          mutedColor: mutedColor,
                          cardBg: cardBg,
                          accent: accent,
                        ),

                      // Ruang kosong yang bisa diketuk untuk fokus ke baris terakhir
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _focusLastBlockOrAppend,
                        child: const SizedBox(height: 220),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Panel Format Teks (muncul saat `Aa` ditekan)
            if (_showFormatPanel)
              _buildFormatTextPanel(
                bg: cardBg,
                textColor: textColor,
                mutedColor: mutedColor,
                accent: accent,
              ),

            // Toolbar Bawah Ringkas di Atas Keyboard (Tanpa Tombol `B` Duplikat)
            _buildBottomToolbar(
              bg: cardBg,
              textColor: textColor,
              mutedColor: mutedColor,
              accent: accent,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBlockWidget({
    required int index,
    required NoteBlock block,
    required Color textColor,
    required Color mutedColor,
    required Color cardBg,
    required Color accent,
  }) {
    if (block.type == NoteBlockType.ayah) {
      return _buildAyahQuoteCard(
        index: index,
        block: block,
        cardBg: cardBg,
        textColor: textColor,
        mutedColor: mutedColor,
        accent: accent,
      );
    }

    final ctrl = _ensureBlockResources(block);
    final focus = _blockFocusNodes[block.id]!;

    final double fontSize = switch (block.type) {
      NoteBlockType.heading => 21.0,
      NoteBlockType.subheading => 18.5,
      _ => 16.0,
    };
    final FontWeight fontWeight = switch (block.type) {
      NoteBlockType.heading => FontWeight.w700,
      NoteBlockType.subheading => FontWeight.w700,
      _ => FontWeight.w400,
    };
    final bool isChecked =
        block.type == NoteBlockType.checklist && block.checked;

    final field = TextField(
      key: ValueKey('field_${block.id}'),
      controller: ctrl,
      focusNode: focus,
      keyboardType: TextInputType.multiline,
      textInputAction: TextInputAction.newline,
      textCapitalization: TextCapitalization.sentences,
      maxLines: null,
      cursorColor: accent,
      onChanged: (val) => _onBlockTextChanged(index, val),
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: fontWeight,
        height: 1.55,
        color: isChecked ? mutedColor.withValues(alpha: 0.55) : textColor,
      ),
      decoration: InputDecoration(
        hintText: index == 0 && _blocks.length == 1
            ? 'Mulai menulis...'
            : null,
        hintStyle: TextStyle(
          fontSize: 16,
          color: mutedColor.withValues(alpha: 0.42),
        ),
        border: InputBorder.none,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 5),
      ),
    );

    switch (block.type) {
      case NoteBlockType.checklist:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _toggleChecklistItem(index),
                child: Padding(
                  padding: const EdgeInsets.only(top: 5, right: 10, bottom: 4),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 21,
                    height: 21,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isChecked ? accent : Colors.transparent,
                      border: Border.all(
                        color: isChecked
                            ? accent
                            : mutedColor.withValues(alpha: 0.65),
                        width: 1.6,
                      ),
                    ),
                    child: isChecked
                        ? const Icon(
                            Icons.check_rounded,
                            size: 14,
                            color: Color(0xFF1A1C19),
                          )
                        : null,
                  ),
                ),
              ),
              Expanded(child: field),
            ],
          ),
        );

      case NoteBlockType.bullet:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 5, left: 6, right: 10),
                child: Text(
                  '•',
                  style: TextStyle(
                    fontSize: 18,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ),
              Expanded(child: field),
            ],
          ),
        );

      case NoteBlockType.numbered:
        final numLabel = '${_numberedIndexFor(index)}.';
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 2, right: 8),
                child: SizedBox(
                  width: 22,
                  child: Text(
                    numLabel,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.45,
                      fontWeight: FontWeight.w600,
                      color: accent,
                    ),
                  ),
                ),
              ),
              Expanded(child: field),
            ],
          ),
        );

      case NoteBlockType.heading:
      case NoteBlockType.subheading:
        return Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 2),
          child: field,
        );

      case NoteBlockType.paragraph:
      case NoteBlockType.ayah:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 1),
          child: field,
        );
    }
  }

  Widget _buildAyahQuoteCard({
    required int index,
    required NoteBlock block,
    required Color cardBg,
    required Color textColor,
    required Color mutedColor,
    required Color accent,
  }) {
    final surahLabel =
        'QS. ${block.surahName ?? 'Al-Qur\'an'}: ${block.ayahNumber ?? ''}';
    final arabic = (block.arabic ?? '').trim();
    final translation = (block.translation ?? '').trim();

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border(
          left: BorderSide(color: accent, width: 3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  surahLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: accent,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _removeBlockAt(index),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: mutedColor.withValues(alpha: 0.7),
                  ),
                ),
              ),
            ],
          ),
          if (arabic.isNotEmpty) ...[
            const SizedBox(height: 8),
            Directionality(
              textDirection: TextDirection.rtl,
              child: Text(
                arabic,
                textAlign: TextAlign.right,
                style: _settings.getArabicStyle(
                  fontSize: 21,
                  color: textColor,
                  height: 1.9,
                ),
              ),
            ),
          ],
          if (translation.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              translation,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: mutedColor,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ─── PANEL FORMAT TEKS (`Aa`) & TOOLBAR BAWAH ────────────────────────────────

  Widget _buildFormatTextPanel({
    required Color bg,
    required Color textColor,
    required Color mutedColor,
    required Color accent,
  }) {
    final activeType = _activeBlock?.type ?? NoteBlockType.paragraph;
    final ctrl = _activeController;
    final boldActive = ctrl?.isBoldActive ?? false;
    final italicActive = ctrl?.isItalicActive ?? false;
    final underlineActive = ctrl?.isUnderlineActive ?? false;
    final bulletActive = activeType == NoteBlockType.bullet;
    final numberedActive = activeType == NoteBlockType.numbered;

    Widget buildParaSegment(String label, NoteBlockType type, double size) {
      final selected = activeType == type;
      return Expanded(
        child: GestureDetector(
          onTap: () => _setActiveBlockType(type),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(
              color: selected
                  ? accent
                  : textColor.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                fontSize: size,
                fontWeight: FontWeight.w700,
                color: selected ? const Color(0xFF1A1C19) : textColor,
              ),
            ),
          ),
        ),
      );
    }

    Widget buildInlineBtn({
      required Widget child,
      required bool active,
      required VoidCallback onTap,
      required String tooltip,
    }) {
      return Expanded(
        child: Tooltip(
          message: tooltip,
          child: GestureDetector(
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              height: 40,
              decoration: BoxDecoration(
                color: active
                    ? accent
                    : textColor.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: DefaultTextStyle(
                style: TextStyle(
                  color: active ? const Color(0xFF1A1C19) : textColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
                child: IconTheme(
                  data: IconThemeData(
                    color: active ? const Color(0xFF1A1C19) : textColor,
                    size: 19,
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: bg,
        border: Border(
          top: BorderSide(color: textColor.withValues(alpha: 0.08), width: 0.8),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header ringkas panel
          Row(
            children: [
              Text(
                'Format Teks',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: mutedColor,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => setState(() => _showFormatPanel = false),
                child: Icon(Icons.close_rounded, size: 18, color: mutedColor),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Baris 1: Gaya Paragraf (Judul / Subjudul / Isi)
          Row(
            children: [
              buildParaSegment('Judul', NoteBlockType.heading, 15.5),
              const SizedBox(width: 8),
              buildParaSegment('Subjudul', NoteBlockType.subheading, 14),
              const SizedBox(width: 8),
              buildParaSegment('Isi', NoteBlockType.paragraph, 13.5),
            ],
          ),
          const SizedBox(height: 8),

          // Baris 2: Gaya Teks & Daftar (B, I, U, •, 1.)
          Row(
            children: [
              buildInlineBtn(
                tooltip: 'Tebal',
                active: boldActive,
                onTap: () => _toggleInlineStyle('bold'),
                child: const Text('B'),
              ),
              const SizedBox(width: 8),
              buildInlineBtn(
                tooltip: 'Miring',
                active: italicActive,
                onTap: () => _toggleInlineStyle('italic'),
                child: const Text(
                  'I',
                  style: TextStyle(fontStyle: FontStyle.italic),
                ),
              ),
              const SizedBox(width: 8),
              buildInlineBtn(
                tooltip: 'Garis Bawah',
                active: underlineActive,
                onTap: () => _toggleInlineStyle('underline'),
                child: const Text(
                  'U',
                  style: TextStyle(decoration: TextDecoration.underline),
                ),
              ),
              const SizedBox(width: 8),
              buildInlineBtn(
                tooltip: 'Daftar Poin',
                active: bulletActive,
                onTap: () => _setActiveBlockType(NoteBlockType.bullet),
                child: const Icon(Icons.format_list_bulleted_rounded),
              ),
              const SizedBox(width: 8),
              buildInlineBtn(
                tooltip: 'Daftar Bernomor',
                active: numberedActive,
                onTap: () => _setActiveBlockType(NoteBlockType.numbered),
                child: const Icon(Icons.format_list_numbered_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBottomToolbar({
    required Color bg,
    required Color textColor,
    required Color mutedColor,
    required Color accent,
  }) {
    final activeType = _activeBlock?.type ?? NoteBlockType.paragraph;
    final isChecklist = activeType == NoteBlockType.checklist;
    final isBullet = activeType == NoteBlockType.bullet;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        border: Border(
          top: BorderSide(color: textColor.withValues(alpha: 0.08), width: 0.8),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            children: [
              // 1. Aa (Format Teks)
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  if (_settings.hapticEnabled) AppHaptics.selection();
                  setState(() => _showFormatPanel = !_showFormatPanel);
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: _showFormatPanel
                        ? accent.withValues(alpha: 0.22)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Aa',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: _showFormatPanel ? accent : textColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),

              // 2. Checklist
              IconButton(
                tooltip: 'Checklist',
                icon: Icon(
                  isChecklist
                      ? Icons.check_circle_rounded
                      : Icons.check_circle_outline_rounded,
                  size: 22,
                  color: isChecklist ? accent : textColor.withValues(alpha: 0.82),
                ),
                onPressed: () => _setActiveBlockType(NoteBlockType.checklist),
              ),

              // 3. Poin (Bullet)
              IconButton(
                tooltip: 'Daftar Poin',
                icon: Icon(
                  Icons.format_list_bulleted_rounded,
                  size: 22,
                  color: isBullet ? accent : textColor.withValues(alpha: 0.82),
                ),
                onPressed: () => _setActiveBlockType(NoteBlockType.bullet),
              ),

              const Spacer(),

              // 4. Tombol Pil Sisipkan Ayat
              Material(
                color: accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(999),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _openInsertAyahSheet(
                    bg: bg,
                    textColor: textColor,
                    mutedColor: mutedColor,
                    accent: accent,
                  ),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.menu_book_rounded,
                          size: 16,
                          color: accent,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Sisipkan Ayat',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── PEMILIH SURAH & AYAT ("SISIPKAN AYAT") ──────────────────────────────────

  Future<void> _openInsertAyahSheet({
    required Color bg,
    required Color textColor,
    required Color mutedColor,
    required Color accent,
  }) async {
    if (_settings.hapticEnabled) AppHaptics.light();

    List<Map<String, dynamic>> surahList = [];
    try {
      final raw = await rootBundle.loadString('assets/list_surah.json');
      final decoded = json.decode(raw) as List<dynamic>;
      surahList = decoded.cast<Map<String, dynamic>>();
    } catch (_) {}

    if (!mounted || surahList.isEmpty) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return _AyahPickerBottomSheet(
          surahList: surahList,
          textColor: textColor,
          mutedColor: mutedColor,
          accent: accent,
          onAyahSelected: ({
            required int surahNumber,
            required String surahName,
            required int ayahNumber,
            required String arabic,
            required String translation,
          }) {
            Navigator.pop(ctx);
            _insertAyahBlock(
              surahNumber: surahNumber,
              surahName: surahName,
              ayahNumber: ayahNumber,
              arabic: arabic,
              translation: translation,
            );
          },
        );
      },
    );
  }
}

class _AyahPickerBottomSheet extends StatefulWidget {
  final List<Map<String, dynamic>> surahList;
  final Color textColor;
  final Color mutedColor;
  final Color accent;
  final void Function({
    required int surahNumber,
    required String surahName,
    required int ayahNumber,
    required String arabic,
    required String translation,
  }) onAyahSelected;

  const _AyahPickerBottomSheet({
    required this.surahList,
    required this.textColor,
    required this.mutedColor,
    required this.accent,
    required this.onAyahSelected,
  });

  @override
  State<_AyahPickerBottomSheet> createState() => _AyahPickerBottomSheetState();
}

class _AyahPickerBottomSheetState extends State<_AyahPickerBottomSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  Map<String, dynamic>? _selectedSurah;
  bool _loadingAyahs = false;
  Map<String, dynamic> _arabicMap = {};
  Map<String, dynamic> _translationMap = {};

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _selectSurah(Map<String, dynamic> surah) async {
    final surahNum = (surah['number'] as num).toInt();
    setState(() {
      _selectedSurah = surah;
      _loadingAyahs = true;
      _arabicMap = {};
      _translationMap = {};
    });

    try {
      final raw = await rootBundle.loadString('assets/surah/$surahNum.json');
      final decoded = json.decode(raw);
      final data = decoded[surahNum.toString()] as Map<String, dynamic>;
      if (mounted) {
        setState(() {
          _arabicMap = (data['text'] as Map<String, dynamic>?) ?? {};
          _translationMap =
              (data['translations']?['id']?['text'] as Map<String, dynamic>?) ??
                  {};
          _loadingAyahs = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingAyahs = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.of(context).size.height * 0.72;
    final filteredSurahs = _query.trim().isEmpty
        ? widget.surahList
        : widget.surahList.where((s) {
            final surahNumStr = s['number'].toString();
            final name = getIndonesianSurahName(
              (s['number'] as num).toInt(),
              (s['name'] ?? '').toString(),
            ).toLowerCase();
            final q = _query.trim().toLowerCase();
            return name.contains(q) || surahNumStr == q;
          }).toList();

    return SizedBox(
      height: maxH,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          18,
          20,
          MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (_selectedSurah != null)
                  GestureDetector(
                    onTap: () => setState(() => _selectedSurah = null),
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Icon(
                        Icons.arrow_back_rounded,
                        size: 20,
                        color: widget.accent,
                      ),
                    ),
                  ),
                Expanded(
                  child: Text(
                    _selectedSurah == null
                        ? 'Pilih Surah'
                        : '${_selectedSurah!['number']}. ${getIndonesianSurahName((_selectedSurah!['number'] as num).toInt(), (_selectedSurah!['name'] ?? '').toString())}',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: widget.textColor,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: widget.mutedColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (_selectedSurah == null) ...[
              TextField(
                controller: _searchCtrl,
                onChanged: (val) => setState(() => _query = val),
                style: TextStyle(color: widget.textColor, fontSize: 14),
                cursorColor: widget.accent,
                decoration: InputDecoration(
                  hintText: 'Cari surah...',
                  hintStyle: TextStyle(
                    color: widget.mutedColor.withValues(alpha: 0.65),
                    fontSize: 14,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 19,
                    color: widget.mutedColor,
                  ),
                  filled: true,
                  fillColor: widget.textColor.withValues(alpha: 0.06),
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.separated(
                  itemCount: filteredSurahs.length,
                  separatorBuilder: (_, __) => Divider(
                    height: 1,
                    color: widget.textColor.withValues(alpha: 0.06),
                  ),
                  itemBuilder: (ctx, i) {
                    final s = filteredSurahs[i];
                    final sNum = (s['number'] as num).toInt();
                    final sName = getIndonesianSurahName(
                      sNum,
                      (s['name'] ?? '').toString(),
                    );
                    final count = s['numberOfAyahs'] ?? '';
                    return ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      leading: Text(
                        sNum.toString().padLeft(2, '0'),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: widget.accent,
                        ),
                      ),
                      title: Text(
                        sName,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: widget.textColor,
                        ),
                      ),
                      trailing: Text(
                        '$count Ayat',
                        style: TextStyle(
                          fontSize: 12,
                          color: widget.mutedColor,
                        ),
                      ),
                      onTap: () => _selectSurah(s),
                    );
                  },
                ),
              ),
            ] else if (_loadingAyahs) ...[
              Expanded(
                child: Center(
                  child: CircularProgressIndicator(color: widget.accent),
                ),
              ),
            ] else ...[
              Expanded(
                child: ListView.separated(
                  itemCount: _arabicMap.length,
                  separatorBuilder: (_, __) => Divider(
                    height: 1,
                    color: widget.textColor.withValues(alpha: 0.06),
                  ),
                  itemBuilder: (ctx, i) {
                    final ayahNum = i + 1;
                    final key = ayahNum.toString();
                    final arab = (_arabicMap[key] ?? '').toString().trim();
                    final trans =
                        (_translationMap[key] ?? '').toString().trim();
                    final sNum = (_selectedSurah!['number'] as num).toInt();
                    final sName = getIndonesianSurahName(
                      sNum,
                      (_selectedSurah!['name'] ?? '').toString(),
                    );

                    return InkWell(
                      onTap: () {
                        widget.onAyahSelected(
                          surahNumber: sNum,
                          surahName: sName,
                          ayahNumber: ayahNum,
                          arabic: arab,
                          translation: trans,
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Ayat $ayahNum',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: widget.accent,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Directionality(
                              textDirection: TextDirection.rtl,
                              child: Text(
                                arab,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppSettings().getArabicStyle(
                                  fontSize: 19,
                                  color: widget.textColor,
                                  height: 1.8,
                                ),
                              ),
                            ),
                            if (trans.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                trans,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: widget.mutedColor,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
