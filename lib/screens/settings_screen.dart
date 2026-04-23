import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart' as auth_prov;
import '../providers/bible_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // 修改區
  DateTime? _modifyStartDate;
  final _modifyDaysCtrl = TextEditingController();
  String _selectedVersion = 'unv';

  static const List<Map<String, String>> _versions = [
    {'value': 'unv',  'label': '和合本'},
    {'value': 'rcuv', 'label': '現代中文譯本'},
  ];

  // 重置區
  DateTime? _resetStartDate;
  final _resetDaysCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    // 先填入預設值，確保畫面一開啟就有內容
    _modifyStartDate = DateTime.now();
    _modifyDaysCtrl.text = '365';
    _resetStartDate = DateTime.now();
    _resetDaysCtrl.text = '365';

    _modifyDaysCtrl.addListener(() => setState(() {}));
    _resetDaysCtrl.addListener(() => setState(() {}));

    // frame 結束後再用已儲存的資料更新（如有）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final p = context.read<BibleProvider>();
      if (p.isLoaded) {
        setState(() {
          _modifyStartDate = p.startDate ?? DateTime.now();
          _modifyDaysCtrl.text = p.targetDays.toString();
          _resetDaysCtrl.text = p.targetDays.toString();
          _selectedVersion = p.bibleVersion;
        });
      }
    });
  }

  @override
  void dispose() {
    _modifyDaysCtrl.dispose();
    _resetDaysCtrl.dispose();
    super.dispose();
  }

  String _chaptersHint(String daysText) {
    final days = int.tryParse(daysText);
    if (days == null || days <= 0) return '';
    const total = 1189;
    return '每天約需讀 ${(total / days).ceil()} 章';
  }

  // ── 日期選擇器 ────────────────────────────────────────────
  Future<void> _pickDate({
    required DateTime? initial,
    required ValueChanged<DateTime> onPicked,
  }) async {
    final result = await showDatePicker(
      context: context,
      initialDate: initial ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (result != null) onPicked(result);
  }

  // ── 儲存修改 ──────────────────────────────────────────────
  void _saveModify() {
    if (_modifyStartDate == null) {
      _snack('請選擇開始日期', isError: true);
      return;
    }
    final days = int.tryParse(_modifyDaysCtrl.text);
    if (days == null || days <= 0) {
      _snack('請輸入有效的天數（> 0）', isError: true);
      return;
    }
    context.read<BibleProvider>().updateSettings(
          startDate: _modifyStartDate,
          targetDays: days,
          bibleVersion: _selectedVersion,
        );
    _snack('設定已儲存');
  }

  // ── 確認重置 ──────────────────────────────────────────────
  Future<void> _confirmReset() async {
    if (_resetStartDate == null) {
      _snack('請選擇新的開始日期', isError: true);
      return;
    }
    final days = int.tryParse(_resetDaysCtrl.text);
    if (days == null || days <= 0) {
      _snack('請輸入有效的天數（> 0）', isError: true);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('確認重置'),
        content: const Text(
          '這將清除所有讀經紀錄並以新的設定重新開始。\n\n此操作無法復原，確定繼續嗎？',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('確定重置'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await context.read<BibleProvider>().resetAll(
            startDate: _resetStartDate!,
            targetDays: days,
          );
      // 同步更新修改區的值
      setState(() {
        _modifyStartDate = _resetStartDate;
        _modifyDaysCtrl.text = days.toString();
      });
      if (mounted) _snack('已重置，所有讀經紀錄已清除');
    }
  }

  void _snack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? Colors.red : Colors.green,
      behavior: SnackBarBehavior.floating,
    ));
  }

  // ── Build ──────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title:
            const Text('設定', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ────── 修改區 ──────────────────────────────────────
          _SectionHeader(
            icon: Icons.edit_outlined,
            title: '修改',
            subtitle: '更新計畫設定，不影響已記錄的進度',
            color: Colors.blue,
          ),
          const SizedBox(height: 10),
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _DateTile(
                    label: '開始日期',
                    date: _modifyStartDate,
                    onTap: () => _pickDate(
                      initial: _modifyStartDate,
                      onPicked: (d) => setState(() => _modifyStartDate = d),
                    ),
                  ),
                  const Divider(height: 1),
                  _DaysTile(
                    label: '預計花多少天',
                    controller: _modifyDaysCtrl,
                  ),
                  if (_chaptersHint(_modifyDaysCtrl.text).isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                      child: Text(
                        _chaptersHint(_modifyDaysCtrl.text),
                        style: TextStyle(
                            color: Colors.blue.shade600, fontSize: 12),
                      ),
                    ),
                  const Divider(height: 20),
                  // 聖經版本選單
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.menu_book_outlined),
                    title: const Text('聖經版本'),
                    trailing: DropdownButton<String>(
                      value: _selectedVersion,
                      underline: const SizedBox(),
                      items: _versions
                          .map((v) => DropdownMenuItem(
                                value: v['value'],
                                child: Text(v['label']!),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedVersion = v);
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _saveModify,
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('儲存修改'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 28),

          // ────── 重置區 ──────────────────────────────────────
          _SectionHeader(
            icon: Icons.restart_alt,
            title: '重置',
            subtitle: '重新開始計畫，並清除所有讀經紀錄',
            color: Colors.red,
          ),
          const SizedBox(height: 10),
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _DateTile(
                    label: '新開始日期',
                    date: _resetStartDate,
                    onTap: () => _pickDate(
                      initial: _resetStartDate,
                      onPicked: (d) => setState(() => _resetStartDate = d),
                    ),
                  ),
                  const Divider(height: 1),
                  _DaysTile(
                    label: '新預計花多少天',
                    controller: _resetDaysCtrl,
                  ),
                  if (_chaptersHint(_resetDaysCtrl.text).isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                      child: Text(
                        _chaptersHint(_resetDaysCtrl.text),
                        style: TextStyle(
                            color: Colors.red.shade400, fontSize: 12),
                      ),
                    ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _confirmReset,
                      icon: const Icon(Icons.delete_forever_outlined),
                      label: const Text('重置並清除所有進度'),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.red,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 32),

          // ────── 帳號區 ──────────────────────────────────────
          _AccountSection(
            onLinkLine: () async {
              final ap = context.read<auth_prov.AuthProvider>();
              final ok = await ap.linkLine();
              if (!mounted) return;
              if (ok) {
                _snack('已成功綁定 LINE 帳號！');
              } else if (ap.error != null) {
                _snack(ap.error!, isError: true);
              }
            },
            onSignOut: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('確認登出'),
                  content: const Text('登出後資料將保留在雲端，下次登入可還原。'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('取消')),
                    ElevatedButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('登出')),
                  ],
                ),
              );
              if (confirmed == true && mounted) {
                await context.read<auth_prov.AuthProvider>().signOut();
              }
            },
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

// ── 區塊標題 ──────────────────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;

  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: color)),
            Text(subtitle,
                style: const TextStyle(color: Colors.grey, fontSize: 12)),
          ],
        ),
      ],
    );
  }
}

// ── 日期選擇列 ────────────────────────────────────────────────
class _DateTile extends StatelessWidget {
  final String label;
  final DateTime? date;
  final VoidCallback onTap;

  const _DateTile(
      {required this.label, required this.date, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final text = date != null
        ? '${date!.year} 年 ${date!.month.toString().padLeft(2, '0')} 月 ${date!.day.toString().padLeft(2, '0')} 日'
        : '尚未設定，點此選擇';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.calendar_today_outlined),
      title: Text(label),
      subtitle: Text(text,
          style: TextStyle(
              color: date != null ? null : Colors.grey.shade500,
              fontSize: 13)),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

// ── 天數輸入列 ────────────────────────────────────────────────
class _DaysTile extends StatelessWidget {
  final String label;
  final TextEditingController controller;

  const _DaysTile({required this.label, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.timer_outlined),
      title: Text(label),
      trailing: SizedBox(
        width: 90,
        child: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          textAlign: TextAlign.center,
          decoration: InputDecoration(
            suffixText: '天',
            border:
                OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            isDense: true,
          ),
        ),
      ),
    );
  }
}

// ── 帳號管理區塊 ──────────────────────────────────────────────
class _AccountSection extends StatelessWidget {
  final VoidCallback onSignOut;
  final VoidCallback onLinkLine;

  const _AccountSection({
    required this.onSignOut,
    required this.onLinkLine,
  });

  @override
  Widget build(BuildContext context) {
    final ap = context.watch<auth_prov.AuthProvider>();
    final isLine = ap.isLineUser;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          icon: Icons.account_circle_outlined,
          title: '帳號',
          subtitle: isLine ? '已使用 LINE 帳號登入' : '已使用 Google 帳號登入',
          color: isLine ? const Color(0xFF06C755) : Colors.teal,
        ),
        const SizedBox(height: 10),
        Card(
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14)),
          child: Column(
            children: [
              ListTile(
                leading: Icon(
                  Icons.account_circle,
                  color: isLine ? const Color(0xFF06C755) : Colors.teal,
                ),
                title: Text(ap.displayName),
                subtitle: Text(isLine ? 'LINE 帳號' : (ap.user?.email ?? '')),
              ),
              // Google 帳號 → 顯示綁定 LINE 選項
              if (!isLine) ...[
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: Icon(
                    ap.hasLinkedLine ? Icons.check_circle : Icons.chat_bubble_outline,
                    color: const Color(0xFF06C755),
                  ),
                  title: Text(
                    ap.hasLinkedLine
                        ? '已綁定 LINE：${ap.linkedLineDisplayName}'
                        : '綁定 LINE 帳號',
                    style: const TextStyle(color: Color(0xFF06C755)),
                  ),
                  subtitle: ap.hasLinkedLine
                      ? const Text('之後可用 LINE 一鍵登入')
                      : const Text('綁定後可從 LINE 登入同一帳號'),
                  trailing: ap.isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : ap.hasLinkedLine
                          ? null
                          : const Icon(Icons.chevron_right),
                  onTap: ap.hasLinkedLine || ap.isLoading ? null : onLinkLine,
                ),
              ],
              const Divider(height: 1, indent: 16, endIndent: 16),
              ListTile(
                leading:
                    const Icon(Icons.logout, color: Colors.red),
                title: const Text('登出',
                    style: TextStyle(color: Colors.red)),
                onTap: onSignOut,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
