import 'dart:convert';
import 'package:http/http.dart' as http;

class BibleVerse {
  final int sec;
  final String text;

  const BibleVerse({required this.sec, required this.text});

  factory BibleVerse.fromJson(Map<String, dynamic> json) {
    return BibleVerse(
      sec: int.tryParse(json['sec'].toString()) ?? 0,
      text: json['bible_text']?.toString() ?? '',
    );
  }
}

class BibleApiService {
  static const String _base = 'https://bible.fhl.net/json/qb.php';

  /// 取得整章經文（繁體）
  static Future<List<BibleVerse>> fetchChapter({
    required String chinesesAbbr,
    required int chapter,
    String version = 'unv',
  }) async {
    final uri = Uri.parse(_base).replace(queryParameters: {
      'chineses': chinesesAbbr,
      'chap': chapter.toString(),
      'version': version,
      'gb': '0',
    });

    final response = await http.get(uri).timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) {
      final data = json.decode(utf8.decode(response.bodyBytes));
      final records = data['record'] as List<dynamic>? ?? [];
      return records
          .map((r) => BibleVerse.fromJson(r as Map<String, dynamic>))
          .where((v) => v.text.isNotEmpty)
          .toList();
    }
    throw Exception('HTTP ${response.statusCode}');
  }
}
