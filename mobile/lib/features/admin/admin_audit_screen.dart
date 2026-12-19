import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/widgets/app_skeletons.dart';
import '../auth/auth_providers.dart';

class AdminAuditScreen extends ConsumerStatefulWidget {
  const AdminAuditScreen({super.key});

  @override
  ConsumerState<AdminAuditScreen> createState() => _AdminAuditScreenState();
}

class _AdminAuditScreenState extends ConsumerState<AdminAuditScreen> {
  late Future<ApiListResult> _logs;

  @override
  void initState() {
    super.initState();
    _logs = _load();
  }

  Future<ApiListResult> _load() async {
    final user = await ref.read(firebaseUserProvider.future);
    final token = await user?.getIdToken();
    if (token == null || token.isEmpty) {
      throw const ApiFailure(code: 'AUTHENTICATION_REQUIRED', statusCode: 401);
    }
    return ref
        .read(apiClientProvider)
        .getList(
          'v1/admin/audit-logs',
          idToken: token,
          queryParameters: const {'page': 1, 'pageSize': 50},
        );
  }

  void _reload() => setState(() {
        _logs = _load();
      });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Nhật ký kiểm toán')),
    body: FutureBuilder<ApiListResult>(
      future: _logs,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const ConversationListSkeleton();
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          final message = error is ApiFailure
              ? error.message
              : 'Không tải được nhật ký kiểm toán.';
          return _AuditMessage(message: message, onRetry: _reload);
        }
        final entries = snapshot.data?.items ?? const [];
        if (entries.isEmpty) {
          return const _AuditMessage(message: 'Chưa có bản ghi kiểm toán.');
        }
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: entries.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final item = entries[index];
              final actor = item['actor'] is Map
                  ? Map<String, dynamic>.from(item['actor'] as Map)
                  : const <String, dynamic>{};
              return Card(
                child: ExpansionTile(
                  leading: const Icon(Icons.fact_check_outlined),
                  title: Text(item['action'] as String? ?? 'Hoạt động'),
                  subtitle: Text(
                    '${item['resourceType'] ?? 'Tài nguyên'} · ${_short(item['resourceId'] as String?)} · ${_date(item['createdAt'])}',
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  children: [
                    _AuditField(
                      label: 'Người thực hiện',
                      value:
                          actor['displayName'] as String? ??
                          actor['email'] as String? ??
                          '—',
                    ),
                    _AuditField(
                      label: 'Actor ID',
                      value: item['actorUserId'] as String? ?? '—',
                    ),
                    _AuditField(
                      label: 'Resource ID',
                      value: item['resourceId'] as String? ?? '—',
                    ),
                    if ((item['reason'] as String? ?? '').isNotEmpty)
                      _AuditField(
                        label: 'Lý do',
                        value: item['reason'] as String,
                      ),
                    if (item['metadata'] is Map)
                      _AuditField(
                        label: 'Metadata',
                        value: _formatMap(item['metadata'] as Map),
                      ),
                    _AuditField(
                      label: 'Request ID',
                      value: item['requestId'] as String? ?? '—',
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    ),
  );
}

class _AuditField extends StatelessWidget {
  const _AuditField({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 104,
          child: Text(label, style: Theme.of(context).textTheme.labelMedium),
        ),
        Expanded(child: SelectableText(value)),
      ],
    ),
  );
}

class _AuditMessage extends StatelessWidget {
  const _AuditMessage({required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Thử lại')),
          ],
        ],
      ),
    ),
  );
}

String _short(String? value) => value == null
    ? '—'
    : value.substring(0, value.length < 8 ? value.length : 8);

String _date(Object? value) {
  if (value is! String) return '—';
  final date = DateTime.tryParse(value)?.toLocal();
  if (date == null) return '—';
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}

String _formatMap(Map value) =>
    value.entries.map((entry) => '${entry.key}: ${entry.value}').join('\n');
