import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_client.dart';
import '../../core/widgets/app_skeletons.dart';
import '../auth/auth_models.dart';
import '../auth/auth_providers.dart';
import 'interview_providers.dart';

class InterviewsScreen extends ConsumerStatefulWidget {
  const InterviewsScreen({required this.role, super.key});
  final UserRole role;

  @override
  ConsumerState<InterviewsScreen> createState() => _InterviewsScreenState();
}

class _InterviewsScreenState extends ConsumerState<InterviewsScreen> {
  late Future<List<Map<String, dynamic>>> _interviews;

  @override
  void initState() {
    super.initState();
    _interviews = _load();
  }

  Future<String> _token() async {
    final user = await ref.read(firebaseUserProvider.future);
    final token = await user?.getIdToken();
    if (token == null || token.isEmpty) {
      throw const ApiFailure(code: 'AUTHENTICATION_REQUIRED', statusCode: 401);
    }
    return token;
  }

  Future<List<Map<String, dynamic>>> _load() async =>
      (await ref.read(interviewRepositoryProvider).list(token: await _token()))
          .items;

  void _reload() => setState(() {
        _interviews = _load();
      });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Phỏng vấn')),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _interviews,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const JobListSkeleton();
        }
        if (snapshot.hasError) {
          return _InterviewMessage(
            message: _message(snapshot.error),
            onRetry: _reload,
          );
        }
        final items = snapshot.data ?? const [];
        if (items.isEmpty) {
          return const _InterviewMessage(message: 'Chưa có lịch phỏng vấn.');
        }
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final interview = items[index];
              final id = interview['id'] as String;
              final base = widget.role == UserRole.candidate
                  ? '/candidate/interviews'
                  : '/recruiter/interviews';
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.event_outlined),
                  title: Text(
                    'Vòng ${interview['roundNumber']} · ${_status(interview['status'] as String? ?? '')}',
                  ),
                  subtitle: Text(_dateTime(interview['scheduledStart'])),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('$base/$id'),
                ),
              );
            },
          ),
        );
      },
    ),
  );
}

class ScheduleInterviewScreen extends ConsumerStatefulWidget {
  const ScheduleInterviewScreen({required this.applicationId, super.key});
  final String applicationId;

  @override
  ConsumerState<ScheduleInterviewScreen> createState() =>
      _ScheduleInterviewScreenState();
}

class _ScheduleInterviewScreenState
    extends ConsumerState<ScheduleInterviewScreen> {
  DateTime? _start;
  DateTime? _end;
  final _mode = TextEditingController();
  final _location = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _mode.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<String> _token() async {
    final user = await ref.read(firebaseUserProvider.future);
    final token = await user?.getIdToken();
    if (token == null || token.isEmpty) {
      throw const ApiFailure(code: 'AUTHENTICATION_REQUIRED', statusCode: 401);
    }
    return token;
  }

  Future<DateTime?> _pickDateTime(DateTime? initial) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 730)),
      initialDate: initial ?? now.add(const Duration(days: 1)),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        initial ?? DateTime(date.year, date.month, date.day, 9),
      ),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _save() async {
    final start = _start;
    final end = _end;
    if (start == null || end == null || !end.isAfter(start)) {
      setState(() => _error = 'Chọn thời điểm bắt đầu và kết thúc hợp lệ.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final interview = await ref
          .read(interviewRepositoryProvider)
          .schedule(
            token: await _token(),
            applicationId: widget.applicationId,
            start: start,
            end: end,
            modeKey: _mode.text,
            locationOrLink: _location.text,
          );
      if (!mounted) return;
      context.go('/recruiter/interviews/${interview['id']}');
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Lên lịch phỏng vấn')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Bắt đầu'),
          subtitle: Text(_dateTime(_start)),
          trailing: const Icon(Icons.calendar_month_outlined),
          onTap: () async {
            final value = await _pickDateTime(_start);
            if (value != null) setState(() => _start = value);
          },
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Kết thúc'),
          subtitle: Text(_dateTime(_end)),
          trailing: const Icon(Icons.calendar_month_outlined),
          onTap: () async {
            final value = await _pickDateTime(_end ?? _start);
            if (value != null) setState(() => _end = value);
          },
        ),
        TextFormField(
          controller: _mode,
          decoration: const InputDecoration(
            labelText: 'Hình thức (không bắt buộc)',
          ),
        ),
        TextFormField(
          controller: _location,
          decoration: const InputDecoration(
            labelText: 'Địa điểm hoặc liên kết (không bắt buộc)',
          ),
        ),
        if (_error != null) _InlineInterviewError(_error!),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: const Icon(Icons.event_available_outlined),
          label: Text(_saving ? 'Đang lưu…' : 'Gửi lịch chờ ứng viên xác nhận'),
        ),
      ],
    ),
  );
}

class InterviewDetailScreen extends ConsumerStatefulWidget {
  const InterviewDetailScreen({
    required this.interviewId,
    required this.role,
    super.key,
  });
  final String interviewId;
  final UserRole role;

  @override
  ConsumerState<InterviewDetailScreen> createState() =>
      _InterviewDetailScreenState();
}

class _InterviewDetailScreenState extends ConsumerState<InterviewDetailScreen> {
  Map<String, dynamic>? _interview;
  Map<String, dynamic>? _evaluation;
  List<Map<String, dynamic>> _notes = const [];
  bool _loading = true;
  bool _actionInProgress = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<String> _token() async {
    final user = await ref.read(firebaseUserProvider.future);
    final token = await user?.getIdToken();
    if (token == null || token.isEmpty) {
      throw const ApiFailure(code: 'AUTHENTICATION_REQUIRED', statusCode: 401);
    }
    return token;
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final token = await _token();
      final repository = ref.read(interviewRepositoryProvider);
      final interview = await repository.detail(
        token: token,
        interviewId: widget.interviewId,
      );
      Map<String, dynamic>? evaluation;
      List<Map<String, dynamic>> notes = const [];
      if (widget.role == UserRole.recruiter) {
        if (interview['status'] == 'COMPLETED') {
          try {
            evaluation = await repository.evaluation(
              token: token,
              interviewId: widget.interviewId,
            );
          } on ApiFailure catch (error) {
            if (error.statusCode != 404) rethrow;
          }
        }
        notes = await repository.internalNotes(
          token: token,
          interviewId: widget.interviewId,
        );
      }
      if (!mounted) return;
      setState(() {
        _interview = interview;
        _evaluation = evaluation;
        _notes = notes;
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

  Future<void> _action(Future<Object?> Function(String token) action) async {
    if (_actionInProgress) return;
    setState(() => _actionInProgress = true);
    try {
      await action(await _token());
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_message(error))));
    } finally {
      if (mounted) setState(() => _actionInProgress = false);
    }
  }

  Future<void> _confirm() => _action(
    (token) => ref
        .read(interviewRepositoryProvider)
        .confirm(token: token, interviewId: widget.interviewId),
  );

  Future<void> _acceptReschedule() => _action(
    (token) => ref
        .read(interviewRepositoryProvider)
        .acceptReschedule(token: token, interviewId: widget.interviewId),
  );

  Future<void> _cancel() async {
    final values = await showInterviewReasonDialog(
      context,
      title: 'Hủy phỏng vấn',
      codes: const {
        'SCHEDULE_CONFLICT': 'Trùng lịch',
        'PERSONAL_REASON': 'Lý do cá nhân',
        'TECHNICAL_ISSUE': 'Sự cố kỹ thuật',
        'OTHER': 'Lý do khác',
      },
      detailForOther: true,
    );
    if (values == null) return;
    await _action(
      (token) => ref
          .read(interviewRepositoryProvider)
          .cancel(
            token: token,
            interviewId: widget.interviewId,
            reasonCode: values.$1,
            reasonDetail: values.$2,
          ),
    );
  }

  Future<void> _rescheduleRequest() async {
    final proposed = await _scheduleDialog(
      context,
      title: 'Đề xuất thời gian khác',
    );
    if (proposed == null) return;
    if (!mounted) return;
    final values = await showInterviewReasonDialog(
      context,
      title: 'Lý do đổi lịch',
      codes: const {
        'SCHEDULE_CONFLICT': 'Trùng lịch',
        'PERSONAL_REASON': 'Lý do cá nhân',
        'TECHNICAL_ISSUE': 'Sự cố kỹ thuật',
        'OTHER': 'Lý do khác',
      },
      detailForOther: true,
    );
    if (values == null) return;
    await _action(
      (token) => ref
          .read(interviewRepositoryProvider)
          .requestReschedule(
            token: token,
            interviewId: widget.interviewId,
            start: proposed.$1,
            end: proposed.$2,
            reasonCode: values.$1,
            reasonDetail: values.$2,
          ),
    );
  }

  Future<void> _changeSchedule() async {
    final proposed = await _scheduleDialog(
      context,
      title: 'Đổi thời gian phỏng vấn',
    );
    if (proposed == null) return;
    await _action(
      (token) => ref
          .read(interviewRepositoryProvider)
          .changeSchedule(
            token: token,
            interviewId: widget.interviewId,
            start: proposed.$1,
            end: proposed.$2,
          ),
    );
  }

  Future<void> _attendance(String outcome) async {
    String? code;
    String? detail;
    if (outcome == 'NOT_HELD') {
      final values = await showInterviewReasonDialog(
        context,
        title: 'Lý do buổi phỏng vấn không diễn ra',
        codes: const {
          'CANDIDATE_UNAVAILABLE': 'Ứng viên không thể tham dự',
          'RECRUITER_UNAVAILABLE': 'Nhà tuyển dụng không thể tham dự',
          'OTHER': 'Lý do khác',
        },
        detailForOther: true,
      );
      if (values == null) return;
      (code, detail) = values;
    }
    await _action(
      (token) => ref
          .read(interviewRepositoryProvider)
          .attendance(
            token: token,
            interviewId: widget.interviewId,
            outcome: outcome,
            reasonCode: code,
            reasonDetail: detail,
          ),
    );
  }

  Future<void> _evaluate() async {
    final scores = await _evaluationDialog(context);
    if (scores == null) return;
    await _action(
      (token) => ref
          .read(interviewRepositoryProvider)
          .submitEvaluation(
            token: token,
            interviewId: widget.interviewId,
            scores: scores,
          ),
    );
  }

  Future<void> _addNote() async {
    final text = await _noteDialog(context);
    if (text == null) return;
    await _action(
      (token) => ref
          .read(interviewRepositoryProvider)
          .addInternalNote(
            token: token,
            interviewId: widget.interviewId,
            text: text,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final interview = _interview;
    final status = interview?['status'] as String? ?? '';
    final candidate = widget.role == UserRole.candidate;
    final active = const {
      'PENDING_CONFIRMATION',
      'CONFIRMED',
      'RESCHEDULE_REQUESTED',
    }.contains(status);
    final scheduledStart = DateTime.tryParse(
      interview?['scheduledStart'] as String? ?? '',
    )?.toLocal();
    final canRecordAttendance =
        !candidate &&
        status == 'CONFIRMED' &&
        scheduledStart != null &&
        !DateTime.now().isBefore(scheduledStart);
    return Scaffold(
      appBar: AppBar(title: const Text('Chi tiết phỏng vấn')),
      body: _loading
          ? const DetailPageSkeleton()
          : _error != null
          ? _InterviewMessage(message: _error!, onRetry: _load)
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.event_outlined),
                        title: Text(
                          'Vòng ${interview?['roundNumber']} · ${_status(status)}',
                        ),
                        subtitle: Text(
                          '${_dateTime(interview?['scheduledStart'])} – ${_time(interview?['scheduledEnd'])}',
                        ),
                      ),
                      if (interview?['modeKey'] != null ||
                          interview?['locationOrLink'] != null)
                        ListTile(
                          title: Text(
                            interview?['modeKey'] as String? ??
                                'Địa điểm / liên kết',
                          ),
                          subtitle: Text(
                            interview?['locationOrLink'] as String? ?? '',
                          ),
                        ),
                      if (interview?['proposedStart'] != null)
                        ListTile(
                          leading: const Icon(Icons.update_outlined),
                          title: const Text('Thời gian được đề xuất'),
                          subtitle: Text(
                            '${_dateTime(interview?['proposedStart'])} – ${_time(interview?['proposedEnd'])}',
                          ),
                        ),
                      if (interview?['overdue'] == true)
                        const ListTile(
                          title: Text(
                            'Buổi phỏng vấn đã qua giờ kết thúc; nhà tuyển dụng cần ghi nhận kết quả.',
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                if (candidate && status == 'PENDING_CONFIRMATION')
                  FilledButton.icon(
                    onPressed: _actionInProgress ? null : _confirm,
                    icon: _actionInProgress
                        ? const ButtonLoadingDots(size: 5)
                        : const Icon(Icons.check_circle_outline),
                    label: Text(
                      _actionInProgress
                          ? 'Đang xác nhận...'
                          : 'Xác nhận tham gia',
                    ),
                  ),
                if (candidate && status == 'CONFIRMED')
                  OutlinedButton.icon(
                    onPressed: _rescheduleRequest,
                    icon: const Icon(Icons.update_outlined),
                    label: const Text('Đề xuất đổi lịch'),
                  ),
                if (!candidate && status == 'RESCHEDULE_REQUESTED')
                  FilledButton.icon(
                    onPressed: _acceptReschedule,
                    icon: const Icon(Icons.event_available_outlined),
                    label: const Text('Chấp nhận lịch đề xuất'),
                  ),
                if (!candidate && status == 'CONFIRMED')
                  OutlinedButton.icon(
                    onPressed: _changeSchedule,
                    icon: const Icon(Icons.edit_calendar_outlined),
                    label: const Text('Đổi lịch và chờ xác nhận'),
                  ),
                if (active)
                  OutlinedButton.icon(
                    onPressed: _cancel,
                    icon: const Icon(Icons.event_busy_outlined),
                    label: const Text('Hủy phỏng vấn'),
                  ),
                if (canRecordAttendance) ...[
                  FilledButton.icon(
                    onPressed: () => _attendance('COMPLETED'),
                    icon: const Icon(Icons.done_all),
                    label: const Text('Ghi nhận đã diễn ra'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _attendance('NOT_HELD'),
                    icon: const Icon(Icons.event_busy_outlined),
                    label: const Text('Ghi nhận không diễn ra'),
                  ),
                ],
                if (!candidate && status == 'COMPLETED' && _evaluation == null)
                  FilledButton.icon(
                    onPressed: _evaluate,
                    icon: const Icon(Icons.rate_review_outlined),
                    label: const Text('Gửi đánh giá'),
                  ),
                if (_evaluation != null)
                  ListTile(
                    title: const Text('Điểm trung bình'),
                    subtitle: Text('${_evaluation?['overallMean'] ?? '—'} / 5'),
                  ),
                if (!candidate) ...[
                  const Divider(height: 28),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Ghi chú nội bộ',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      IconButton(
                        onPressed: _addNote,
                        icon: const Icon(Icons.add_comment_outlined),
                      ),
                    ],
                  ),
                  for (final note in _notes)
                    ListTile(
                      leading: const Icon(Icons.notes_outlined),
                      title: Text(note['text'] as String? ?? ''),
                      subtitle: Text(
                        'Bản ${note['version']} · ${_dateTime(note['updatedAt'])}',
                      ),
                    ),
                ],
                const SizedBox(height: 8),
                Text('Lịch sử', style: Theme.of(context).textTheme.titleMedium),
                for (final item in interview?['history'] as List? ?? const [])
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.circle, size: 10),
                    title: Text(_status(item['toStatus'] as String? ?? '')),
                    subtitle: Text(_dateTime(item['occurredAt'])),
                  ),
              ],
            ),
    );
  }
}

Future<(DateTime, DateTime)?> _scheduleDialog(
  BuildContext context, {
  required String title,
}) async {
  final now = DateTime.now();
  DateTime? start;
  DateTime? end;
  Future<DateTime?> pick(DateTime? current) async {
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 730)),
      initialDate: current ?? now.add(const Duration(days: 1)),
    );
    if (date == null || !context.mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        current ?? DateTime(date.year, date.month, date.day, 9),
      ),
    );
    return time == null
        ? null
        : DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  return showDialog<(DateTime, DateTime)>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: () async {
                final value = await pick(start);
                if (value != null) setDialogState(() => start = value);
              },
              child: Text('Bắt đầu: ${_dateTime(start)}'),
            ),
            TextButton(
              onPressed: () async {
                final value = await pick(end ?? start);
                if (value != null) setDialogState(() => end = value);
              },
              child: Text('Kết thúc: ${_dateTime(end)}'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: start != null && end != null && end!.isAfter(start!)
                ? () => Navigator.pop(context, (start!, end!))
                : null,
            child: const Text('Tiếp tục'),
          ),
        ],
      ),
    ),
  );
}

Future<(String, String?)?> showInterviewReasonDialog(
  BuildContext context, {
  required String title,
  required Map<String, String> codes,
  bool detailForOther = false,
}) => showDialog<(String, String?)>(
  context: context,
  builder: (context) => _InterviewReasonDialog(
    title: title,
    codes: codes,
    detailForOther: detailForOther,
  ),
);

class _InterviewReasonDialog extends StatefulWidget {
  const _InterviewReasonDialog({
    required this.title,
    required this.codes,
    required this.detailForOther,
  });

  final String title;
  final Map<String, String> codes;
  final bool detailForOther;

  @override
  State<_InterviewReasonDialog> createState() => _InterviewReasonDialogState();
}

class _InterviewReasonDialogState extends State<_InterviewReasonDialog> {
  late final TextEditingController _detail;
  late String _code;

  @override
  void initState() {
    super.initState();
    _code = widget.codes.keys.first;
    _detail = TextEditingController();
  }

  @override
  void dispose() {
    _detail.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DropdownButtonFormField<String>(
          initialValue: _code,
          items: widget.codes.entries
              .map(
                (entry) => DropdownMenuItem(
                  value: entry.key,
                  child: Text(entry.value),
                ),
              )
              .toList(),
          onChanged: (value) => setState(() => _code = value!),
        ),
        if (widget.detailForOther && _code == 'OTHER')
          TextField(
            controller: _detail,
            maxLines: 3,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Mô tả lý do'),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Hủy'),
      ),
      FilledButton(
        onPressed:
            widget.detailForOther &&
                _code == 'OTHER' &&
                _detail.text.trim().isEmpty
            ? null
            : () => Navigator.pop(context, (_code, _detail.text.trim())),
        child: const Text('Xác nhận'),
      ),
    ],
  );
}

Future<Map<String, Object?>?> _evaluationDialog(BuildContext context) async {
  const keys = [
    'professionalKnowledgeSkillsScore',
    'communicationSkillsScore',
    'problemSolvingScore',
    'attitudeProfessionalismScore',
    'positionFitScore',
  ];
  const labels = [
    'Kiến thức và kỹ năng chuyên môn',
    'Giao tiếp',
    'Giải quyết vấn đề',
    'Thái độ và tác phong',
    'Mức độ phù hợp',
  ];
  final scores = <String, int?>{for (final key in keys) key: null};
  return showDialog<Map<String, Object?>>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: const Text('Đánh giá phỏng vấn'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(
                keys.length,
                (index) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(labels[index]),
                    DropdownButtonFormField<int>(
                      initialValue: scores[keys[index]],
                      decoration: const InputDecoration(
                        labelText: 'Điểm (1–5)',
                      ),
                      items: [
                        for (var score = 1; score <= 5; score++)
                          DropdownMenuItem(value: score, child: Text('$score')),
                      ],
                      onChanged: (value) =>
                          setDialogState(() => scores[keys[index]] = value),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: scores.values.every((score) => score != null)
                ? () => Navigator.pop(context, <String, Object?>{
                    for (final entry in scores.entries) entry.key: entry.value!,
                  })
                : null,
            child: const Text('Gửi đánh giá'),
          ),
        ],
      ),
    ),
  );
}

Future<String?> _noteDialog(BuildContext context) async {
  final controller = TextEditingController();
  final result = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Ghi chú nội bộ'),
      content: TextField(
        controller: controller,
        minLines: 3,
        maxLines: 6,
        decoration: const InputDecoration(
          hintText: 'Ghi chú chỉ hiển thị với nhà tuyển dụng',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: () {
            if (controller.text.trim().isNotEmpty) {
              Navigator.pop(context, controller.text.trim());
            }
          },
          child: const Text('Lưu'),
        ),
      ],
    ),
  );
  controller.dispose();
  return result;
}

class _InterviewMessage extends StatelessWidget {
  const _InterviewMessage({required this.message, this.onRetry});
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

class _InlineInterviewError extends StatelessWidget {
  const _InlineInterviewError(this.message);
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

String _status(String value) => switch (value) {
  'PENDING_CONFIRMATION' => 'Chờ xác nhận',
  'CONFIRMED' => 'Đã xác nhận',
  'RESCHEDULE_REQUESTED' => 'Có yêu cầu đổi lịch',
  'COMPLETED' => 'Đã diễn ra',
  'NOT_HELD' => 'Không diễn ra',
  'CANCELLED' => 'Đã hủy',
  _ => value,
};

String _dateTime(Object? value) {
  if (value is! String && value is! DateTime) return 'Chưa chọn';
  final date = value is DateTime ? value : DateTime.tryParse(value as String);
  if (date == null) return 'Chưa chọn';
  final local = date.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

String _time(Object? value) {
  final parsed = value is String ? DateTime.tryParse(value)?.toLocal() : null;
  if (parsed == null) return '—';
  return '${parsed.hour.toString().padLeft(2, '0')}:${parsed.minute.toString().padLeft(2, '0')}';
}

String _message(Object? error) => error is ApiFailure
    ? error.message
    : 'Không thể tải dữ liệu phỏng vấn. Vui lòng thử lại.';
