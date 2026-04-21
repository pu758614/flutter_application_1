import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:provider/provider.dart';
import '../models/bible_book.dart';
import '../providers/bible_provider.dart';
import '../services/bible_api_service.dart';

class ReadChapterScreen extends StatefulWidget {
  final BibleBook book;
  final int chapter;

  const ReadChapterScreen({
    super.key,
    required this.book,
    required this.chapter,
  });

  @override
  State<ReadChapterScreen> createState() => _ReadChapterScreenState();
}

class _ReadChapterScreenState extends State<ReadChapterScreen> {
  late int _chapter;
  late String _version;

  final Map<int, List<BibleVerse>> _cache = {};
  final Set<int> _loading = {};
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _chapter = widget.chapter;
    _version = context.read<BibleProvider>().bibleVersion;
    _prefetch(_chapter);
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _prefetch(int ch) {
    for (final c in [ch - 1, ch, ch + 1]) {
      if (c < 1 || c > widget.book.chapters) continue;
      if (_cache.containsKey(c) || _loading.contains(c)) continue;
      _loading.add(c);
      BibleApiService.fetchChapter(
        chinesesAbbr: widget.book.chinesesAbbr,
        chapter: c,
        version: _version,
      ).then((verses) {
        if (!mounted) return;
        setState(() {
          _cache[c] = verses;
          _loading.remove(c);
        });
      }).catchError((_) {
        if (!mounted) return;
        setState(() => _loading.remove(c));
      });
    }
  }

  void _goToChapter(int ch) {
    if (ch < 1 || ch > widget.book.chapters) return;
    setState(() => _chapter = ch);
    if (_scrollCtrl.hasClients) _scrollCtrl.jumpTo(0);
    _prefetch(ch);
  }

  void _prevChapter() => _goToChapter(_chapter - 1);
  void _nextChapter() => _goToChapter(_chapter + 1);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Consumer<BibleProvider>(
      builder: (context, provider, _) {
        final verses = _cache[_chapter];
        final isLoading = _loading.contains(_chapter);
        return Scaffold(
          appBar: AppBar(
            title: Text(
              '${widget.book.name} 第 $_chapter 章',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          body: _buildBody(context, provider, verses, isLoading, cs),
          bottomNavigationBar: _buildBottomNav(context, cs),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    BibleProvider provider,
    List<BibleVerse>? verses,
    bool isLoading,
    ColorScheme cs,
  ) {
    if (verses == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (verses.isEmpty && !isLoading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.wifi_off, size: 56, color: Colors.grey),
              const SizedBox(height: 16),
              Text(
                '無法載入經文\n請檢查網路連線',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: () {
                  _cache.remove(_chapter);
                  setState(() => _prefetch(_chapter));
                },
                icon: const Icon(Icons.refresh),
                label: const Text('重試'),
              ),
            ],
          ),
        ),
      );
    }

    final hasNext = _chapter < widget.book.chapters;

    return ListView.builder(
      controller: _scrollCtrl,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      itemCount: verses.length + 1,
      itemBuilder: (context, index) {
        if (index == verses.length) {
          return _buildFinishButton(context, provider, hasNext);
        }
        final v = verses[index];
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 30,
                child: Text(
                  '${v.sec}',
                  style: TextStyle(
                    color: cs.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Html(
                  data: v.text,
                  style: {
                    'body': Style(
                      fontSize: FontSize(16),
                      lineHeight: const LineHeight(1.7),
                      margin: Margins.zero,
                      padding: HtmlPaddings.zero,
                    ),
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFinishButton(
      BuildContext context, BibleProvider provider, bool hasNext) {
    final isRead = provider.isChapterRead(widget.book.id, _chapter);
    return Padding(
      padding: const EdgeInsets.only(top: 28, bottom: 8),
      child: GestureDetector(
        onTap: () {
          if (!isRead) provider.toggleChapter(widget.book.id, _chapter);
          if (hasNext) {
            _nextChapter();
          } else if (!isRead) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text('${widget.book.name} 全卷讀完！'),
              backgroundColor: Colors.green,
              behavior: SnackBarBehavior.floating,
            ));
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: isRead && !hasNext
                ? Colors.green
                : Colors.green.withOpacity(0.08),
            border: Border.all(color: Colors.green, width: 2),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isRead && !hasNext
                    ? Icons.check_circle
                    : Icons.check_circle_outline,
                color: isRead && !hasNext ? Colors.white : Colors.green,
              ),
              const SizedBox(width: 8),
              Text(
                hasNext ? '讀完了，下一章 ›' : (isRead ? '已讀完此卷 ✓' : '讀完了'),
                style: TextStyle(
                  color: isRead && !hasNext ? Colors.white : Colors.green,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNav(BuildContext context, ColorScheme cs) {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: cs.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 8,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: TextButton.icon(
                onPressed: _chapter > 1 ? _prevChapter : null,
                icon: const Icon(Icons.chevron_left),
                label: const Text('上一章'),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '$_chapter / ${widget.book.chapters}',
                style: TextStyle(
                  color: cs.onPrimaryContainer,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Expanded(
              child: TextButton.icon(
                onPressed:
                    _chapter < widget.book.chapters ? _nextChapter : null,
                icon: const Icon(Icons.chevron_right),
                label: const Text('下一章'),
                iconAlignment: IconAlignment.end,
              ),
            ),
          ],
        ),
      ),
    );
  }
}