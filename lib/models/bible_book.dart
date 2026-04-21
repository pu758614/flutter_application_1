class BibleBook {
  final String id;
  final String name;
  final int chapters;
  final String chinesesAbbr; // 信望愛 API 中文縮寫

  const BibleBook({
    required this.id,
    required this.name,
    required this.chapters,
    required this.chinesesAbbr,
  });
}
