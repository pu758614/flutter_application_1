import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/bible_data.dart';

class BibleProvider extends ChangeNotifier {
  DateTime? _startDate;
  int _targetDays = 365;
  Set<String> _readChapters = {};
  Map<String, DateTime> _readTimes = {}; // key: bookId_chapter
  bool _isLoaded = false;
  String _bibleVersion = 'unv';

  // Firebase
  String? _firestoreUid;

  /// SharedPreferences key prefix（依帳號區分快取）
  String get _prefix => _firestoreUid != null ? '${_firestoreUid}_' : '';

  BibleProvider() {
    // 監聽 Auth 狀態：使用者登入/切換時自動同步
    FirebaseAuth.instance.authStateChanges().listen((user) async {
      final newUid = user?.uid;
      if (newUid != _firestoreUid) {
        _firestoreUid = newUid;
        if (newUid != null) {
          // 切換帳號：清空記憶體狀態，重新載入
          _clearInMemory();
          await _loadLocal();
          await _syncFromFirestore(newUid);
        } else {
          // 登出
          _clearInMemory();
          notifyListeners();
        }
      }
    });
  }

  DateTime? get startDate => _startDate;
  int get targetDays => _targetDays;
  bool get isLoaded => _isLoaded;
  bool get isConfigured => _startDate != null;
  String get bibleVersion => _bibleVersion;

  // ── 總章數 ──────────────────────────────────────────────
  int get totalOTChapters =>
      oldTestamentBooks.fold(0, (s, b) => s + b.chapters);
  int get totalNTChapters =>
      newTestamentBooks.fold(0, (s, b) => s + b.chapters);
  int get totalChapters => totalOTChapters + totalNTChapters; // 1189

  // ── 已讀天數（限縮在 0 ~ targetDays）──────────────────────
  int get daysElapsed {
    if (_startDate == null) return 0;
    final start =
        DateTime(_startDate!.year, _startDate!.month, _startDate!.day);
    final today = DateTime.now();
    final todayNorm = DateTime(today.year, today.month, today.day);
    final diff = todayNorm.difference(start).inDays + 1;
    if (diff < 0) return 0;
    return diff > _targetDays ? _targetDays : diff;
  }

  // ── 應達章數 ────────────────────────────────────────────
  int get expectedChapters {
    if (_startDate == null || _targetDays == 0) return 0;
    return (totalChapters * daysElapsed / _targetDays)
        .round()
        .clamp(0, totalChapters);
  }

  // ── 實際已讀 ────────────────────────────────────────────
  int get totalReadChapters => _readChapters.length;

  int get readOTChapters {
    final otIds = oldTestamentBooks.map((b) => b.id).toSet();
    return _readChapters.where((k) {
      final idx = k.lastIndexOf('_');
      return idx >= 0 && otIds.contains(k.substring(0, idx));
    }).length;
  }

  int get readNTChapters {
    final ntIds = newTestamentBooks.map((b) => b.id).toSet();
    return _readChapters.where((k) {
      final idx = k.lastIndexOf('_');
      return idx >= 0 && ntIds.contains(k.substring(0, idx));
    }).length;
  }

  // ── 進度比例 (0.0 ~ 1.0) ────────────────────────────────
  int get chaptersPerDay =>
      _targetDays > 0 ? (totalChapters / _targetDays).ceil() : 0;

  double get overallProgress =>
      totalChapters > 0 ? totalReadChapters / totalChapters : 0.0;
  double get expectedProgress =>
      totalChapters > 0 ? expectedChapters / totalChapters : 0.0;
  double get otProgress =>
      totalOTChapters > 0 ? readOTChapters / totalOTChapters : 0.0;
  double get ntProgress =>
      totalNTChapters > 0 ? readNTChapters / totalNTChapters : 0.0;

  // ── 查詢 ─────────────────────────────────────────────────
  bool isChapterRead(String bookId, int chapter) =>
      _readChapters.contains('${bookId}_$chapter');

  DateTime? chapterReadTime(String bookId, int chapter) =>
      _readTimes['${bookId}_$chapter'];

  int readCountForBook(String bookId) =>
      _readChapters.where((k) => k.startsWith('${bookId}_')).length;

  // ── 操作 ─────────────────────────────────────────────────
  Future<void> toggleChapter(String bookId, int chapter) async {
    final key = '${bookId}_$chapter';
    if (_readChapters.contains(key)) {
      _readChapters.remove(key);
      _readTimes.remove(key);
    } else {
      _readChapters.add(key);
      _readTimes[key] = DateTime.now();
    }
    await _saveReadChapters();
    notifyListeners();
  }

  Future<void> updateSettings({DateTime? startDate, int? targetDays, String? bibleVersion}) async {
    if (startDate != null) _startDate = startDate;
    if (targetDays != null) _targetDays = targetDays;
    if (bibleVersion != null) _bibleVersion = bibleVersion;
    await _saveSettings();
    notifyListeners();
  }

  Future<void> resetAll({
    required DateTime startDate,
    required int targetDays,
  }) async {
    _startDate = startDate;
    _targetDays = targetDays;
    _readChapters = {};
    _readTimes = {};
    await _saveSettings();
    await _saveReadChapters();
    notifyListeners();
  }

  // ── 持久化 ───────────────────────────────────────────────
  void _clearInMemory() {
    _startDate = null;
    _targetDays = 365;
    _readChapters = {};
    _readTimes = {};
    _bibleVersion = 'unv';
  }

  /// 從 SharedPreferences 載入（使用帶 uid 前綴的 key）
  Future<void> _loadLocal() async {
    final prefs = await SharedPreferences.getInstance();
    final p = _prefix;
    final dateStr = prefs.getString('${p}start_date');
    if (dateStr != null) {
      _startDate = DateTime.tryParse(dateStr);
    }
    _targetDays = prefs.getInt('${p}target_days') ?? 365;
    _bibleVersion = prefs.getString('${p}bible_version') ?? 'unv';
    final list = prefs.getStringList('${p}read_chapters') ?? [];
    _readChapters = list.toSet();
    final timeList = prefs.getStringList('${p}read_times') ?? [];
    _readTimes = {};
    for (final entry in timeList) {
      final sep = entry.lastIndexOf('|');
      if (sep < 0) continue;
      final key = entry.substring(0, sep);
      final dt = DateTime.tryParse(entry.substring(sep + 1));
      if (dt != null) _readTimes[key] = dt;
    }
  }

  Future<void> load() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    _firestoreUid = uid;
    await _loadLocal();
    _isLoaded = true;

    if (uid != null) {
      await _syncFromFirestore(uid);
    } else {
      notifyListeners();
    }
  }

  // ── Firestore 同步 ────────────────────────────────────────
  /// 從 Firestore 載入，若雲端有資料則覆蓋本機；若無則設定預設值並上傳
  Future<void> _syncFromFirestore(String uid) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get(const GetOptions(source: Source.server));

      if (!doc.exists || doc.data() == null) {
        // 雲端無資料 → 全新帳號，設定預設值
        if (_startDate == null) {
          _startDate = DateTime.now();
        }
        await _saveToFirestore();
      } else {
        final data = doc.data()!;
        _startDate = data['startDate'] != null
            ? DateTime.tryParse(data['startDate'] as String)
            : _startDate;
        _targetDays = (data['targetDays'] as num?)?.toInt() ?? _targetDays;
        _bibleVersion = data['bibleVersion'] as String? ?? _bibleVersion;

        final chaptersMap =
            (data['chapters'] as Map<String, dynamic>?) ?? {};
        _readChapters = chaptersMap.keys.toSet();
        _readTimes = {};
        for (final entry in chaptersMap.entries) {
          final val = entry.value;
          DateTime? dt;
          if (val is Timestamp) {
            dt = val.toDate();
          } else if (val is String) {
            dt = DateTime.tryParse(val);
          }
          if (dt != null) _readTimes[entry.key] = dt;
        }

        // 同步回本機快取
        await _saveSettings();
        await _saveReadChapters();
      }
    } catch (_) {
      // 離線或 Firestore 無法連線時，繼續使用本機資料
    }
    notifyListeners();
  }

  /// 將目前狀態寫入 Firestore（fire-and-forget，不 block UI）
  Future<void> _saveToFirestore() async {
    final uid = _firestoreUid;
    if (uid == null) return;
    try {
      final chaptersMap = <String, String>{};
      for (final key in _readChapters) {
        final dt = _readTimes[key] ?? DateTime.now();
        chaptersMap[key] = dt.toIso8601String();
      }
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'startDate': _startDate?.toIso8601String().split('T').first,
        'targetDays': _targetDays,
        'bibleVersion': _bibleVersion,
        'chapters': chaptersMap,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {
      // 離線時靜默失敗，資料已儲存於本機
    }
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final p = _prefix;
    if (_startDate != null) {
      await prefs.setString(
          '${p}start_date', _startDate!.toIso8601String().split('T').first);
    }
    await prefs.setInt('${p}target_days', _targetDays);
    await prefs.setString('${p}bible_version', _bibleVersion);
    _saveToFirestore(); // fire-and-forget
  }

  Future<void> _saveReadChapters() async {
    final prefs = await SharedPreferences.getInstance();
    final p = _prefix;
    await prefs.setStringList('${p}read_chapters', _readChapters.toList());
    // 儲存時間戳記：格式 "bookId_chapter|ISO8601"
    final timeList = _readTimes.entries
        .map((e) => '${e.key}|${e.value.toIso8601String()}')
        .toList();
    await prefs.setStringList('${p}read_times', timeList);
    _saveToFirestore(); // fire-and-forget
  }
}
