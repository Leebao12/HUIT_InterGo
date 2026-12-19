import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/config/build_environment.dart';
import '../../core/network/api_health_client.dart';
import '../../core/widgets/app_motion.dart';
import '../../core/widgets/app_skeletons.dart';
import '../auth/auth_screens.dart';

class AppEntryScreen extends ConsumerWidget {
  const AppEntryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(firebaseClientConfiguredProvider)) {
      return const AuthRouterLoadingScreen();
    }
    if (ref.watch(firebaseInitializationFailedProvider)) {
      return const ConfigurationRequiredScreen();
    }
    return switch (ref.watch(appEnvironmentProvider)) {
      AppEnvironment.development => const DevelopmentDiagnosticScreen(),
      AppEnvironment.production => const ConfigurationRequiredScreen(),
    };
  }
}

class DevelopmentDiagnosticScreen extends ConsumerWidget {
  const DevelopmentDiagnosticScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final health = ref.watch(apiHealthProvider);
    final result = health.asData?.value;
    final healthy = result?.isHealthy ?? false;
    final colors = context.appColors;
    final statusColor = healthy ? colors.success : colors.warning;

    return Scaffold(
      appBar: AppBar(title: const Text('InternGo')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: FadeSlideIn(
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: colors.primarySurface,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Icon(
                      Icons.work_outline,
                      color: colors.primary,
                      size: 32,
                    ),
                  ),
                const SizedBox(height: 24),
                Text(
                  'Đúng việc. Đúng người.',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Màn hình kiểm tra kết nối dành cho môi trường phát triển.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Trạng thái Backend',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 16),
                        if (health.isLoading)
                          const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppRefreshBar(height: 4),
                              SizedBox(height: 12),
                              Text('Đang kiểm tra kết nối…'),
                            ],
                          )
                        else
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                healthy ? Icons.check_circle : Icons.cloud_off,
                                color: statusColor,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  result?.message ??
                                      'Không thể kiểm tra Backend.',
                                ),
                              ),
                            ],
                          ),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: health.isLoading
                              ? null
                              : () => ref.invalidate(apiHealthProvider),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Kiểm tra kết nối API'),
                        ),
                      ],
                    ),
                  ),
                ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ConfigurationRequiredScreen extends StatelessWidget {
  const ConfigurationRequiredScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.settings_suggest_outlined,
                  size: 40,
                  color: colors.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  'Ứng dụng chưa được cấu hình',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  'Vui lòng liên hệ quản trị viên để hoàn tất thiết lập.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
