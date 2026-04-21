import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart' as auth_prov;

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<auth_prov.AuthProvider>();
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 36),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // App Icon
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    color: cs.primaryContainer,
                  ),
                  child: Icon(
                    Icons.menu_book,
                    size: 52,
                    color: cs.primary,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  '征服白波',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  '聖經讀經進度追蹤',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: cs.onSurface.withValues(alpha: 0.6),
                      ),
                ),
                const SizedBox(height: 56),

                if (authProvider.isLoading)
                  const Column(
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 16),
                      Text('登入中…'),
                    ],
                  )
                else ...[
                  // Google 登入按鈕
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      icon: const Icon(Icons.account_circle_outlined),
                      label: const Text('使用 Google 帳號登入'),
                      onPressed: () async {
                        await context
                            .read<auth_prov.AuthProvider>()
                            .signInWithGoogle();
                        if (context.mounted &&
                            context.read<auth_prov.AuthProvider>().error !=
                                null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                  '登入失敗：${context.read<auth_prov.AuthProvider>().error}'),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      },
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 匿名使用按鈕
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.person_outline),
                      label: const Text('匿名使用（資料儲存於此裝置）'),
                      onPressed: () => context
                          .read<auth_prov.AuthProvider>()
                          .signInAnonymously(),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),
                  Text(
                    'Google 登入可讓你在多裝置間同步讀經進度',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: cs.onSurface.withValues(alpha: 0.45),
                        ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
