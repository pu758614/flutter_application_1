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

  BibleProvider() {
    // 監聽 Auth 狀態：使用者登入時自動從 Firestore 同步
    FirebaseAuth.instance.authStateChanges().listen((user) async {
      final newUid = user?.uid;
      if (newUid != _firestoreUid) {
        _firestoreUid = newUid;
        if (newUid != null && _isLoaded) {
          await _syncFromFirestore(newUid);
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
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final dateStr = prefs.getString('start_date');
    if (dateStr != null) {
      _startDate = DateTime.tryParse(dateStr);
    } else {
      // 第一次啟動：預設今天開始
      _startDate = DateTime.now();
      await prefs.setString(
          'start_date', _startDate!.toIso8601String().split('T').first);
    }
    _targetDays = prefs.getInt('target_days') ?? 365;
    if (!prefs.containsKey('target_days')) {
      await prefs.setInt('target_days', _targetDays);
    }
    _bibleVersion = prefs.getString('bible_version') ?? 'unv';
    final list = prefs.getStringList('read_chapters') ?? [];
    _readChapters = list.toSet();
    // 載入時間戳記
    final timeList = prefs.getStringList('read_times') ?? [];
    _readTimes = {};
    for (final entry in timeList) {
      final sep = entry.lastIndexOf('|');
      if (sep < 0) continue;
      final key = entry.substring(0, sep);
      final dt = DateTime.tryParse(entry.substring(sep + 1));
      if (dt != null) _readTimes[key] = dt;
    }
    _isLoaded = true;

    // 若已登入，同步 Firestore（可能有雲端資料）
    final uid = FirebaseAuth.instance.currentUser?.uid;
    _firestoreUid = uid;
    if (uid != null) {
      await _syncFromFirestore(uid);
    } else {
      notifyListeners();
    }
  }

  // ── Firestore 同步 ────────────────────────────────────────
  /// 從 Firestore 載入，若雲端有資料則覆蓋本機；若無則上傳本機
  Future<void> _syncFromFirestore(String uid) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();

      if (!doc.exists || doc.data() == null) {
        // 雲端無資料 → 把本機資料上傳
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
      });
    } catch (_) {
      // 離線時靜默失敗，資料已儲存於本機
    }
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (_startDate != null) {
      await prefs.setString(
          'start_date', _startDate!.toIso8601String().split('T').first);
    }
    await prefs.setInt('target_days', _targetDays);
    await prefs.setString('bible_version', _bibleVersion);
    _saveToFirestore(); // fire-and-forget
  }

  Future<void> _saveReadChapters() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('read_chapters', _readChapters.toList());
    // 儲存時間戳記：格式 "bookId_chapter|ISO8601"
    final timeList = _readTimes.entries
        .map((e) => '${e.key}|${e.value.toIso8601String()}')
        .toList();
    await prefs.setStringList('read_times', timeList);
    _saveToFirestore(); // fire-and-forget
  }
}
