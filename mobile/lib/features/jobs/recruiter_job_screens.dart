import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_navigation_bar.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/app_skeletons.dart';
import '../auth/auth_models.dart';
import '../auth/auth_providers.dart';
import '../company/company_providers.dart';
import 'jobs_providers.dart';
import 'recruiter_job_model.dart';

class RecruiterJobsScreen extends ConsumerStatefulWidget {
  const RecruiterJobsScreen({super.key});

  @override
  ConsumerState<RecruiterJobsScreen> createState() =>
      _RecruiterJobsScreenState();
}

class _RecruiterJobsScreenState extends ConsumerState<RecruiterJobsScreen> {
  List<Map<String, dynamic>> _companies = const [];
  List<RecruiterJobModel> _jobs = const [];
  String? _companyId;
  bool _loading = true;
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
      final companies = await ref
          .read(companyRepositoryProvider)
          .mine(token: token);
      final selected =
          _companyId != null &&
              companies.any((item) => item['id'] == _companyId)
          ? _companyId
          : companies.firstOrNull?['id'] as String?;
      final jobs = selected == null
          ? const <RecruiterJobModel>[]
          : (await ref
                    .read(jobsRepositoryProvider)
                    .companyJobs(token: token, companyId: selected))
                .items
                .map(RecruiterJobModel.fromJson)
                .toList(growable: false);
      if (!mounted) return;
      setState(() {
        _companies = companies;
        _companyId = selected;
        _jobs = jobs;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ApiFailure
            ? error.message
            : 'Không tải được tin tuyển dụng.';
        _loading = false;
      });
    }
  }

  Future<void> _selectCompany(String? id) async {
    if (id == null) return;
    setState(() {
      _companyId = id;
      _loading = true;
    });
    await _load();
  }

  Future<void> _transition(RecruiterJobModel job, String action) async {
    try {
      await ref
          .read(jobsRepositoryProvider)
          .transitionLifecycle(
            token: await _token(),
            jobId: job.id,
            action: action,
          );
      await _load();
    } catch (error) {
      if (!mounted) return;
      final message = error is ApiFailure
          ? error.message
          : 'Không thể cập nhật trạng thái tin.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Tin tuyển dụng')),
    floatingActionButton: _companyId == null
        ? null
        : FloatingActionButton.extended(
            onPressed: () =>
                context.push('/recruiter/companies/$_companyId/jobs/new'),
            icon: const Icon(Icons.add),
            label: const Text('Tạo tin'),
          ),
    body: _loading
        ? const JobListSkeleton()
        : _error != null && _companies.isEmpty
        ? _JobManagementMessage(message: _error!, onRetry: _load)
        : _companies.isEmpty
        ? _JobManagementMessage(
            message: 'Tạo hồ sơ công ty trước khi đăng tin tuyển dụng.',
            action: FilledButton(
              onPressed: () => context.push('/recruiter/company'),
              child: const Text('Tạo hồ sơ công ty'),
            ),
          )
        : RefreshIndicator(
            onRefresh: () async => _load(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              children: [
                if (_companies.length > 1)
                  DropdownButtonFormField<String>(
                    initialValue: _companyId,
                    decoration: const InputDecoration(labelText: 'Công ty'),
                    items: _companies
                        .map(
                          (company) => DropdownMenuItem(
                            value: company['id'] as String,
                            child: Text(
                              company['name'] as String? ?? 'Công ty',
                            ),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: _selectCompany,
                  ),
                const SizedBox(height: 12),
                if (_error != null)
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (_jobs.isEmpty)
                  const _JobManagementMessage(
                    message: 'Công ty này chưa có tin tuyển dụng.',
                  ),
                for (final job in _jobs)
                  Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              job.title.isEmpty
                                  ? 'Bản nháp chưa đặt tiêu đề'
                                  : job.title,
                            ),
                            subtitle: Text(
                              '${job.statusLabel} · ${job.moderationStatus == 'HIDDEN' ? 'Đang bị ẩn' : 'Bình thường'} · ${job.viewCount} lượt xem\nHạn: ${_date(job.applicationDeadline)}',
                            ),
                            isThreeLine: true,
                            onTap: () =>
                                context.push('/recruiter/jobs/${job.id}/edit'),
                            trailing: const Icon(Icons.edit_outlined),
                          ),
                          if (job.status == 'DRAFT')
                            OutlinedButton.icon(
                              onPressed: () => context.push(
                                '/recruiter/jobs/${job.id}/edit',
                              ),
                              icon: const Icon(Icons.publish_outlined),
                              label: const Text('Hoàn thiện và đăng'),
                            ),
                          if (job.moderationStatus == 'NORMAL' &&
                              (job.status == 'ACTIVE' ||
                                  job.status == 'PAUSED'))
                            Wrap(
                              spacing: 8,
                              children: [
                                if (job.status == 'ACTIVE')
                                  OutlinedButton(
                                    onPressed: () => _transition(job, 'PAUSE'),
                                    child: const Text('Tạm dừng'),
                                  ),
                                if (job.status == 'PAUSED')
                                  OutlinedButton(
                                    onPressed: () => _transition(job, 'RESUME'),
                                    child: const Text('Đăng lại'),
                                  ),
                                OutlinedButton(
                                  onPressed: () => _transition(job, 'CLOSE'),
                                  child: const Text('Đóng tin'),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
    bottomNavigationBar: const InternGoNavigationBar(
      role: UserRole.recruiter,
      selectedIndex: 1,
    ),
  );
}

class RecruiterJobEditorScreen extends ConsumerStatefulWidget {
  const RecruiterJobEditorScreen({this.companyId, this.jobId, super.key});
  final String? companyId;
  final String? jobId;

  @override
  ConsumerState<RecruiterJobEditorScreen> createState() =>
      _RecruiterJobEditorScreenState();
}

class _RecruiterJobEditorScreenState
    extends ConsumerState<RecruiterJobEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _requirements = TextEditingController();
  final _benefits = TextEditingController();
  final _location = TextEditingController();
  Map<String, dynamic> _catalogs = const {};
  List<Map<String, dynamic>> _skills = const [];
  Set<String> _selectedSkills = {};
  final List<_ScreeningDraft> _screeningQuestions = [];
  RecruiterJobModel? _job;
  String? _jobType;
  String? _workMode;
  String? _education;
  DateTime? _deadline;
  bool _loading = true;
  bool _saving = false;
  bool _hasUnsavedChanges = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _requirements.dispose();
    _benefits.dispose();
    _location.dispose();
    for (final q in _screeningQuestions) {
      q.controller.dispose();
    }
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

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final token = await _token();
      final repository = ref.read(jobsRepositoryProvider);
      final results = await Future.wait([
        repository.catalogs(token: token),
        repository.skills(token: token),
      ]);
      final catalogs = results[0] as Map<String, dynamic>;
      final skills = results[1] as List<Map<String, dynamic>>;
      Map<String, dynamic>? detail;
      if (widget.jobId != null) {
        detail = await repository.ownedDetail(
          token: token,
          jobId: widget.jobId!,
        );
      }
      if (!mounted) return;
      setState(() {
        _catalogs = catalogs;
        _skills = skills;
        if (detail != null) {
          _job = RecruiterJobModel.fromJson(detail);
          _title.text = detail['title'] as String? ?? '';
          _description.text = detail['description'] as String? ?? '';
          _requirements.text = detail['requirements'] as String? ?? '';
          _benefits.text = detail['benefits'] as String? ?? '';
          _location.text = detail['location'] as String? ?? '';
          _jobType = detail['jobTypeKey'] as String?;
          _workMode = detail['workModeKey'] as String?;
          _education = detail['educationRequirementKey'] as String?;
          _deadline = DateTime.parse(detail['applicationDeadline'] as String)
              .toLocal();
          _selectedSkills = (detail['skillIds'] as List? ?? const [])
              .whereType<String>()
              .toSet();
          for (final q in _screeningQuestions) {
            q.controller.dispose();
          }
          _screeningQuestions
            ..clear()
            ..addAll(
              _job!.screeningQuestions.map(
                (q) => _ScreeningDraft(
                  id: q.id,
                  question: q.question,
                  required: q.required,
                ),
              ),
            );
        }
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ApiFailure
            ? error.message
            : 'Không tải được tin tuyển dụng.';
        _loading = false;
      });
    }
  }

  Future<void> _chooseDeadline() async {
    final now = DateTime.now();
    final firstDate = (_deadline != null && _deadline!.isBefore(now))
        ? _deadline!
        : now;
    final chosen = await showDatePicker(
      context: context,
      firstDate: firstDate,
      lastDate: now.add(const Duration(days: 730)),
      initialDate: _deadline ?? now.add(const Duration(days: 30)),
    );
    if (chosen != null) {
      setState(() {
        _deadline = DateTime(chosen.year, chosen.month, chosen.day, 23, 59);
        _hasUnsavedChanges = true;
        _error = null;
      });
    }
  }

  Map<String, Object?> _body({required bool creating}) => {
    if (creating) 'companyId': widget.companyId,
    'title': _title.text.trim(),
    'description': _description.text.trim(),
    'requirements': _requirements.text.trim(),
    'benefits': _nullable(_benefits.text),
    'location': _nullable(_location.text),
    'jobTypeKey': _jobType,
    'workModeKey': _workMode,
    'educationRequirementKey': _education,
    'skillIds': _selectedSkills.toList(growable: false),
    'screeningQuestions': _screeningQuestions
        .where((q) => q.controller.text.trim().isNotEmpty)
        .map(
          (q) => {
            'id': q.id,
            'question': q.controller.text.trim(),
            'required': q.required,
          },
        )
        .toList(growable: false),
    if (creating || _deadline != null)
      'applicationDeadline': _deadline?.toUtc().toIso8601String(),
  };

  Future<bool> _save({bool showSavedSnackBar = true}) async {
    final formValid = _formKey.currentState?.validate() ?? false;
    if (_deadline == null) {
      setState(() => _error = 'Vui lòng chọn hạn ứng tuyển cho tin.');
      return false;
    }
    if (!formValid) {
      setState(
        () => _error = 'Vui lòng điền đầy đủ các trường bắt buộc được tô đỏ.',
      );
      return false;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final repository = ref.read(jobsRepositoryProvider);
      final token = await _token();
      final creating = _job == null;
      final saved = creating
          ? await repository.createDraft(
              token: token,
              body: _body(creating: true),
            )
          : await repository.updateOwnedJob(
              token: token,
              jobId: _job!.id,
              body: _body(creating: false),
            );
      if (!mounted) return false;
      setState(() {
        _job = RecruiterJobModel.fromJson(saved);
        _hasUnsavedChanges = false;
      });
      if (showSavedSnackBar) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã lưu bản nháp tin tuyển dụng.')),
        );
      }
      return true;
    } catch (error) {
      if (!mounted) return false;
      setState(
        () => _error = error is ApiFailure
            ? error.message
            : 'Chưa lưu được tin tuyển dụng.',
      );
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _publish() async {
    final formValid = _formKey.currentState?.validate() ?? false;
    if (_deadline == null || !_deadline!.isAfter(DateTime.now())) {
      setState(
        () => _error = 'Hạn ứng tuyển phải là ngày ở tương lai để đăng tin.',
      );
      return;
    }
    if (!formValid) {
      setState(
        () => _error = 'Vui lòng điền đầy đủ các trường bắt buộc được tô đỏ.',
      );
      return;
    }
    if (_selectedSkills.isEmpty) {
      setState(
        () => _error =
            'Vui lòng chọn ít nhất 1 kỹ năng yêu cầu trước khi đăng tin.',
      );
      return;
    }
    if (_job == null || _hasUnsavedChanges) {
      final saved = await _save(showSavedSnackBar: false);
      if (!saved || _job == null) return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(jobsRepositoryProvider)
          .publish(token: await _token(), jobId: _job!.id);
      if (!mounted) return;
      setState(() => _job = RecruiterJobModel.fromJson(result));
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Tin đã được đăng.')));
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _error = error is ApiFailure
            ? error.message
            : 'Chưa đăng được tin. Kiểm tra các trường bắt buộc.',
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isReadOnly =
        _job != null &&
        (_job!.moderationStatus == 'HIDDEN' ||
            _job!.status == 'CLOSED' ||
            _job!.status == 'EXPIRED');
    final canPublish = !isReadOnly && (_job == null || _job!.status == 'DRAFT');
    return Scaffold(
      appBar: AppBar(
        title: Text(_job == null ? 'Tạo bản nháp' : 'Chỉnh sửa tin'),
      ),
      body: _loading
          ? const DetailPageSkeleton()
          : Theme(
              data: Theme.of(context).copyWith(
                inputDecorationTheme: InputDecorationTheme(
                  filled: true,
                  fillColor: Theme.of(context).colorScheme.surface,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 16,
                  ),
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  alignLabelWithHint: true,
                  labelStyle: Theme.of(context).textTheme.bodyMedium,
                  hintStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: Theme.of(context).colorScheme.primary,
                      width: 1.5,
                    ),
                  ),
                  errorMaxLines: 3,
                ),
              ),
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    if (_job != null)
                      ListTile(
                        title: Text(_job!.statusLabel),
                        subtitle: Text(
                          _job!.moderationStatus == 'HIDDEN'
                              ? 'Tin đang bị ẩn'
                              : 'Trạng thái kiểm duyệt bình thường',
                        ),
                      ),
                    if (isReadOnly)
                      Card(
                        color: Theme.of(context).colorScheme.errorContainer,
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ListTile(
                          leading: Icon(
                            Icons.lock_outline,
                            color: Theme.of(context)
                                .colorScheme
                                .onErrorContainer,
                          ),
                          title: Text(
                            'Chỉ xem — không thể chỉnh sửa',
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onErrorContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            _job!.moderationStatus == 'HIDDEN'
                                ? 'Tin tuyển dụng đang bị ẩn nên không thể chỉnh sửa hoặc lưu.'
                                : 'Tin tuyển dụng đang ở trạng thái ${_job!.statusLabel.toLowerCase()}, không thể chỉnh sửa.',
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onErrorContainer,
                            ),
                          ),
                        ),
                      ),
                    const _EditorSection(
                      title: 'Tin tuyển dụng của bạn',
                      subtitle: 'Điền thông tin bên dưới. Bạn có thể lưu bản nháp trước khi đăng tin.',
                      icon: Icons.edit_note_outlined,
                      children: [],
                    ),
                    _EditorSection(
                      title: 'Thông tin cơ bản',
                      subtitle: 'Vị trí, hình thức và thời gian tuyển dụng',
                      icon: Icons.work_outline,
                      children: [
                        TextFormField(
                          controller: _title,
                          style: Theme.of(context).textTheme.bodyMedium,
                          enabled: !isReadOnly,
                          onChanged: (_) => _hasUnsavedChanges = true,
                          decoration: const InputDecoration(
                            labelText: 'Tiêu đề',
                            hintText: 'VD: Thực tập sinh Flutter',
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? 'Nhập tiêu đề trước khi đăng.'
                              : null,
                        ),
                        _catalogDropdown(
                          'jobTypes',
                          _jobType,
                          'Loại công việc',
                          isReadOnly
                              ? null
                              : (value) => setState(() {
                                  _jobType = value;
                                  _hasUnsavedChanges = true;
                                }),
                        ),
                        _catalogDropdown(
                          'workModes',
                          _workMode,
                          'Hình thức làm việc',
                          isReadOnly
                              ? null
                              : (value) => setState(() {
                                  _workMode = value;
                                  _hasUnsavedChanges = true;
                                }),
                        ),
                        _catalogDropdown(
                          'educationLevels',
                          _education,
                          'Trình độ học vấn',
                          isReadOnly
                              ? null
                              : (value) => setState(() {
                                  _education = value;
                                  _hasUnsavedChanges = true;
                                }),
                          nullable: true,
                        ),
                        TextFormField(
                          controller: _location,
                          style: Theme.of(context).textTheme.bodyMedium,
                          enabled: !isReadOnly,
                          onChanged: (_) => _hasUnsavedChanges = true,
                          decoration: const InputDecoration(
                            labelText: 'Địa điểm',
                            hintText: 'VD: Quận 1, TP. Hồ Chí Minh',
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? 'Địa điểm cần có trước khi đăng.'
                              : null,
                        ),
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(
                              color: Theme.of(context)
                                  .colorScheme
                                  .outlineVariant,
                            ),
                          ),
                          leading: const Icon(Icons.calendar_month_outlined),
                          title: Text(
                            'Hạn ứng tuyển',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          subtitle: Text(
                            _deadline == null
                                ? 'Chưa chọn ngày'
                                : _date(_deadline!),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: isReadOnly ? null : _chooseDeadline,
                        ),
                      ],
                    ),
                    _EditorSection(
                      title: 'Nội dung tuyển dụng',
                      subtitle:
                          'Giúp ứng viên hiểu công việc và kỳ vọng của bạn',
                      icon: Icons.description_outlined,
                      children: [
                        TextFormField(
                          controller: _description,
                          style: Theme.of(context).textTheme.bodyMedium,
                          enabled: !isReadOnly,
                          minLines: 4,
                          maxLines: 8,
                          onChanged: (_) => _hasUnsavedChanges = true,
                          decoration: const InputDecoration(
                            labelText: 'Mô tả công việc',
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? 'Mô tả cần có trước khi đăng.'
                              : null,
                        ),
                        TextFormField(
                          controller: _requirements,
                          style: Theme.of(context).textTheme.bodyMedium,
                          enabled: !isReadOnly,
                          minLines: 3,
                          maxLines: 8,
                          onChanged: (_) => _hasUnsavedChanges = true,
                          decoration: const InputDecoration(
                            labelText: 'Yêu cầu',
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? 'Yêu cầu cần có trước khi đăng.'
                              : null,
                        ),
                        TextFormField(
                          controller: _benefits,
                          style: Theme.of(context).textTheme.bodyMedium,
                          enabled: !isReadOnly,
                          minLines: 2,
                          maxLines: 5,
                          onChanged: (_) => _hasUnsavedChanges = true,
                          decoration: const InputDecoration(
                            labelText: 'Quyền lợi',
                            helperText: 'Không bắt buộc',
                          ),
                        ),
                      ],
                    ),
                    _EditorSection(
                      title: 'Kỹ năng yêu cầu',
                      subtitle: 'Chạm để chọn các kỹ năng phù hợp với vị trí',
                      icon: Icons.psychology_outlined,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: _skills
                              .map((skill) {
                                final id = skill['id'] as String;
                                return FilterChip(
                                  label: Text(skill['name'] as String? ?? id),
                                  selected: _selectedSkills.contains(id),
                                  onSelected: isReadOnly
                                      ? null
                                      : (selected) => setState(() {
                                          if (selected) {
                                            _selectedSkills.add(id);
                                          } else {
                                            _selectedSkills.remove(id);
                                          }
                                          _hasUnsavedChanges = true;
                                        }),
                                );
                              })
                              .toList(growable: false),
                        ),
                        if (_skills.isEmpty)
                          const Text('Danh mục kỹ năng chưa được cấu hình.'),
                      ],
                    ),
                    _EditorSection(
                      title: 'Câu hỏi sàng lọc',
                      subtitle: 'Tối đa 5 câu hỏi để tìm hiểu thêm về ứng viên',
                      icon: Icons.quiz_outlined,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '${_screeningQuestions.length}/5 câu hỏi',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                            if (!isReadOnly && _screeningQuestions.length < 5)
                              TextButton.icon(
                                onPressed: () => setState(
                                  () => _screeningQuestions.add(
                                    _ScreeningDraft(
                                      id: 'q_${DateTime.now().microsecondsSinceEpoch}',
                                    ),
                                  ),
                                ),
                                icon: const Icon(Icons.add),
                                label: const Text('Thêm câu hỏi'),
                              ),
                          ],
                        ),
                        for (
                          var i = 0;
                          i < _screeningQuestions.length;
                          i++
                        ) ...[
                          const SizedBox(height: 8),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                children: [
                                  TextFormField(
                                    controller:
                                        _screeningQuestions[i].controller,
                                    enabled: !isReadOnly,
                                    decoration: InputDecoration(
                                      labelText: 'Câu hỏi ${i + 1}',
                                      hintText: 'VD: Bạn có thể thực tập tối thiểu mấy buổi/tuần?',
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: CheckboxListTile(
                                          contentPadding: EdgeInsets.zero,
                                          value:
                                              _screeningQuestions[i].required,
                                          onChanged: isReadOnly
                                              ? null
                                              : (v) => setState(
                                                  () =>
                                                      _screeningQuestions[i]
                                                              .required =
                                                          v ?? false,
                                                ),
                                          title: const Text('Bắt buộc trả lời'),
                                          controlAffinity:
                                              ListTileControlAffinity.leading,
                                        ),
                                      ),
                                      if (!isReadOnly)
                                        IconButton(
                                          icon: const Icon(
                                            Icons.delete_outline,
                                          ),
                                          onPressed: () {
                                            setState(() {
                                              final removed =
                                                  _screeningQuestions.removeAt(
                                                    i,
                                                  );
                                              removed.controller.dispose();
                                            });
                                          },
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          _error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: (isReadOnly || _saving) ? null : _save,
                      icon: const Icon(Icons.save_outlined),
                      label: Text(_saving ? 'Đang lưu…' : 'Lưu bản nháp'),
                    ),
                    if (canPublish) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _saving ? null : _publish,
                        icon: const Icon(Icons.publish_outlined),
                        label: const Text('Đăng tin'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }

  Widget _catalogDropdown(
    String key,
    String? value,
    String label,
    ValueChanged<String?>? onChanged, {
    bool nullable = false,
  }) {
    final options = (_catalogs[key] as List? ?? const [])
        .whereType<Map>()
        .toList();
    if (value != null && !options.any((item) => item['key'] == value)) {
      options.add({'key': value, 'label': value});
    }
    if (options.isEmpty) return const SizedBox.shrink();
    return DropdownButtonFormField<String?>(
      initialValue: value,
      isExpanded: true,
      style: Theme.of(context).textTheme.bodyMedium,
      decoration: InputDecoration(
        labelText: label,
        helperText: nullable ? 'Không bắt buộc' : null,
        hintText: 'Chọn ${label.toLowerCase()}',
      ),
      validator: nullable
          ? null
          : (selected) => selected == null || selected.trim().isEmpty
                ? 'Vui lòng chọn $label.'
                : null,
      items: [
        if (nullable)
          const DropdownMenuItem<String?>(
            value: null,
            child: Text('Chưa chọn'),
          ),
        ...options.map(
          (item) => DropdownMenuItem<String?>(
            value: item['key'] as String,
            child: Text(item['label'] as String? ?? item['key'] as String),
          ),
        ),
      ],
      onChanged: onChanged,
    );
  }
}

class _EditorSection extends StatelessWidget {
  const _EditorSection({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.children,
  });
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: children.isEmpty
            ? scheme.primaryContainer.withValues(alpha: 0.45)
            : scheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 22, color: scheme.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _ScreeningDraft {
  _ScreeningDraft({
    required this.id,
    String question = '',
    this.required = false,
  }) : controller = TextEditingController(text: question);

  final String id;
  final TextEditingController controller;
  bool required;
}

class _JobManagementMessage extends StatelessWidget {
  const _JobManagementMessage({
    required this.message,
    this.onRetry,
    this.action,
  });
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

String _date(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
Object? _nullable(String value) => value.trim().isEmpty ? null : value.trim();
