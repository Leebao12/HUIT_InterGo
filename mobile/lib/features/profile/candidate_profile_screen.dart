import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_navigation_bar.dart';
import '../../app/theme.dart';
import '../../app/theme_provider.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/app_motion.dart';
import '../../core/widgets/app_skeletons.dart';
import '../../core/widgets/authenticated_image.dart';
import '../applications/application_pdf_viewer.dart';
import '../auth/auth_models.dart';
import '../auth/auth_providers.dart';
import '../auth/auth_screens.dart';
import 'profile_providers.dart';

const _cvLimitBytes = 5 * 1024 * 1024;
const _avatarLimitBytes = 5 * 1024 * 1024;

// Match the API's Zod email format and phone digit limits.
final _contactEmailPattern = RegExp(
  r"^(?:[A-Za-z0-9_'+\-]+\.)*[A-Za-z0-9_'+\-]*[A-Za-z0-9_+\-]@(?:[A-Za-z0-9][A-Za-z0-9\-]*\.)+[A-Za-z]{2,}$",
);
final _phoneSeparators = RegExp(r'[ .()-]');
final _phonePattern = RegExp(r'^0[35789]\d{8}$');
final _repeatedPhonePattern = RegExp(r'^0(\d)\1{8}$');

String? _validateContactEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return 'Nhập email liên hệ.';
  if (email.length > 320 || !_contactEmailPattern.hasMatch(email)) {
    return 'Nhập email hợp lệ, ví dụ ten@example.com.';
  }
  return null;
}

String? _validatePhone(String? value) {
  final phone = value?.trim() ?? '';
  if (phone.isEmpty) return null;
  final normalized = phone.replaceAll(_phoneSeparators, '');
  if (!_phonePattern.hasMatch(normalized)) {
    return 'Nhập số điện thoại Việt Nam gồm 10 chữ số (đầu 03, 05, 07, 08, 09).';
  }
  if (_repeatedPhonePattern.hasMatch(normalized)) {
    return 'Số điện thoại không hợp lệ.';
  }
  return null;
}

class CandidateProfileScreen extends ConsumerStatefulWidget {
  const CandidateProfileScreen({super.key});

  @override
  ConsumerState<CandidateProfileScreen> createState() =>
      _CandidateProfileScreenState();
}

class _CandidateProfileScreenState
    extends ConsumerState<CandidateProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _profileScroll = ScrollController();
  final _fullName = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _introduction = TextEditingController();
  final _location = TextEditingController();
  final List<_ProfileDraft> _educations = [];
  final List<_ProfileDraft> _experiences = [];
  final List<_ProfileDraft> _links = [];
  Set<String> _selectedSkills = {};
  List<Map<String, dynamic>> _availableSkills = const [];
  Map<String, dynamic> _catalogs = const {};
  Map<String, dynamic>? _profile;
  String? _industry;
  String? _educationLevel;
  String? _jobType;
  bool _loading = true;
  bool _saving = false;
  bool _showPersonalErrors = false;
  bool _uploadingAvatar = false;
  bool _uploadingCv = false;
  bool _parsingCv = false;
  bool _isOpenToWork = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _profileScroll.dispose();
    _fullName.dispose();
    _email.dispose();
    _phone.dispose();
    _introduction.dispose();
    _location.dispose();
    for (final draft in [..._educations, ..._experiences, ..._links]) {
      draft.dispose();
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
    if (mounted) setState(() => _loading = true);
    try {
      final token = await _token();
      final repository = ref.read(profileRepositoryProvider);
      final results = await Future.wait([
        repository.profile(token: token),
        repository.catalogs(token: token),
        repository.skills(token: token),
      ]);
      if (!mounted) return;
      final profile = results[0] as Map<String, dynamic>;
      final catalogs = results[1] as Map<String, dynamic>;
      final availableSkills = results[2] as List<Map<String, dynamic>>;
      setState(() {
        _profile = profile;
        _catalogs = catalogs;
        _availableSkills = availableSkills;
        _fullName.text = profile['fullName'] as String? ?? '';
        _email.text = profile['email'] as String? ?? '';
        _phone.text = profile['phone'] as String? ?? '';
        _introduction.text = profile['introduction'] as String? ?? '';
        _location.text = profile['desiredLocation'] as String? ?? '';
        _industry = profile['desiredIndustryKey'] as String?;
        _educationLevel = profile['desiredEducationKey'] as String?;
        _jobType = profile['desiredJobTypeKey'] as String?;
        _isOpenToWork = profile['isOpenToWork'] == true;
        _selectedSkills = (profile['skills'] as List? ?? const [])
            .whereType<Map>()
            .map((item) => item['id'])
            .whereType<String>()
            .toSet();
        _replaceDrafts(_educations, profile['educations'], _educationFields);
        _replaceDrafts(_experiences, profile['experiences'], _experienceFields);
        _replaceDrafts(_links, profile['links'], _linkFields);
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ApiFailure ? error.message : 'Không tải được hồ sơ.';
        _loading = false;
      });
    }
  }

  void _replaceDrafts(
    List<_ProfileDraft> target,
    Object? source,
    List<_ProfileField> fields,
  ) {
    for (final draft in target) {
      draft.dispose();
    }
    target
      ..clear()
      ..addAll(
        (source is List ? source.whereType<Map>() : const <Map>[]).map(
          (item) => _ProfileDraft.fromJson(item, fields),
        ),
      );
  }

  Future<void> _save({bool personalOnly = false}) async {
    if (_saving || _uploadingAvatar) return;
    // ListView can unmount the personal fields when saving from the bottom.
    if (_fullName.text.trim().isEmpty ||
        _validateContactEmail(_email.text) != null ||
        _validatePhone(_phone.text) != null) {
      setState(() => _showPersonalErrors = true);
      if (!personalOnly && _profileScroll.hasClients) {
        await _profileScroll.animateTo(
          0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
      return;
    }
    if (_formKey.currentState?.validate() != true) return;
    final fields = <String, Object?>{
      'fullName': _fullName.text.trim(),
      'email': _email.text.trim(),
      'phone': _phone.text.trim(),
      'introduction': _nullable(_introduction.text),
      if (!personalOnly) ...{
        'desiredLocation': _nullable(_location.text),
        'desiredIndustryKey': _industry,
        'desiredEducationKey': _educationLevel,
        'desiredJobTypeKey': _jobType,
        'isOpenToWork': _isOpenToWork,
      },
    };
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final token = await _token();
      final repository = ref.read(profileRepositoryProvider);
      final updated = await repository.updateProfile(
        token: token,
        fields: fields,
      );
      if (personalOnly) {
        if (!mounted) return;
        setState(() => _profile = updated);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã lưu thông tin cá nhân.')),
        );
        return;
      }
      await repository.replaceEducations(
        token: token,
        items: _educations
            .map((entry) => entry.toJson(_educationFields))
            .toList(),
      );
      await repository.replaceExperiences(
        token: token,
        items: _experiences
            .map((entry) => entry.toJson(_experienceFields))
            .toList(),
      );
      await repository.replaceSkills(
        token: token,
        skillIds: _selectedSkills.toList(growable: false),
      );
      await repository.replaceLinks(
        token: token,
        items: _links.map((entry) => entry.toJson(_linkFields)).toList(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Đã lưu hồ sơ ứng viên.')));
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _error = error is ApiFailure
            ? error.message
            : personalOnly
            ? 'Chưa lưu được thông tin cá nhân. Vui lòng thử lại.'
            : 'Chưa lưu được hồ sơ. Một số mục đã lưu có thể cần tải lại.',
      );
      if (personalOnly) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_error!)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickAvatar() async {
    if (_saving || _uploadingAvatar) return;
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png'],
    );
    if (file == null || !mounted || _saving || _uploadingAvatar) return;
    setState(() => _uploadingAvatar = true);
    try {
      final bytes = await file.readAsBytes();
      if (bytes.length > _avatarLimitBytes) {
        throw const ApiFailure(code: 'FILE_TOO_LARGE', statusCode: 413);
      }
      final token = await _token();
      final uploaded = await ref
          .read(profileRepositoryProvider)
          .uploadAvatar(token: token, filename: file.name, bytes: bytes);
      await ref
          .read(profileRepositoryProvider)
          .updateProfile(
            token: token,
            fields: {'avatarFileId': uploaded['id']},
          );
      await _load();
    } catch (error) {
      if (!mounted) return;
      final message = error is ApiFailure
          ? error.message
          : 'Chưa tải được ảnh đại diện.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _parseCvSuggestions() async {
    if (_parsingCv || _saving || _uploadingCv) return;
    final hasPrimaryCv = (_profile?['primaryCv'] as Map?)?['id'] != null;
    var pastedText = '';
    final source = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, updateDialog) => AlertDialog(
          title: const Text('Gợi ý điền từ CV'),
          scrollable: true,
          content: TextField(
            minLines: 3,
            maxLines: 5,
            maxLength: 50000,
            decoration: const InputDecoration(
              labelText: 'Dán nội dung CV',
              alignLabelWithHint: true,
            ),
            onChanged: (value) => updateDialog(() => pastedText = value.trim()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Hủy'),
            ),
            if (hasPrimaryCv)
              OutlinedButton(
                onPressed: () => Navigator.pop(context, ''),
                child: const Text('Dùng CV PDF chính'),
              ),
            FilledButton(
              onPressed: pastedText.isEmpty
                  ? null
                  : () => Navigator.pop(context, pastedText),
              child: const Text('Phân tích nội dung đã dán'),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted || _saving || _uploadingCv) return;

    setState(() => _parsingCv = true);
    try {
      final token = await _token();
      final result = await ref
          .read(profileRepositoryProvider)
          .parseCv(token: token, rawText: source);
      if (!mounted) return;
      await _reviewCvSuggestions(result);
    } catch (error) {
      if (!mounted) return;
      final message = error is ApiFailure
          ? error.code == 'CV_TEXT_UNAVAILABLE'
                ? 'Không đọc được chữ trong CV PDF. Hãy thử dán nội dung CV.'
                : error.message
          : 'Không thể phân tích CV. Hãy thử lại.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      if (mounted) setState(() => _parsingCv = false);
    }
  }

  Future<void> _reviewCvSuggestions(Map<String, dynamic> result) async {
    final email = result['suggestedEmail'] as String?;
    final phone = result['suggestedPhone'] as String?;
    final showEmail = email != null &&
        _validateContactEmail(email) == null &&
        email != _email.text.trim().toLowerCase();
    final showPhone = phone != null &&
        phone.isNotEmpty &&
        _validatePhone(phone) == null &&
        phone != _phone.text.trim().replaceAll(_phoneSeparators, '');
    final remainingSkills = (100 - _selectedSkills.length).clamp(0, 100);
    final skills = (result['suggestedSkills'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .where((skill) =>
            skill['id'] is String &&
            skill['name'] is String &&
            !_selectedSkills.contains(skill['id']))
        .take(remainingSkills)
        .toList(growable: false);

    if (!showEmail && !showPhone && skills.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không tìm thấy thông tin mới trong CV.')),
      );
      return;
    }

    var useEmail = showEmail && _email.text.trim().isEmpty;
    var usePhone = showPhone &&
        (_phone.text.trim().isEmpty || _validatePhone(_phone.text) != null);
    var useSkills = skills.isNotEmpty;
    final apply = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, updateDialog) => AlertDialog(
          title: const Text('Xem lại gợi ý từ CV'),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showEmail)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Email liên hệ'),
                  subtitle: Text(email),
                  value: useEmail,
                  onChanged: (value) =>
                      updateDialog(() => useEmail = value ?? false),
                ),
              if (showPhone)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Số điện thoại'),
                  subtitle: Text(phone),
                  value: usePhone,
                  onChanged: (value) =>
                      updateDialog(() => usePhone = value ?? false),
                ),
              if (skills.isNotEmpty)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Thêm kỹ năng'),
                  subtitle: Text(skills.map((skill) => skill['name']).join(', ')),
                  value: useSkills,
                  onChanged: (value) =>
                      updateDialog(() => useSkills = value ?? false),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: useEmail || usePhone || useSkills
                  ? () => Navigator.pop(context, true)
                  : null,
              child: const Text('Áp dụng vào hồ sơ'),
            ),
          ],
        ),
      ),
    );
    if (apply != true || !mounted) return;
    setState(() {
      if (useEmail && email != null) _email.text = email;
      if (usePhone && phone != null) _phone.text = phone;
      if (useSkills) {
        final availableIds = _availableSkills.map((skill) => skill['id']).toSet();
        _availableSkills = [
          ..._availableSkills,
          ...skills.where((skill) => availableIds.add(skill['id'])),
        ];
        _selectedSkills.addAll(skills.map((skill) => skill['id'] as String));
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          useSkills
              ? 'Đã áp dụng gợi ý. Chọn Lưu toàn bộ hồ sơ để lưu kỹ năng.'
              : 'Đã áp dụng gợi ý. Chọn Lưu hồ sơ để lưu thông tin.',
        ),
      ),
    );
  }

  Future<void> _pickCv() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
    if (file == null) return;
    setState(() => _uploadingCv = true);
    try {
      final bytes = await file.readAsBytes();
      if (bytes.length > _cvLimitBytes) {
        throw const ApiFailure(code: 'FILE_TOO_LARGE', statusCode: 413);
      }
      final token = await _token();
      await ref
          .read(profileRepositoryProvider)
          .uploadPrimaryCv(token: token, filename: file.name, bytes: bytes);
      await _load();
    } catch (error) {
      if (!mounted) return;
      final message = error is ApiFailure
          ? error.message
          : 'Chưa tải được CV PDF.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _uploadingCv = false);
    }
  }

  Future<void> _deleteCv() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa CV chính?'),
        content: const Text(
          'Thao tác này xóa liên kết CV hiện tại khỏi hồ sơ.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa CV'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref
          .read(profileRepositoryProvider)
          .deletePrimaryCv(token: await _token());
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ApiFailure ? error.message : 'Chưa xóa được CV.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Hồ sơ ứng viên')),
    body: AnimatedStateSwitcher(
      child: _loading
          ? const DashboardSkeleton(key: ValueKey('profile-skeleton'))
          : _error != null && _profile == null
          ? _ProfileError(
              key: const ValueKey('profile-error'),
              message: _error!,
              onRetry: _load,
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: Form(
              key: _formKey,
              child: ListView(
                 controller: _profileScroll,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  FadeSlideIn(
                    child: _ProfileOverviewCard(
                      name: _fullName.text,
                      email: _email.text,
                      isComplete: _profile?['isComplete'] == true,
                      avatarFileId: _profile?['avatarFileId'] as String?,
                      uploadingAvatar: _uploadingAvatar,
                      onEditAvatar: _saving ? null : _pickAvatar,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const FadeSlideIn(
                    delay: Duration(milliseconds: 50),
                    child: ThemeModeSelectorCard(),
                  ),
                  const SizedBox(height: 14),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                _section('Thông tin cá nhân', [
                  TextFormField(
                    controller: _fullName,
                    autovalidateMode: _personalAutovalidateMode,
                    decoration: const InputDecoration(labelText: 'Họ và tên'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Nhập họ và tên.'
                        : null,
                  ),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autovalidateMode: _personalAutovalidateMode,
                    decoration: const InputDecoration(
                      labelText: 'Email liên hệ',
                      errorMaxLines: 2,
                    ),
                    validator: _validateContactEmail,
                  ),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(10),
                    ],
                    autovalidateMode: _personalAutovalidateMode,
                    decoration: const InputDecoration(
                      labelText: 'Số điện thoại',
                      hintText: 'VD: 0912345678',
                      errorMaxLines: 2,
                    ),
                    validator: _validatePhone,
                  ),
                  TextFormField(
                    controller: _introduction,
                    minLines: 3,
                    maxLines: 6,
                    decoration: const InputDecoration(
                      labelText: 'Giới thiệu bản thân',
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _saving || _uploadingAvatar ? null : _pickAvatar,
                    icon: const Icon(Icons.add_a_photo_outlined),
                    label: Text(
                      _uploadingAvatar
                          ? 'Đang tải ảnh…'
                          : _profile?['avatarFileId'] == null
                          ? 'Thêm ảnh đại diện'
                          : 'Thay ảnh đại diện',
                    ),
                  ),
                  _saveButton(personalOnly: true),
                ], spacing: 12),
                _section('Mong muốn công việc', [
                  TextFormField(
                    controller: _location,
                    decoration: const InputDecoration(
                      labelText: 'Khu vực mong muốn',
                    ),
                  ),
                  _catalogDropdown(
                    'industries',
                    _industry,
                    'Lĩnh vực mong muốn',
                    (value) => setState(() => _industry = value),
                  ),
                  _catalogDropdown(
                    'educationLevels',
                    _educationLevel,
                    'Trình độ học vấn',
                    (value) => setState(() => _educationLevel = value),
                  ),
                  _catalogDropdown(
                    'jobTypes',
                    _jobType,
                    'Loại công việc',
                    (value) => setState(() => _jobType = value),
                  ),
                ], spacing: 12),
                _section('Học vấn', [
                  for (var i = 0; i < _educations.length; i++)
                    _draftCard(
                      'Học vấn ${i + 1}',
                      _educations[i],
                      _educationFields,
                      () => setState(() => _removeDraft(_educations, i)),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => setState(
                        () => _educations.add(_ProfileDraft(_educationFields)),
                      ),
                      icon: const Icon(Icons.add),
                      label: const Text('Thêm học vấn'),
                    ),
                  ),
                ], spacing: 12),
                _section('Kinh nghiệm', [
                  for (var i = 0; i < _experiences.length; i++)
                    _draftCard(
                      'Kinh nghiệm ${i + 1}',
                      _experiences[i],
                      _experienceFields,
                      () => setState(() => _removeDraft(_experiences, i)),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => setState(
                        () =>
                            _experiences.add(_ProfileDraft(_experienceFields)),
                      ),
                      icon: const Icon(Icons.add),
                      label: const Text('Thêm kinh nghiệm'),
                    ),
                  ),
                ], spacing: 12),
                _section('Kỹ năng', [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: _availableSkills
                        .map((skill) {
                          final id = skill['id'] as String;
                          return FilterChip(
                            label: Text(skill['name'] as String? ?? id),
                            selected: _selectedSkills.contains(id),
                            onSelected: (selected) => setState(() {
                              selected
                                  ? _selectedSkills.add(id)
                                  : _selectedSkills.remove(id);
                            }),
                          );
                        })
                        .toList(growable: false),
                  ),
                  if (_availableSkills.isEmpty)
                    const Text('Danh mục kỹ năng chưa được cấu hình.'),
                ]),
                _section('Liên kết cá nhân', [
                  for (var i = 0; i < _links.length; i++)
                    _draftCard(
                      'Liên kết ${i + 1}',
                      _links[i],
                      _linkFields,
                      () => setState(() => _removeDraft(_links, i)),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => setState(
                        () => _links.add(_ProfileDraft(_linkFields)),
                      ),
                      icon: const Icon(Icons.add),
                      label: const Text('Thêm liên kết'),
                    ),
                  ),
                ], spacing: 12),
                _section('CV chính', [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Đang mở tìm việc (Open to work)'),
                    subtitle: const Text(
                      'Cho phép nhà tuyển dụng tìm thấy và mời bạn ứng tuyển.',
                    ),
                    value: _isOpenToWork,
                    onChanged: (value) =>
                        setState(() => _isOpenToWork = value),
                  ),
                  const Divider(height: 16),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.picture_as_pdf_outlined),
                    title: Text(
                      (_profile?['primaryCv'] as Map?)?['id'] == null
                          ? 'Chưa có CV PDF'
                          : 'Đã tải CV PDF',
                    ),
                    subtitle: const Text('Tệp PDF tối đa 5 MiB.'),
                    trailing: (_profile?['primaryCv'] as Map?)?['id'] == null
                        ? null
                        : IconButton(
                            onPressed: _deleteCv,
                            icon: const Icon(Icons.delete_outline),
                            tooltip: 'Xóa CV',
                          ),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if ((_profile?['primaryCv'] as Map?)?['id']
                          case final String cvId)
                        OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  _CandidateCvPreviewScreen(fileId: cvId),
                            ),
                          ),
                          icon: const Icon(Icons.visibility_outlined),
                          label: const Text('Xem CV'),
                        ),
                      OutlinedButton.icon(
                        onPressed: _uploadingCv ? null : _pickCv,
                        icon: const Icon(Icons.upload_file_outlined),
                        label: Text(
                          _uploadingCv
                              ? 'Đang tải CV…'
                              : 'Tải lên hoặc thay CV',
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: _parsingCv ? null : _parseCvSuggestions,
                        icon: const Icon(Icons.auto_awesome_outlined),
                        label: Text(
                          _parsingCv ? 'Đang phân tích…' : 'Gợi ý điền từ CV',
                        ),
                      ),
                    ],
                  ),
                ]),
                const SizedBox(height: 12),
                  _saveButton(),
                  const SizedBox(height: 16),
                  _section('Bảo mật tài khoản (OTP)', [
                    Builder(
                      builder: (context) {
                        final account =
                            ref.watch(authSessionProvider).value;
                        final isGoogleSignIn =
                            ref.watch(isGoogleSignInProvider);
                        final hasPassword = ref.watch(hasPasswordProvider);
                        final verified =
                            (account?.emailVerified ?? false) || isGoogleSignIn;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                verified
                                    ? Icons.verified_user_outlined
                                    : Icons.mark_email_unread_outlined,
                                color: verified
                                    ? context.appColors.success
                                    : context.appColors.warning,
                              ),
                              title: Text(
                                verified
                                    ? 'Email đã được xác thực'
                                    : 'Email chưa được xác thực',
                              ),
                              trailing: verified
                                  ? null
                                  : TextButton(
                                      onPressed: () =>
                                          context.push('/verify-email'),
                                      child: const Text('Xác thực OTP'),
                                    ),
                            ),
                            if (hasPassword && !isGoogleSignIn)
                              OutlinedButton.icon(
                                onPressed: () =>
                                    showChangePasswordOtpSheet(context, ref),
                                icon: const Icon(Icons.lock_reset_outlined),
                                label: const Text('Đổi mật khẩu (OTP)'),
                              ),
                          ],
                        );
                      },
                    ),
                  ]),
                ],
              ),
            ),
            ),
    ),
    bottomNavigationBar: const InternGoNavigationBar(
      role: UserRole.candidate,
      selectedIndex: 4,
    ),
  );

  AutovalidateMode get _personalAutovalidateMode => _showPersonalErrors
      ? AutovalidateMode.always
      : AutovalidateMode.onUserInteraction;

  Widget _saveButton({bool personalOnly = false}) => FilledButton.icon(
    onPressed: _saving || _uploadingAvatar
        ? null
        : () => _save(personalOnly: personalOnly),
    icon: _saving
        ? const ButtonLoadingDots(size: 5)
        : const Icon(Icons.save_outlined),
    label: Text(
      _saving ? 'Đang lưu…' : (personalOnly ? 'Lưu hồ sơ' : 'Lưu toàn bộ hồ sơ'),
    ),
  );

  Widget _section(String title, List<Widget> children, {double spacing = 0}) => Card(
    margin: const EdgeInsets.only(top: 14),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        spacing: 12,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (var index = 0; index < children.length; index++) ...[
            if (index > 0 && spacing > 0) SizedBox(height: spacing),
            children[index],
          ],
        ],
      ),
    ),
  );

  Widget _catalogDropdown(
    String key,
    String? value,
    String label,
    ValueChanged<String?> onChanged,
  ) {
    final options = (_catalogs[key] as List? ?? const [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    if (value != null && !options.any((item) => item['key'] == value)) {
      options.add({'key': value, 'label': value});
    }
    if (options.isEmpty) return const SizedBox.shrink();
    return DropdownButtonFormField<String?>(
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      items: [
        const DropdownMenuItem<String?>(value: null, child: Text('Chưa chọn')),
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

  Widget _draftCard(
    String title,
    _ProfileDraft draft,
    List<_ProfileField> fields,
    VoidCallback onRemove,
  ) => Card(
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
    margin: const EdgeInsets.only(top: 8),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        spacing: 12,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
              IconButton(
                onPressed: onRemove,
                icon: const Icon(Icons.delete_outline),
                tooltip: 'Xóa mục',
              ),
            ],
          ),
          for (final field in fields)
            TextField(
              controller: draft.controllers[field.key],
              maxLines: field.multiline ? 3 : 1,
              keyboardType: field.key == 'url'
                  ? TextInputType.url
                  : TextInputType.text,
              decoration: InputDecoration(
                labelText: field.label,
                hintText: field.date ? 'YYYY-MM-DD' : null,
              ),
            ),
        ],
      ),
    ),
  );

  void _removeDraft(List<_ProfileDraft> drafts, int index) {
    drafts.removeAt(index).dispose();
  }
}

class _ProfileOverviewCard extends StatelessWidget {
  const _ProfileOverviewCard({
    required this.name,
    required this.email,
    required this.isComplete,
    required this.uploadingAvatar,
    required this.onEditAvatar,
    this.avatarFileId,
  });

  final String name;
  final String email;
  final bool isComplete;
  final String? avatarFileId;
  final bool uploadingAvatar;
  final VoidCallback? onEditAvatar;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [colors.heroGradientStart, colors.heroGradientEnd],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 29,
                backgroundColor: colors.surfaceCard,
                child: ClipOval(
                  child: SizedBox(
                    width: 58,
                    height: 58,
                    child: AuthenticatedImage(
                      fileId: avatarFileId,
                      width: 58,
                      height: 58,
                      fallbackBuilder: (_) => Center(
                        child: Text(
                          _initials(name),
                          style: TextStyle(
                            color: colors.primary,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.trim().isEmpty ? 'Hoàn thiện hồ sơ của bạn' : name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: colors.heroText,
                        fontSize: 18,
                      ),
                    ),
                    if (email.trim().isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(color: colors.heroSubtext),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: colors.heroChipBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(
                  isComplete ? Icons.verified_rounded : Icons.info_outline,
                  size: 19,
                  color: colors.heroText,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    isComplete
                        ? 'Hồ sơ đã đủ điều kiện cơ bản'
                        : 'Bổ sung thông tin để hoàn thiện hồ sơ',
                    style: TextStyle(
                      color: colors.heroText,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: uploadingAvatar ? null : onEditAvatar,
            icon: Icon(
              uploadingAvatar ? Icons.hourglass_top_rounded : Icons.photo_camera,
              size: 18,
            ),
            label: Text(
              uploadingAvatar ? 'Đang tải ảnh…' : 'Cập nhật ảnh đại diện',
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.heroText,
              side: BorderSide(color: colors.heroChipBorder),
              minimumSize: const Size(48, 42),
            ),
          ),
        ],
      ),
    );
  }

  String _initials(String value) {
    if (value.trim().isEmpty) return 'IG';
    return value
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
  }
}

Object? _nullable(String value) => value.trim().isEmpty ? null : value.trim();

class _ProfileField {
  const _ProfileField(
    this.key,
    this.label, {
    this.multiline = false,
    this.date = false,
  });
  final String key;
  final String label;
  final bool multiline;
  final bool date;
}

const _educationFields = [
  _ProfileField('institution', 'Trường / cơ sở đào tạo'),
  _ProfileField('program', 'Chương trình'),
  _ProfileField('degree', 'Bằng cấp'),
  _ProfileField('startedAt', 'Ngày bắt đầu', date: true),
  _ProfileField('endedAt', 'Ngày kết thúc', date: true),
  _ProfileField('description', 'Mô tả', multiline: true),
];
const _experienceFields = [
  _ProfileField('organization', 'Tổ chức / công ty'),
  _ProfileField('title', 'Vị trí'),
  _ProfileField('startedAt', 'Ngày bắt đầu', date: true),
  _ProfileField('endedAt', 'Ngày kết thúc', date: true),
  _ProfileField('description', 'Mô tả', multiline: true),
];
const _linkFields = [
  _ProfileField('label', 'Tên liên kết'),
  _ProfileField('url', 'URL'),
];

class _ProfileDraft {
  _ProfileDraft(List<_ProfileField> fields)
    : controllers = {
        for (final field in fields) field.key: TextEditingController(),
      };

  _ProfileDraft.fromJson(Map source, List<_ProfileField> fields)
    : controllers = {
        for (final field in fields)
          field.key: TextEditingController(
            text: source[field.key]?.toString() ?? '',
          ),
      };

  final Map<String, TextEditingController> controllers;

  Map<String, Object?> toJson(List<_ProfileField> fields) => {
    for (final field in fields)
      field.key: _nullable(controllers[field.key]!.text),
  };

  void dispose() {
    for (final controller in controllers.values) {
      controller.dispose();
    }
  }
}

class _ProfileError extends StatelessWidget {
  const _ProfileError({required this.message, required this.onRetry, super.key});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('Thử lại')),
        ],
      ),
    ),
  );
}

class _CandidateCvPreviewScreen extends ConsumerStatefulWidget {
  const _CandidateCvPreviewScreen({required this.fileId});

  final String fileId;

  @override
  ConsumerState<_CandidateCvPreviewScreen> createState() =>
      _CandidateCvPreviewScreenState();
}

class _CandidateCvPreviewScreenState
    extends ConsumerState<_CandidateCvPreviewScreen> {
  late Future<Uint8List> _pdfBytes;

  @override
  void initState() {
    super.initState();
    _pdfBytes = _load();
  }

  Future<Uint8List> _load() async {
    final token = await ref.read(firebaseIdTokenProvider.future);
    if (token == null || token.isEmpty) {
      throw const ApiFailure(code: 'AUTHENTICATION_REQUIRED', statusCode: 401);
    }
    return ref
        .read(apiClientProvider)
        .getBytes('v1/files/${widget.fileId}', idToken: token);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Xem CV PDF')),
    body: FutureBuilder<Uint8List>(
      future: _pdfBytes,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const DetailPageSkeleton();
        }
        if (snapshot.hasError || snapshot.data == null) {
          final error = snapshot.error;
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    error is ApiFailure
                        ? error.message
                        : 'Chưa tải được CV PDF.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => setState(() {
                      _pdfBytes = _load();
                    }),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Thử lại'),
                  ),
                ],
              ),
            ),
          );
        }
        return SnapshotPdfViewer(pdfBytes: snapshot.data!);
      },
    ),
  );
}
