import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/bible_provider.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<BibleProvider>(
      builder: (context, provider, _) {
        if (!provider.isLoaded) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (!provider.isConfigured) {
          return _buildUnconfigured(context);
        }
        return _buildDashboard(context, provider);
      },
    );
  }

  // ── 尚未設定提示 ──────────────────────────────────────────
  Widget _buildUnconfigured(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.menu_book_outlined,
                    size: 88, color: colorScheme.primary.withOpacity(0.4)),
                const SizedBox(height: 24),
                Text(
                  '征服白波',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  '尚未設定讀經計畫\n請至「設定」頁面輸入開始日期與目標天數',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey, height: 1.6),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── 主儀表板 ──────────────────────────────────────────────
  Widget _buildDashboard(BuildContext context, BibleProvider p) {
    final colorScheme = Theme.of(context).colorScheme;
    final isAhead = p.totalReadChapters >= p.expectedChapters;
    final diff = (p.totalReadChapters - p.expectedChapters).abs();
    final daysLeft = (p.targetDays - p.daysElapsed).clamp(0, p.targetDays);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // ─ SliverAppBar ─────────────────────────────────
          SliverAppBar(
            expandedHeight: 110,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              titlePadding:
                  const EdgeInsets.only(left: 20, bottom: 14, right: 20),
              title: const Text(
                '征服白波',
                style:
                    TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
              ),
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      colorScheme.primary,
                      colorScheme.primary.withOpacity(0.75),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // ─ 內容 ─────────────────────────────────────────
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // 總進度卡片
                _OverallCard(
                    provider: p,
                    isAhead: isAhead,
                    diff: diff,
                    daysLeft: daysLeft),
                const SizedBox(height: 16),
                // 舊約進度卡片
                _TestamentCard(
                  title: '舊約',
                  read: p.readOTChapters,
                  total: p.totalOTChapters,
                  progress: p.otProgress,
                  color: Colors.indigo,
                  icon: Icons.history_edu_outlined,
                ),
                const SizedBox(height: 12),
                // 新約進度卡片
                _TestamentCard(
                  title: '新約',
                  read: p.readNTChapters,
                  total: p.totalNTChapters,
                  progress: p.ntProgress,
                  color: Colors.teal,
                  icon: Icons.menu_book_outlined,
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

// ── 總進度卡片 ────────────────────────────────────────────────
class _OverallCard extends StatelessWidget {
  final BibleProvider provider;
  final bool isAhead;
  final int diff;
  final int daysLeft;

  const _OverallCard({
    required this.provider,
    required this.isAhead,
    required this.diff,
    required this.daysLeft,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 標題 + 超前/落後標籤
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('總進度',
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold)),
                _StatusBadge(isAhead: isAhead, diff: diff),
              ],
            ),
            const SizedBox(height: 18),

            // 應達進度列
            _ProgressRow(
              label: '應達進度',
              value: '${provider.expectedChapters}',
              total: provider.totalChapters,
              progress: provider.expectedProgress,
              color: cs.secondary,
              barHeight: 6,
            ),
            const SizedBox(height: 14),

            // 目前進度列
            _ProgressRow(
              label: '目前進度',
              value: '${provider.totalReadChapters}',
              total: provider.totalChapters,
              progress: provider.overallProgress,
              color: cs.primary,
              barHeight: 10,
            ),
            const SizedBox(height: 20),

            // 每日應讀章數提示
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: cs.primaryContainer.withOpacity(0.4),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.local_fire_department,
                      size: 18, color: cs.primary),
                  const SizedBox(width: 6),
                  Text(
                    '每天應讀約 ${provider.chaptersPerDay} 章',
                    style: TextStyle(
                        color: cs.primary,
                        fontWeight: FontWeight.bold,
                        fontSize: 14),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 三格天數資訊
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _DayChip(
                  label: '已讀天數',
                  value: '${provider.daysElapsed}',
                  unit: '天',
                  bgColor: Colors.blue.shade50,
                  textColor: Colors.blue.shade700,
                ),
                _DayChip(
                  label: '目標天數',
                  value: '${provider.targetDays}',
                  unit: '天',
                  bgColor: Colors.purple.shade50,
                  textColor: Colors.purple.shade700,
                ),
                _DayChip(
                  label: '剩餘天數',
                  value: '$daysLeft',
                  unit: '天',
                  bgColor:
                      daysLeft > 0 ? Colors.green.shade50 : Colors.red.shade50,
                  textColor: daysLeft > 0
                      ? Colors.green.shade700
                      : Colors.red.shade700,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final bool isAhead;
  final int diff;
  const _StatusBadge({required this.isAhead, required this.diff});

  @override
  Widget build(BuildContext context) {
    final bg = isAhead ? Colors.green.shade100 : Colors.orange.shade100;
    final fg = isAhead ? Colors.green.shade700 : Colors.orange.shade700;
    final label = diff == 0
        ? '恰好達標'
        : isAhead
            ? '超前 $diff 章'
            : '落後 $diff 章';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(label,
          style: TextStyle(color: fg, fontWeight: FontWeight.bold, fontSize: 12)),
    );
  }
}

class _ProgressRow extends StatelessWidget {
  final String label;
  final String value;
  final int total;
  final double progress;
  final Color color;
  final double barHeight;

  const _ProgressRow({
    required this.label,
    required this.value,
    required this.total,
    required this.progress,
    required this.color,
    required this.barHeight,
  });

  @override
  Widget build(BuildContext context) {
    final pct = (progress * 100).toStringAsFixed(1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
                width: 10, height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(color: Colors.grey, fontSize: 13)),
            const Spacer(),
            Text('$value / $total 章',
                style: TextStyle(
                    color: color, fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(width: 6),
            Text('($pct%)',
                style: const TextStyle(color: Colors.grey, fontSize: 11)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(barHeight / 2),
          child: LinearProgressIndicator(
            value: progress.clamp(0.0, 1.0),
            backgroundColor: Colors.grey.shade200,
            valueColor: AlwaysStoppedAnimation(color),
            minHeight: barHeight,
          ),
        ),
      ],
    );
  }
}

class _DayChip extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final Color bgColor;
  final Color textColor;

  const _DayChip({
    required this.label,
    required this.value,
    required this.unit,
    required this.bgColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration:
              BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(10)),
          child: RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: TextStyle(
                      color: textColor, fontWeight: FontWeight.bold, fontSize: 20),
                ),
                TextSpan(
                  text: unit,
                  style: TextStyle(color: textColor, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ],
    );
  }
}

// ── 舊約 / 新約卡片 ────────────────────────────────────────────
class _TestamentCard extends StatelessWidget {
  final String title;
  final int read;
  final int total;
  final double progress;
  final Color color;
  final IconData icon;

  const _TestamentCard({
    required this.title,
    required this.read,
    required this.total,
    required this.progress,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pct = (progress * 100).toStringAsFixed(1);
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 26),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(title,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      Text('$read / $total 章',
                          style: TextStyle(
                              color: color, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: progress.clamp(0.0, 1.0),
                      backgroundColor: Colors.grey.shade200,
                      valueColor: AlwaysStoppedAnimation(color),
                      minHeight: 8,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('$pct%',
                      style: TextStyle(
                          color: color,
                          fontSize: 12,
                          fontWeight: FontWeight.w500)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
