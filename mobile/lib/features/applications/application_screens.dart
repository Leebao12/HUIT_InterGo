import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_navigation_bar.dart';
import '../../app/theme.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/app_skeletons.dart';
import '../auth/auth_models.dart';
import '../auth/auth_providers.dart';
import '../jobs/jobs_providers.dart';
import '../jobs/job_models.dart';
import '../profile/profile_providers.dart';
import 'application_providers.dart';

class ApplyToJobScreen extends ConsumerStatefulWidget {
  const ApplyToJobScreen({required this.jobId, super.key});
  final String jobId;

  @override
  ConsumerState<ApplyToJobScreen> createState() => _ApplyToJobScreenState();
}

class _ApplyToJobScreenState extends ConsumerState<ApplyToJobScreen> {
  Map<String, dynamic>? _profile;
  Map<String, dynamic>? _job;
  List<ScreeningQuestionModel> _questions = const [];
  final Map<String, TextEditingController> _answerControllers = {};
  String _documentSource = 'ELECTRONIC_PROFILE';
  bool _shareConsent = false;
  bool _loading = true;
  bool _submitting = false;
  String? _error;
  late final String _idempotencyKey = _createIdempotencyKey();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _answerControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<String> _token() async {
    final token = await ref.read(firebaseIdTokenProvider.future);
    if (token == null || token.isEmpty) {
      throw const ApiFailure(code: 'AUTHENTICATION_REQUIRED', statusCode: 401);
    }
    return token;
  }

  Future<void> _load() async {
    try {
      final token = await _token();
      final results = await Future.wait<Object>([
        ref.read(profileRepositoryProvider).profile(token: token),
        ref
            .read(jobsRepositoryProvider)
            .detail(token: token, jobId: widget.jobId),
      ]);
      if (!mounted) return;
      final profile = results[0] as Map<String, dynamic>;
      final job = results[1] as JobCardModel;
      final hasCv = (profile['primaryCv'] as Map?)?['id'] != null;
      setState(() {
        _profile = profile;
        _job = {
          'title': job.displayTitle,
          'companyName': job.displayCompanyName,
          'deadline': job.applicationDeadline,
        };
        _questions = job.screeningQuestions;
        for (final c in _answerControllers.values) {
          c.dispose();
        }
        _answerControllers.clear();
        for (final q in _questions) {
          _answerControllers[q.id] = TextEditingController();
        }
        if (hasCv) _documentSource = 'PRIMARY_CV';
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _message(error);
        _loading = false;
      });
    }
  }

  Future<void> _submit() async {
    for (final q in _questions) {
      if (q.required &&
          (_answerControllers[q.id]?.text.trim().isEmpty ?? true)) {
        setState(
          () => _error = 'Vui lòng trả lời câu hỏi bắt buộc: "${q.question}"',
        );
        return;
      }
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final answers = _questions
          .map(
            (q) => {
              'questionId': q.id,
              'question': q.question,
              'answer': _answerControllers[q.id]?.text.trim() ?? '',
            },
          )
          .where((a) => (a['answer'] as String).isNotEmpty)
          .toList(growable: false);
      final application = await ref
          .read(applicationRepositoryProvider)
          .create(
            token: await _token(),
            jobId: widget.jobId,
            idempotencyKey: _idempotencyKey,
            documentSource: _documentSource,
            shareConsentAccepted: _shareConsent,
            screeningAnswers: answers,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Đã gửi hồ sơ ứng tuyển.')));
      context.pushReplacement('/candidate/applications/${application['id']}');
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Ứng tuyển')),
    body: _loading
        ? const DetailPageSkeleton()
        : _error != null && _profile == null
        ? _ApplicationMessage(message: _error!, onRetry: _load)
        : ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: ListTile(
                  leading: const Icon(Icons.work_outline),
                  title: Text(_job?['title'] as String? ?? 'Công việc'),
                  subtitle: Text(_job?['companyName'] as String? ?? ''),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Hồ sơ sẽ được lưu cùng đơn ứng tuyển.',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              RadioGroup<String>(
                groupValue: _documentSource,
                onChanged: (value) => setState(() => _documentSource = value!),
                child: Column(
                  children: [
                    RadioListTile<String>(
                      value: 'PRIMARY_CV',
                      enabled: (_profile?['primaryCv'] as Map?)?['id'] != null,
                      title: const Text('CV PDF chính'),
                      subtitle: Text(
                        (_profile?['primaryCv'] as Map?)?['id'] == null
                            ? 'Tải CV PDF trong hồ sơ trước khi chọn.'
                            : 'Sử dụng CV PDF đã tải lên.',
                      ),
                    ),
                    const RadioListTile<String>(
                      value: 'ELECTRONIC_PROFILE',
                      title: Text('Tạo PDF từ hồ sơ điện tử'),
                      subtitle: Text('Tạo bản PDF tại thời điểm ứng tuyển.'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              if (_questions.isNotEmpty) ...[
                Text(
                  'Câu hỏi sàng lọc từ nhà tuyển dụng',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                for (final q in _questions) ...[
                  TextField(
                    controller: _answerControllers[q.id],
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: q.required ? '${q.question} *' : q.question,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
              const SizedBox(height: 4),
              CheckboxListTile(
                value: _shareConsent,
                onChanged: (value) =>
                    setState(() => _shareConsent = value ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text(
                  'Xác nhận chia sẻ hồ sơ đã chọn với nhà tuyển dụng',
                ),
                subtitle: const Text(
                  'Bản xác nhận kỹ thuật tạm thời; nội dung chính sách cuối cùng đang chờ phê duyệt.',
                ),
              ),
              if (_error != null) _InlineError(_error!),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _submitting ? null : _submit,
                icon: _submitting
                    ? const ButtonLoadingDots(size: 5)
                    : const Icon(Icons.send_outlined),
                label: Text(_submitting ? 'Đang gửi…' : 'Gửi hồ sơ'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => context.push('/candidate/profile'),
                child: const Text('Kiểm tra hồ sơ ứng viên'),
              ),
            ],
          ),
  );
}

class ApplicationsScreen extends ConsumerStatefulWidget {
  const ApplicationsScreen({required this.role, super.key});
  final UserRole role;

  @override
  ConsumerState<ApplicationsScreen> createState() => _ApplicationsScreenState();
}

class _ApplicationsScreenState extends ConsumerState<ApplicationsScreen> {
  late Future<List<Map<String, dynamic>>> _applications;

  @override
  void initState() {
    super.initState();
    _applications = _load();
  }

  Future<String> _token() async {
    final token = await ref.read(firebaseIdTokenProvider.future);
    if (token == null || token.isEmpty) {
      throw const ApiFailure(code: 'AUTHENTICATION_REQUIRED', statusCode: 401);
    }
    return token;
  }

  Future<List<Map<String, dynamic>>> _load() async =>
      (await ref
              .read(applicationRepositoryProvider)
              .list(token: await _token()))
          .items;

  void _reload() {
    setState(() {
      _applications = _load();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: Navigator.of(context).canPop() || widget.role != UserRole.candidate
          ? null
          : BackButton(onPressed: () => context.go('/candidate')),
      title: Text(
        widget.role == UserRole.candidate
            ? 'Đơn ứng tuyển của tôi'
            : 'Hồ sơ ứng viên',
      ),
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _applications,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const JobListSkeleton();
        }
        if (snapshot.hasError) {
          return _ApplicationMessage(
            message: _message(snapshot.error),
            onRetry: _reload,
          );
        }
        final items = snapshot.data ?? const [];
        if (items.isEmpty) {
          return _ApplicationMessage(
            message: widget.role == UserRole.candidate
                ? 'Bạn chưa gửi đơn ứng tuyển nào.'
                : 'Chưa có ứng viên ứng tuyển.',
            action: widget.role == UserRole.candidate
                ? FilledButton(
                    onPressed: () => context.go('/candidate'),
                    child: const Text('Khám phá công việc'),
                  )
                : null,
          );
        }
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final item = items[index];
              final id = item['id'] as String;
              final recruiter = widget.role == UserRole.recruiter;
              final route = recruiter
                  ? '/recruiter/applications/$id'
                  : '/candidate/applications/$id';
              return _ApplicationListCard(
                item: item,
                onTap: () async {
                  await context.push(route);
                  if (mounted) _reload();
                },
              );
            },
          ),
        );
      },
    ),
    bottomNavigationBar: InternGoNavigationBar(
      role: widget.role,
      selectedIndex: 2,
    ),
  );
}

class _ApplicationListCard extends StatelessWidget {
  const _ApplicationListCard({required this.item, required this.onTap});

  final Map<String, dynamic> item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final theme = Theme.of(context);
    final status = item['status'] as String? ?? '';
    final (foreground, background, icon) = switch (status) {
      'SUBMITTED' => (
        theme.colorScheme.primary,
        theme.colorScheme.primaryContainer,
        Icons.send_outlined,
      ),
      'REVIEWING' => (
        colors.warningText,
        colors.warningSurface,
        Icons.manage_search_outlined,
      ),
      'INTERVIEW' => (
        theme.brightness == Brightness.dark
            ? const Color(0xFFD8B4FE)
            : const Color(0xFF6D28D9),
        theme.brightness == Brightness.dark
            ? const Color(0xFF302044)
            : const Color(0xFFF3E8FF),
        Icons.forum_outlined,
      ),
      'HIRED' => (
        colors.success,
        colors.successSurface,
        Icons.check_circle_outline,
      ),
      'REJECTED' => (
        colors.danger,
        colors.dangerSurface,
        Icons.cancel_outlined,
      ),
      _ => (
        theme.colorScheme.onSurfaceVariant,
        theme.colorScheme.surfaceContainerHighest,
        Icons.history_outlined,
      ),
    };
    final id = item['id'] as String;
    final shortId = id.length > 6 ? id.substring(id.length - 6) : id;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: foreground, width: 4)),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      item['jobTitle'] as String? ?? 'Đơn ứng tuyển',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.business_outlined,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      item['companyName'] as String? ?? 'Công ty',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 16, color: foreground),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        _status(status),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: foreground,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  Text(
                    'Nộp ngày ${_date(item['submittedAt'])}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    'Mã hồ sơ #${shortId.toUpperCase()}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ApplicationDetailScreen extends ConsumerStatefulWidget {
  const ApplicationDetailScreen({
    required this.applicationId,
    required this.role,
    super.key,
  });
  final String applicationId;
  final UserRole role;

  @override
  ConsumerState<ApplicationDetailScreen> createState() =>
      _ApplicationDetailScreenState();
}

class _ApplicationDetailScreenState
    extends ConsumerState<ApplicationDetailScreen> {
  Map<String, dynamic>? _application;
  Map<String, dynamic>? _snapshot;
  Map<String, dynamic>? _job;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<String> _token() async {
    final token = await ref.read(firebaseIdTokenProvider.future);
    if (token == null || token.isEmpty) {
      throw const ApiFailure(code: 'AUTHENTICATION_REQUIRED', statusCode: 401);
    }
    return token;
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final token = await _token();
      final repository = ref.read(applicationRepositoryProvider);
      Map<String, dynamic> application;
      if (widget.role == UserRole.recruiter) {
        try {
          application = await repository.open(
            token: token,
            applicationId: widget.applicationId,
          );
        } on ApiFailure catch (error) {
          if (error.statusCode != 409 &&
              error.code != 'APPLICATION_STATE_INVALID') {
            rethrow;
          }
          application = await repository.detail(
            token: token,
            applicationId: widget.applicationId,
          );
        }
      } else {
        application = await repository.detail(
          token: token,
          applicationId: widget.applicationId,
        );
      }
      final results = await Future.wait<Object?>([
        repository.snapshot(token: token, applicationId: widget.applicationId),
        ref
            .read(jobsRepositoryProvider)
            .detail(token: token, jobId: application['jobId'] as String)
            .then<Object?>((job) => job)
            .catchError((_) => null),
      ]);
      if (!mounted) return;
      final job = results[1] as JobCardModel?;
      setState(() {
        _application = application;
        _snapshot = results[0] as Map<String, dynamic>;
        _job = {
          'title': stripBracketedMetadata(
            application['jobTitle'] as String? ?? 'Tin tuyển dụng',
            fallback: 'Tin tuyển dụng',
          ),
          'companyName': stripBracketedMetadata(
            application['companyName'] as String? ?? '',
            fallback: 'Doanh nghiệp',
          ),
        };
        if (job != null) {
          _job = {
            'title': job.displayTitle,
            'companyName': job.displayCompanyName,
          };
        }
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _message(error);
        _loading = false;
      });
    }
  }

  Future<void> _withdraw() async {
    final values = await _reasonDialog(
      context,
      title: 'Rút đơn ứng tuyển',
      codes: const {
        'OTHER_OFFER': 'Đã nhận cơ hội khác',
        'CHANGE_OF_PLAN': 'Thay đổi kế hoạch',
        'PERSONAL_REASON': 'Lý do cá nhân',
        'OTHER': 'Lý do khác',
      },
    );
    if (values == null) return;
    try {
      await ref
          .read(applicationRepositoryProvider)
          .withdraw(
            token: await _token(),
            applicationId: widget.applicationId,
            reasonCode: values.$1,
            reasonDetail: values.$2,
          );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_message(error))));
    }
  }

  Future<void> _process(String status) async {
    String? code;
    String? detail;
    if (status == 'REJECTED') {
      final values = await _reasonDialog(
        context,
        title: 'Lý do từ chối',
        codes: const {
          'REQUIREMENTS_MISMATCH': 'Chưa phù hợp với yêu cầu',
          'POSITION_FILLED': 'Đã tuyển đủ vị trí',
          'OTHER': 'Lý do khác',
        },
      );
      if (values == null) return;
      (code, detail) = values;
    } else {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Xác nhận tuyển dụng'),
          content: const Text('Chuyển đơn này sang trạng thái Đã tuyển?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Quay lại'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Xác nhận'),
            ),
          ],
        ),
      );
      if (accepted != true) return;
    }
    try {
      await ref
          .read(applicationRepositoryProvider)
          .process(
            token: await _token(),
            applicationId: widget.applicationId,
            status: status,
            reasonCode: code,
            reasonDetail: detail,
          );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_message(error))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final application = _application;
    final status = application?['status'] as String? ?? '';
    final profile = (_snapshot?['profile'] as Map?)?['profile'] as Map?;
    final isRecruiter = widget.role == UserRole.recruiter;
    final canWithdraw =
        widget.role == UserRole.candidate &&
        (status == 'SUBMITTED' || status == 'REVIEWING');
    final canProcess = isRecruiter && status == 'REVIEWING';
    final canSchedule =
        isRecruiter && (status == 'REVIEWING' || status == 'INTERVIEW');
    return Scaffold(
      appBar: AppBar(
        leading: Navigator.of(context).canPop()
            ? null
            : BackButton(
                onPressed: () => context.go(
                  widget.role == UserRole.candidate
                      ? '/candidate/applications'
                      : '/recruiter/applications',
                ),
              ),
        title: const Text('Đơn ứng tuyển'),
      ),
      body: _loading
          ? const DetailPageSkeleton()
          : _error != null
          ? _ApplicationMessage(message: _error!, onRetry: _load)
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.work_outline),
                    title: Text(_job?['title'] as String? ?? 'Tin tuyển dụng'),
                    subtitle: Text(
                      '${_job?['companyName'] ?? ''}\n${_status(status)} · ${_date(application?['submittedAt'])}',
                    ),
                    isThreeLine: true,
                  ),
                ),
                if (application?['reasonCode'] != null)
                  ListTile(
                    title: const Text('Lý do kết thúc'),
                    subtitle: Text(
                      '${application?['reasonCode']} ${application?['reasonDetail'] ?? ''}',
                    ),
                  ),
                const SizedBox(height: 8),
                if (profile != null) ...[
                  Text(
                    'Hồ sơ tại thời điểm ứng tuyển',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  _ProfileSnapshot(profile: Map<String, dynamic>.from(profile)),
                ],
                if (_snapshot?['document'] is Map &&
                    ((_snapshot!['document'] as Map)['id'] as String?) != null)
                  OutlinedButton.icon(
                    onPressed: () {
                      final fileId =
                          (_snapshot!['document'] as Map)['id'] as String;
                      context.push(
                        '${widget.role == UserRole.candidate ? '/candidate' : '/recruiter'}/applications/${widget.applicationId}/snapshot/$fileId',
                      );
                    },
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('Xem tài liệu tại thời điểm ứng tuyển'),
                  ),
                if (application?['screeningAnswers'] is List &&
                    (application!['screeningAnswers'] as List).isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Câu trả lời sàng lọc',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  for (final item
                      in (application['screeningAnswers'] as List)
                          .whereType<Map>())
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text(item['question'] as String? ?? 'Câu hỏi'),
                        subtitle: Text(item['answer'] as String? ?? ''),
                      ),
                    ),
                ],
                if (application?['statusHistory'] is List) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Lịch sử trạng thái',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  for (final entry in application!['statusHistory'] as List)
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.circle, size: 10),
                      title: Text(_status(entry['toStatus'] as String? ?? '')),
                      subtitle: Text(_date(entry['occurredAt'])),
                    ),
                ],
                const SizedBox(height: 12),
                if (canWithdraw)
                  OutlinedButton.icon(
                    onPressed: _withdraw,
                    icon: const Icon(Icons.undo_outlined),
                    label: const Text('Rút đơn'),
                  ),
                if (canSchedule)
                  OutlinedButton.icon(
                    onPressed: () => context.push(
                      '/recruiter/applications/${widget.applicationId}/interviews/new',
                    ),
                    icon: const Icon(Icons.event_outlined),
                    label: const Text('Lên lịch phỏng vấn'),
                  ),
                if (isRecruiter)
                  OutlinedButton.icon(
                    onPressed: () => context.push('/recruiter/interviews'),
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: const Text('Quản lý phỏng vấn'),
                  ),
                if (canProcess) ...[
                  FilledButton.icon(
                    onPressed: () => _process('HIRED'),
                    icon: const Icon(Icons.verified_outlined),
                    label: const Text('Đánh dấu đã tuyển'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _process('REJECTED'),
                    icon: const Icon(Icons.person_off_outlined),
                    label: const Text('Từ chối ứng viên'),
                  ),
                ],
                if (widget.role == UserRole.candidate && status == 'INTERVIEW')
                  OutlinedButton.icon(
                    onPressed: () => context.push('/candidate/interviews'),
                    icon: const Icon(Icons.event_outlined),
                    label: const Text('Xem lịch phỏng vấn'),
                  ),
              ],
            ),
    );
  }
}

class _ProfileSnapshot extends StatelessWidget {
  const _ProfileSnapshot({required this.profile});
  final Map<String, dynamic> profile;

  @override
  Widget build(BuildContext context) {
    final educations = (profile['educations'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => item['institution'] ?? item['program'])
        .whereType<String>()
        .toList();
    final experiences = (profile['experiences'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => item['title'] ?? item['organization'])
        .whereType<String>()
        .toList();
    final skills = (profile['skills'] as List? ?? const []).whereType<String>();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              profile['fullName'] as String? ?? 'Ứng viên',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if ((profile['email'] as String? ?? '').isNotEmpty)
              Text(profile['email'] as String),
            if ((profile['phone'] as String? ?? '').isNotEmpty)
              Text(profile['phone'] as String),
            if ((profile['introduction'] as String? ?? '').isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(profile['introduction'] as String),
            ],
            if (educations.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Học vấn: ${educations.join(' · ')}'),
            ],
            if (experiences.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Kinh nghiệm: ${experiences.join(' · ')}'),
            ],
            if (skills.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Kỹ năng: ${skills.join(' · ')}'),
            ],
          ],
        ),
      ),
    );
  }
}

class _ApplicationMessage extends StatelessWidget {
  const _ApplicationMessage({required this.message, this.onRetry, this.action});
  final String message;
  final VoidCallback? onRetry;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 12), action!],
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Thử lại')),
          ],
        ],
      ),
    ),
  );
}

class _InlineError extends StatelessWidget {
  const _InlineError(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Text(
      message,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}

Future<(String, String?)?> _reasonDialog(
  BuildContext context, {
  required String title,
  required Map<String, String> codes,
}) async {
  var code = codes.keys.first;
  var detail = '';
  final result = await showDialog<(String, String?)>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: code,
              isExpanded: true,
              items: codes.entries
                  .map(
                    (entry) => DropdownMenuItem(
                      value: entry.key,
                      child: Text(
                        entry.value,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(growable: false),
              onChanged: (value) => setDialogState(() => code = value!),
            ),
            if (code == 'OTHER')
              TextField(
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Mô tả lý do'),
                onChanged: (value) => detail = value,
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              if (code == 'OTHER' && detail.trim().isEmpty) return;
              Navigator.pop(context, (code, detail.trim()));
            },
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    ),
  );
  return result;
}

String _createIdempotencyKey() {
  final random = Random.secure();
  final suffix = List.generate(
    4,
    (_) => random.nextInt(1 << 32).toRadixString(16),
  ).join();
  return '${DateTime.now().microsecondsSinceEpoch}-$suffix';
}

String _status(String value) => switch (value) {
  'SUBMITTED' => 'Đã gửi',
  'REVIEWING' => 'Đang xét duyệt',
  'INTERVIEW' => 'Đang phỏng vấn',
  'HIRED' => 'Đã tuyển',
  'REJECTED' => 'Không được chọn',
  'WITHDRAWN' => 'Đã rút đơn',
  _ => value,
};

String _date(Object? value) {
  if (value is! String) return '—';
  final date = DateTime.tryParse(value)?.toLocal();
  if (date == null) return '—';
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

String _message(Object? error) => error is ApiFailure
    ? error.message
    : 'Không thể tải dữ liệu ứng tuyển. Vui lòng thử lại.';
