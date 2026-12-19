import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/app_skeletons.dart';
import '../auth/auth_providers.dart';
import 'report_models.dart';
import 'reports_repository.dart';
import 'reports_providers.dart';

class SubmitReportScreen extends ConsumerStatefulWidget {
  const SubmitReportScreen({required this.jobId, super.key});

  final String jobId;

  @override
  ConsumerState<SubmitReportScreen> createState() => _SubmitReportScreenState();
}

class _SubmitReportScreenState extends ConsumerState<SubmitReportScreen> {
  final _formKey = GlobalKey<FormState>();
  final _description = TextEditingController();
  final _idempotencyKey = 'report-${DateTime.now().microsecondsSinceEpoch}';
  String _reasonCode = 'FAKE_JOB';
  bool _submitting = false;
  List<PlatformFile> _evidenceFiles = const [];

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      final user = await ref.read(firebaseUserProvider.future);
      final token = await user?.getIdToken();
      if (token == null || token.isEmpty) {
        throw const ApiFailure(
          code: 'AUTHENTICATION_REQUIRED',
          statusCode: 401,
        );
      }
      final evidenceFiles = <ReportEvidenceUpload>[];
      for (final file in _evidenceFiles) {
        evidenceFiles.add(
          ReportEvidenceUpload(
            name: file.name,
            bytes: await file.readAsBytes(),
          ),
        );
      }
      await ref
          .read(reportsRepositoryProvider)
          .submit(
            token: token,
            jobId: widget.jobId,
            reasonCode: _reasonCode,
            description: _description.text.trim(),
            idempotencyKey: _idempotencyKey,
            evidenceFiles: evidenceFiles,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã gửi báo cáo để InternGo xem xét.')),
      );
      context.pop();
    } catch (error) {
      if (!mounted) return;
      final message = error is ApiFailure
          ? error.message
          : 'Chưa gửi được báo cáo. Vui lòng thử lại.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _pickEvidence() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
    );
    if (result.isEmpty || !mounted) return;
    setState(() => _evidenceFiles = result);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Báo cáo tin tuyển dụng')),
    body: SafeArea(
      child: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Chọn lý do phù hợp và mô tả thông tin bạn đã kiểm tra.',
            ),
            const SizedBox(height: 20),
            DropdownButtonFormField<String>(
              initialValue: _reasonCode,
              decoration: const InputDecoration(labelText: 'Lý do'),
              items: const [
                DropdownMenuItem(
                  value: 'FAKE_JOB',
                  child: Text('Tin tuyển dụng giả mạo'),
                ),
                DropdownMenuItem(
                  value: 'MISLEADING_INFO',
                  child: Text('Thông tin gây hiểu nhầm'),
                ),
                DropdownMenuItem(
                  value: 'INAPPROPRIATE_CONTENT',
                  child: Text('Nội dung không phù hợp'),
                ),
                DropdownMenuItem(value: 'OTHER', child: Text('Lý do khác')),
              ],
              onChanged: _submitting
                  ? null
                  : (value) =>
                        setState(() => _reasonCode = value ?? _reasonCode),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _description,
              minLines: 5,
              maxLines: 8,
              maxLength: 20_000,
              decoration: const InputDecoration(
                labelText: 'Mô tả',
                hintText:
                    'Nêu rõ thông tin chưa chính xác hoặc dấu hiệu vi phạm.',
                alignLabelWithHint: true,
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Mô tả là bắt buộc.'
                  : null,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _submitting ? null : _pickEvidence,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: const Text('Đính kèm ảnh chứng cứ (tùy chọn)'),
            ),
            for (var index = 0; index < _evidenceFiles.length; index++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.image_outlined),
                title: Text(_evidenceFiles[index].name),
                subtitle: Text(
                  '${_evidenceFiles[index].lengthSync() ?? 0} bytes',
                ),
                trailing: IconButton(
                  onPressed: _submitting
                      ? null
                      : () => setState(() => _evidenceFiles.removeAt(index)),
                  icon: const Icon(Icons.close),
                  tooltip: 'Bỏ tệp',
                ),
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _submitting ? null : _submit,
              icon: _submitting
                  ? const ButtonLoadingDots(size: 5)
                  : const Icon(Icons.flag_outlined),
              label: Text(_submitting ? 'Đang gửi…' : 'Gửi báo cáo'),
            ),
          ],
        ),
      ),
    ),
  );
}

class MyReportsScreen extends ConsumerStatefulWidget {
  const MyReportsScreen({super.key});

  @override
  ConsumerState<MyReportsScreen> createState() => _MyReportsScreenState();
}

class _MyReportsScreenState extends ConsumerState<MyReportsScreen> {
  late Future<List<ReportModel>> _reports;

  @override
  void initState() {
    super.initState();
    _reports = _load();
  }

  Future<List<ReportModel>> _load() async {
    final user = await ref.read(firebaseUserProvider.future);
    final token = await user?.getIdToken();
    if (token == null || token.isEmpty) {
      throw const ApiFailure(code: 'AUTHENTICATION_REQUIRED', statusCode: 401);
    }
    return ref.read(reportsRepositoryProvider).mine(token: token);
  }

  void _reload() => setState(() {
        _reports = _load();
      });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Báo cáo của tôi')),
    body: FutureBuilder<List<ReportModel>>(
      future: _reports,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const JobListSkeleton();
        }
        if (snapshot.hasError) {
          return _ReportLoadState(
            message: snapshot.error is ApiFailure
                ? (snapshot.error! as ApiFailure).message
                : 'Không tải được báo cáo.',
            onRetry: _reload,
          );
        }
        final reports = snapshot.data ?? const <ReportModel>[];
        if (reports.isEmpty) {
          return const _ReportLoadState(message: 'Bạn chưa gửi báo cáo nào.');
        }
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: reports.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) =>
                _ReportTile(report: reports[index]),
          ),
        );
      },
    ),
  );
}

class AdminReportsScreen extends ConsumerStatefulWidget {
  const AdminReportsScreen({super.key});

  @override
  ConsumerState<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends ConsumerState<AdminReportsScreen> {
  late Future<List<ReportModel>> _reports;

  @override
  void initState() {
    super.initState();
    _reports = _load();
  }

  Future<List<ReportModel>> _load() async {
    final user = await ref.read(firebaseUserProvider.future);
    final token = await user?.getIdToken();
    if (token == null || token.isEmpty) {
      throw const ApiFailure(code: 'AUTHENTICATION_REQUIRED', statusCode: 401);
    }
    return ref.read(reportsRepositoryProvider).adminQueue(token: token);
  }

  void _reload() => setState(() {
        _reports = _load();
      });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Hàng đợi báo cáo')),
    body: FutureBuilder<List<ReportModel>>(
      future: _reports,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const JobListSkeleton();
        }
        if (snapshot.hasError) {
          return _ReportLoadState(
            message: snapshot.error is ApiFailure
                ? (snapshot.error! as ApiFailure).message
                : 'Không tải được hàng đợi báo cáo.',
            onRetry: _reload,
          );
        }
        final reports = snapshot.data ?? const <ReportModel>[];
        if (reports.isEmpty) {
          return const _ReportLoadState(message: 'Không có báo cáo cần xử lý.');
        }
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: reports.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) => _ReportTile(
              report: reports[index],
              onTap: () async {
                await context.push('/admin/reports/${reports[index].id}');
                if (mounted) _reload();
              },
            ),
          ),
        );
      },
    ),
  );
}

class AdminReportDetailScreen extends ConsumerStatefulWidget {
  const AdminReportDetailScreen({required this.reportId, super.key});

  final String reportId;

  @override
  ConsumerState<AdminReportDetailScreen> createState() =>
      _AdminReportDetailScreenState();
}

class _AdminReportDetailScreenState
    extends ConsumerState<AdminReportDetailScreen> {
  late Future<ReportModel> _report;
  final _publishedReason = TextEditingController();
  final _reasonDetail = TextEditingController();
  String _moderationReason = 'FRAUD';
  final Set<String> _actions = {'WARNING'};
  bool _working = false;

  @override
  void initState() {
    super.initState();
    _report = _load();
  }

  @override
  void dispose() {
    _publishedReason.dispose();
    _reasonDetail.dispose();
    super.dispose();
  }

  Future<ReportModel> _load() async {
    final user = await ref.read(firebaseUserProvider.future);
    final token = await user?.getIdToken();
    if (token == null || token.isEmpty) {
      throw const ApiFailure(code: 'AUTHENTICATION_REQUIRED', statusCode: 401);
    }
    return ref
        .read(reportsRepositoryProvider)
        .adminDetail(token: token, reportId: widget.reportId);
  }

  Future<String> _token() async {
    final user = await ref.read(firebaseUserProvider.future);
    final token = await user?.getIdToken();
    if (token == null || token.isEmpty) {
      throw const ApiFailure(code: 'AUTHENTICATION_REQUIRED', statusCode: 401);
    }
    return token;
  }

  Future<void> _run(Future<void> Function(String token) action) async {
    setState(() => _working = true);
    try {
      await action(await _token());
      if (!mounted) return;
      setState(() {
        _report = _load();
      });
    } catch (error) {
      if (!mounted) return;
      final message = error is ApiFailure
          ? error.message
          : 'Không thể cập nhật báo cáo.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _dismiss() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _ReasonPromptDialog(
        title: 'Đóng báo cáo',
        labelText: 'Lý do đóng',
        confirmLabel: 'Xác nhận',
      ),
    );
    if (reason == null || reason.trim().isEmpty) return;
    await _run(
      (token) => ref
          .read(reportsRepositoryProvider)
          .dismiss(token: token, reportId: widget.reportId, reason: reason),
    );
  }

  Future<void> _showEvidence(Map<String, dynamic> file) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _ReasonPromptDialog(
        title: 'Mở chứng cứ riêng tư',
        labelText: 'Lý do hỗ trợ',
        confirmLabel: 'Mở chứng cứ',
        requireNonEmpty: true,
      ),
    );
    if (reason == null || reason.trim().isEmpty || !mounted) return;
    try {
      final bytes = await ref
          .read(reportsRepositoryProvider)
          .evidence(
            token: await _token(),
            fileId: file['id'] as String,
            supportReason: reason,
          );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => Dialog(
          child: InteractiveViewer(
            child: Image.memory(Uint8List.fromList(bytes), fit: BoxFit.contain),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      final message = error is ApiFailure
          ? error.message
          : 'Không thể tải chứng cứ riêng tư.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _openCaseChat(ReportModel report) async {
    final conversationId = report.caseConversationId;
    if (conversationId == null) return;
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _ReasonPromptDialog(
        title: 'Đọc hội thoại theo hồ sơ vụ việc',
        labelText: 'Lý do hỗ trợ',
        confirmLabel: 'Đọc chỉ xem',
        requireNonEmpty: true,
      ),
    );
    if (reason == null || reason.trim().isEmpty || !mounted) return;
    await context.push(
      '/admin/reports/${report.id}/conversations/$conversationId',
      extra: reason,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Chi tiết báo cáo')),
    body: FutureBuilder<ReportModel>(
      future: _report,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const JobListSkeleton();
        }
        if (snapshot.hasError || snapshot.data == null) {
          return _ReportLoadState(
            message: snapshot.error is ApiFailure
                ? (snapshot.error! as ApiFailure).message
                : 'Không tải được báo cáo.',
            onRetry: () => setState(() {
              _report = _load();
            }),
          );
        }
        final report = snapshot.data!;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _ReportTile(report: report),
            const SizedBox(height: 16),
            Text(
              'Tin tuyển dụng: ${report.jobId}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Text(
              'Người gửi: ${report.reporterUserId ?? '—'}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Text(report.description),
            if (report.publishedReason != null) ...[
              const SizedBox(height: 12),
              Text('Kết quả: ${report.publishedReason}'),
            ],
            if (report.evidence.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Tệp chứng cứ',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              ...report.evidence.map(
                (file) => ListTile(
                  leading: const Icon(Icons.image_outlined),
                  title: Text(
                    '${file['mediaType']} · ${file['sizeBytes']} bytes',
                  ),
                  subtitle: Text('ID riêng tư: ${file['id']}'),
                  onTap: () => _showEvidence(file),
                ),
              ),
            ],
            if (report.caseConversationId != null)
              OutlinedButton.icon(
                onPressed: () => _openCaseChat(report),
                icon: const Icon(Icons.forum_outlined),
                label: const Text('Đọc hội thoại liên quan'),
              ),
            if (report.status == 'SUBMITTED')
              FilledButton(
                onPressed: _working
                    ? null
                    : () => _run(
                        (token) => ref
                            .read(reportsRepositoryProvider)
                            .beginReview(token: token, reportId: report.id),
                      ),
                child: const Text('Bắt đầu xem xét'),
              ),
            if (report.status == 'REVIEWING') ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _moderationReason,
                decoration: const InputDecoration(
                  labelText: 'Mã lý do kiểm duyệt',
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'MISLEADING',
                    child: Text('Thông tin gây hiểu nhầm'),
                  ),
                  DropdownMenuItem(value: 'FRAUD', child: Text('Gian lận')),
                  DropdownMenuItem(
                    value: 'POLICY_VIOLATION',
                    child: Text('Vi phạm chính sách'),
                  ),
                  DropdownMenuItem(value: 'OTHER', child: Text('Khác')),
                ],
                onChanged: (value) => setState(
                  () => _moderationReason = value ?? _moderationReason,
                ),
              ),
              TextField(
                controller: _reasonDetail,
                decoration: const InputDecoration(
                  labelText: 'Chi tiết nội bộ (không bắt buộc)',
                ),
              ),
              TextField(
                controller: _publishedReason,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Lý do công khai cho nhà tuyển dụng',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              Text('Biện pháp', style: Theme.of(context).textTheme.titleMedium),
              for (final action in const [
                'WARNING',
                'HIDE_JOB',
                'LOCK_RECRUITER',
              ])
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(switch (action) {
                    'WARNING' => 'Cảnh báo',
                    'HIDE_JOB' => 'Ẩn tin tuyển dụng',
                    _ => 'Khóa tài khoản nhà tuyển dụng',
                  }),
                  value: _actions.contains(action),
                  onChanged: (checked) => setState(() {
                    if (checked == true) {
                      _actions.add(action);
                    } else if (_actions.length > 1) {
                      _actions.remove(action);
                    }
                  }),
                ),
              FilledButton(
                onPressed: _working || _publishedReason.text.trim().isEmpty
                    ? null
                    : () => _run(
                        (token) => ref
                            .read(reportsRepositoryProvider)
                            .resolve(
                              token: token,
                              reportId: report.id,
                              moderationReason: _moderationReason,
                              moderationReasonDetail: _reasonDetail.text.trim(),
                              publishedReason: _publishedReason.text.trim(),
                              actions: _actions.toList(growable: false),
                            ),
                      ),
                child: const Text('Hoàn tất xử lý'),
              ),
              OutlinedButton(
                onPressed: _working ? null : _dismiss,
                child: const Text('Đóng khi không đủ căn cứ'),
              ),
            ],
          ],
        );
      },
    ),
  );
}

class AdminCaseConversationScreen extends ConsumerStatefulWidget {
  const AdminCaseConversationScreen({
    required this.caseId,
    required this.conversationId,
    required this.supportReason,
    super.key,
  });

  final String caseId;
  final String conversationId;
  final String supportReason;

  @override
  ConsumerState<AdminCaseConversationScreen> createState() =>
      _AdminCaseConversationScreenState();
}

class _AdminCaseConversationScreenState
    extends ConsumerState<AdminCaseConversationScreen> {
  late Future<Map<String, dynamic>> _conversation;

  @override
  void initState() {
    super.initState();
    _conversation = _load();
  }

  Future<Map<String, dynamic>> _load() async {
    final user = await ref.read(firebaseUserProvider.future);
    final token = await user?.getIdToken();
    if (token == null || token.isEmpty) {
      throw const ApiFailure(code: 'AUTHENTICATION_REQUIRED', statusCode: 401);
    }
    return ref
        .read(reportsRepositoryProvider)
        .caseConversation(
          token: token,
          caseId: widget.caseId,
          conversationId: widget.conversationId,
          supportReason: widget.supportReason,
        );
  }

  void _reload() => setState(() {
        _conversation = _load();
      });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Hội thoại của hồ sơ vụ việc')),
    body: FutureBuilder<Map<String, dynamic>>(
      future: _conversation,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const ChatThreadSkeleton();
        }
        if (snapshot.hasError || snapshot.data == null) {
          final error = snapshot.error;
          final message = error is ApiFailure
              ? error.message
              : 'Không thể đọc hội thoại của hồ sơ vụ việc.';
          return _ReportLoadState(message: message, onRetry: _reload);
        }
        final data = snapshot.data!;
        final messages = (data['messages'] as List? ?? const [])
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList(growable: false);
        if (messages.isEmpty) {
          return const _ReportLoadState(
            message: 'Hội thoại này chưa có tin nhắn.',
          );
        }
        final colors = context.appColors;
        return Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              color: colors.primarySurface,
              child: Row(
                children: [
                  Icon(Icons.lock_outline, size: 20, color: colors.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Chế độ chỉ xem. Truy cập yêu cầu quyền CAN_READ_CASE_CHAT và đã được ghi vào nhật ký kiểm toán.',
                      style: TextStyle(
                        fontFamily: InternGoTheme.fontFamily,
                        fontSize: 13,
                        color: colors.textHeading,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: messages.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final message = messages[index];
                  return Card(
                    child: ListTile(
                      leading: const Icon(Icons.chat_bubble_outline),
                      title: Text(message['text'] as String? ?? ''),
                      subtitle: Text(
                        '${message['senderUserId'] ?? '—'} · ${_caseDate(message['createdAt'])}',
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _ReportTile extends StatelessWidget {
  const _ReportTile({required this.report, this.onTap});

  final ReportModel report;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      onTap: onTap,
      leading: const Icon(Icons.flag_outlined),
      title: Text(report.reasonLabel),
      subtitle: Text('${report.statusLabel} · ${report.submittedAt.toLocal()}'),
      trailing: onTap == null ? null : const Icon(Icons.chevron_right),
    ),
  );
}

class _ReportLoadState extends StatelessWidget {
  const _ReportLoadState({required this.message, this.onRetry});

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

String _caseDate(Object? value) {
  if (value is! String) return '—';
  final date = DateTime.tryParse(value)?.toLocal();
  if (date == null) return '—';
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}

class _ReasonPromptDialog extends StatefulWidget {
  const _ReasonPromptDialog({
    required this.title,
    required this.labelText,
    required this.confirmLabel,
    this.requireNonEmpty = false,
  });

  final String title;
  final String labelText;
  final String confirmLabel;
  final bool requireNonEmpty;

  @override
  State<_ReasonPromptDialog> createState() => _ReasonPromptDialogState();
}

class _ReasonPromptDialogState extends State<_ReasonPromptDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _controller,
      autofocus: true,
      minLines: 2,
      maxLines: 4,
      decoration: InputDecoration(labelText: widget.labelText),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Hủy'),
      ),
      FilledButton(
        onPressed: () {
          final text = _controller.text.trim();
          if (widget.requireNonEmpty && text.isEmpty) return;
          Navigator.of(context).pop(text);
        },
        child: Text(widget.confirmLabel),
      ),
    ],
  );
}
