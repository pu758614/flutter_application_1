import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/bible_data.dart';
import '../models/bible_book.dart';
import '../providers/bible_provider.dart';
import 'read_chapter_screen.dart';

class RecordScreen extends StatelessWidget {
  const RecordScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('讀經紀錄',
              style: TextStyle(fontWeight: FontWeight.bold)),
          bottom: const TabBar(
            tabs: [
              Tab(text: '舊約  (39 卷)'),
              Tab(text: '新約  (27 卷)'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _BookList(books: oldTestamentBooks),
            _BookList(books: newTestamentBooks),
          ],
        ),
      ),
    );
  }
}

// ── 書卷列表 ──────────────────────────────────────────────────
class _BookList extends StatelessWidget {
  final List<BibleBook> books;
  const _BookList({required this.books});

  @override
  Widget build(BuildContext context) {
    return Consumer<BibleProvider>(
      builder: (context, provider, _) {
        return ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
          itemCount: books.length,
          itemBuilder: (context, index) {
            final book = books[index];
            final readCount = provider.readCountForBook(book.id);
            return _BookTile(
              book: book,
              readCount: readCount,
              provider: provider,
            );
          },
        );
      },
    );
  }
}

// ── 單一書卷（含章節網格）────────────────────────────────────────
class _BookTile extends StatelessWidget {
  final BibleBook book;
  final int readCount;
  final BibleProvider provider;

  const _BookTile({
    required this.book,
    required this.readCount,
    required this.provider,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isComplete = readCount == book.chapters;
    final hasPartial = readCount > 0 && !isComplete;

    // 書卷圖示顏色
    final avatarColor = isComplete
        ? Colors.green
        : hasPartial
            ? cs.primary
            : Colors.grey.shade300;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Theme(
        // 移除 ExpansionTile 的分隔線
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          leading: CircleAvatar(
            backgroundColor: avatarColor,
            radius: 20,
            child: isComplete
                ? const Icon(Icons.check, color: Colors.white, size: 18)
                : Text(
                    '$readCount',
                    style: TextStyle(
                      color: hasPartial ? Colors.white : Colors.grey.shade600,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
          ),
          title: Text(
            book.name,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: isComplete ? Colors.green.shade700 : null,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$readCount / ${book.chapters} 章',
                  style: TextStyle(
                    fontSize: 12,
                    color: isComplete ? Colors.green : Colors.grey,
                  ),
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: book.chapters > 0 ? readCount / book.chapters : 0,
                    backgroundColor: Colors.grey.shade200,
                    valueColor: AlwaysStoppedAnimation(
                        isComplete ? Colors.green : cs.primary),
                    minHeight: 4,
                  ),
                ),
              ],
            ),
          ),
          childrenPadding:
              const EdgeInsets.fromLTRB(12, 0, 12, 16),
          children: [
            _ChapterGrid(book: book, provider: provider),
          ],
        ),
      ),
    );
  }
}

// ── 章節網格 ──────────────────────────────────────────────────
class _ChapterGrid extends StatelessWidget {
  final BibleBook book;
  final BibleProvider provider;

  const _ChapterGrid({required this.book, required this.provider});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        crossAxisSpacing: 6,
        mainAxisSpacing: 6,
        childAspectRatio: 1,
      ),
      itemCount: book.chapters,
      itemBuilder: (context, index) {
        final chapter = index + 1;
        final isRead = provider.isChapterRead(book.id, chapter);
        final readTime = provider.chapterReadTime(book.id, chapter);
        final dateLabel = readTime != null
            ? '${readTime.month}/${readTime.day}'
            : '';
        return GestureDetector(
          // 短按：打勾 / 取消
          onTap: () => provider.toggleChapter(book.id, chapter),
          // 長按：顯示讀完時間 + 開啟閱讀頁
          onLongPress: () {
            showModalBottomSheet(
              context: context,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
              ),
              builder: (_) => SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 8),
                    Container(
                      width: 40, height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      '${book.name} 第 $chapter 章',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    if (readTime != null)
                      Text(
                        '讀完時間：${readTime.year}/${readTime.month.toString().padLeft(2,'0')}/${readTime.day.toString().padLeft(2,'0')}  ${readTime.hour.toString().padLeft(2,'0')}:${readTime.minute.toString().padLeft(2,'0')}',
                        style: TextStyle(color: Colors.grey.shade600),
                      )
                    else
                      Text('尚未讀完',
                          style: TextStyle(color: Colors.grey.shade500)),
                    const SizedBox(height: 16),
                    ListTile(
                      leading: const Icon(Icons.menu_book_outlined),
                      title: const Text('開啟閱讀'),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ReadChapterScreen(
                              book: book,
                              chapter: chapter,
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            );
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: BoxDecoration(
              color: isRead ? cs.primary : Colors.transparent,
              border: Border.all(
                color: isRead ? cs.primary : Colors.grey.shade400,
                width: 1.5,
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$chapter',
                  style: TextStyle(
                    color: isRead ? Colors.white : Colors.grey.shade700,
                    fontWeight:
                        isRead ? FontWeight.bold : FontWeight.normal,
                    fontSize: 13,
                  ),
                ),
                if (isRead && dateLabel.isNotEmpty)
                  Text(
                    dateLabel,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 8,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
