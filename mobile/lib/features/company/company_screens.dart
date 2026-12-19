import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_navigation_bar.dart';
import '../../app/theme.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/app_skeletons.dart';
import '../../core/widgets/authenticated_image.dart';
import '../auth/auth_models.dart';
import '../auth/auth_providers.dart';
import 'company_providers.dart';

class CompanyManagementScreen extends ConsumerStatefulWidget {
  const CompanyManagementScreen({super.key});

  @override
  ConsumerState<CompanyManagementScreen> createState() =>
      _CompanyManagementScreenState();
}

class _CompanyManagementScreenState
    extends ConsumerState<CompanyManagementScreen> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _address = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _website = TextEditingController();
  final _taxCode = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  List<Map<String, dynamic>> _companies = const [];
  Map<String, dynamic> _catalogs = const {};
  String? _selectedCompanyId;
  String? _industry;
  bool _loading = true;
  bool _saving = false;
  bool _submittingVerification = false;
  String? _uploadingImagePurpose;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _address.dispose();
    _email.dispose();
    _phone.dispose();
    _website.dispose();
    _taxCode.dispose();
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
      final repository = ref.read(companyRepositoryProvider);
      final results = await Future.wait([
        repository.mine(token: token),
        repository.catalogs(token: token),
      ]);
      final companies = results[0] as List<Map<String, dynamic>>;
      final catalogs = results[1] as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _companies = companies;
        _catalogs = catalogs;
        _selectedCompanyId =
            _selectedCompanyId != null &&
                companies.any((company) => company['id'] == _selectedCompanyId)
            ? _selectedCompanyId
            : companies.firstOrNull?['id'] as String?;
        _error = null;
        _loading = false;
        _fillSelected();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ApiFailure
            ? error.message
            : 'Không tải được công ty.';
        _loading = false;
      });
    }
  }

  void _fillSelected() {
    final company = _companies
        .where((item) => item['id'] == _selectedCompanyId)
        .firstOrNull;
    _name.text = company?['name'] as String? ?? '';
    _description.text = company?['description'] as String? ?? '';
    _address.text = company?['address'] as String? ?? '';
    _email.text = company?['contactEmail'] as String? ?? '';
    _phone.text = company?['phone'] as String? ?? '';
    _website.text = company?['website'] as String? ?? '';
    _taxCode.text = company?['taxCode'] as String? ?? '';
    _industry = company?['industry'] as String?;
  }

  String? _normalizeWebsite(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final lower = trimmed.toLowerCase();
    if (lower.startsWith('http://')) {
      return 'http://${trimmed.substring(7)}';
    }
    if (lower.startsWith('https://')) {
      return 'https://${trimmed.substring(8)}';
    }
    return 'https://$trimmed';
  }

  String? _websiteValidator(String? value) {
    final normalized = _normalizeWebsite(value ?? '');
    if (normalized == null) return null;
    if (normalized.contains(RegExp(r'\s'))) {
      return 'Website không được chứa khoảng trắng.';
    }
    final uri = Uri.tryParse(normalized);
    if (uri == null ||
        !uri.hasAuthority ||
        !uri.host.contains('.') ||
        uri.host.startsWith('.') ||
        uri.host.endsWith('.')) {
      return 'Nhập website hợp lệ, ví dụ https://congty.vn.';
    }
    return null;
  }

  Future<void> _save() async {
    final formValid = _formKey.currentState?.validate() ?? false;
    if (!formValid) {
      setState(
        () => _error = 'Vui lòng kiểm tra lại các trường được tô đỏ.',
      );
      return;
    }
    if (_industry == null) {
      setState(() => _error = 'Chọn lĩnh vực trong danh mục đã cấu hình.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final body = <String, Object?>{
        'name': _name.text.trim(),
        'industry': _industry,
        'description': _description.text.trim(),
        'address': _address.text.trim(),
        'contactEmail': _email.text.trim(),
        'phone': _phone.text.trim(),
        'website': _normalizeWebsite(_website.text),
        'taxCode': _nullable(_taxCode.text),
      };
      final repository = ref.read(companyRepositoryProvider);
      final token = await _token();
      if (_selectedCompanyId == null) {
        final created = await repository.create(token: token, body: body);
        _selectedCompanyId = created['id'] as String;
      } else {
        await repository.update(
          token: token,
          companyId: _selectedCompanyId!,
          body: body,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _companies.isEmpty
                ? 'Đã tạo hồ sơ công ty.'
                : 'Đã lưu hồ sơ công ty.',
          ),
        ),
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _error = error is ApiFailure
            ? error.message
            : 'Chưa lưu được hồ sơ công ty.',
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _requestVerification() async {
    final companyId = _selectedCompanyId;
    if (companyId == null || _submittingVerification) return;
    final taxController = TextEditingController(text: _taxCode.text.trim());
    final noteController = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xác thực doanh nghiệp (KYC)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: taxController,
              decoration: const InputDecoration(
                labelText: 'Mã số thuế doanh nghiệp',
                hintText: 'VD: 0312345678',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Ghi chú / Link GPKD (tùy chọn)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Gửi duyệt'),
          ),
        ],
      ),
    );
    if (submitted != true || !mounted) {
      taxController.dispose();
      noteController.dispose();
      return;
    }
    final taxCode = taxController.text.trim();
    final note = noteController.text.trim();
    if (taxCode.isEmpty) {
      taxController.dispose();
      noteController.dispose();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập mã số thuế doanh nghiệp.')),
      );
      return;
    }
    setState(() => _submittingVerification = true);
    try {
      final token = await _token();
      await ref.read(companyRepositoryProvider).submitVerification(
        token: token,
        companyId: companyId,
        taxCode: taxCode,
        note: note.isEmpty ? null : note,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã gửi hồ sơ xác thực doanh nghiệp.')),
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ApiFailure ? error.message : 'Không thể gửi yêu cầu.',
          ),
        ),
      );
    } finally {
      taxController.dispose();
      noteController.dispose();
      if (mounted) setState(() => _submittingVerification = false);
    }
  }

  Future<void> _uploadCompanyImage(String purpose) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png'],
    );
    if (file == null) return;
    setState(() => _uploadingImagePurpose = purpose);
    try {
      final bytes = await file.readAsBytes();
      final token = await _token();
      final repository = ref.read(companyRepositoryProvider);
      final uploaded = await repository.uploadImage(
        token: token,
        companyId: companyId,
        purpose: purpose,
        filename: file.name,
        bytes: bytes,
      );
      final field = purpose == 'COMPANY_LOGO' ? 'logoFileId' : 'coverFileId';
      final updated = await repository.update(
        token: token,
        companyId: companyId,
        body: {field: uploaded['id']},
      );
      if (!mounted) return;
      setState(() {
        _companies = _companies
            .map((company) => company['id'] == companyId ? updated : company)
            .toList(growable: false);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            purpose == 'COMPANY_LOGO'
                ? 'Đã cập nhật logo công ty.'
                : 'Đã cập nhật ảnh bìa công ty.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      final message = error is ApiFailure
          ? error.message
          : 'Chưa tải được ảnh công ty.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _uploadingImagePurpose = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final industries = (_catalogs['industries'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
    return Scaffold(
      appBar: AppBar(title: const Text('Hồ sơ công ty')),
      body: _loading
          ? const DashboardSkeleton()
          : _error != null &&
                _companies.isEmpty &&
                _selectedCompanyId == null &&
                _name.text.isEmpty
          ? _CompanyMessage(message: _error!, onRetry: _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_companies.length > 1)
                    DropdownButtonFormField<String>(
                      initialValue: _selectedCompanyId,
                      isDense: false,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Công ty đang quản lý',
                      ),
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
                      onChanged: _uploadingImagePurpose != null
                          ? null
                          : (value) => setState(() {
                              _selectedCompanyId = value;
                              _fillSelected();
                            }),
                    ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _selectedCompanyId == null
                                ? 'Tạo hồ sơ công ty'
                                : 'Thông tin công ty',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          if (industries.isEmpty)
                            const Text(
                              'Danh mục lĩnh vực chưa được cấu hình; chưa thể lưu công ty.',
                            ),
                          TextFormField(
                            controller: _name,
                            decoration: const InputDecoration(
                              labelText: 'Tên công ty',
                            ),
                            validator: _required,
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String?>(
                            initialValue: _industry,
                            isDense: false,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Lĩnh vực',
                            ),
                            validator: (value) => value == null
                                ? 'Vui lòng chọn lĩnh vực.'
                                : null,
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('Chọn lĩnh vực'),
                              ),
                              ...industries.map(
                                (item) => DropdownMenuItem<String?>(
                                  value: item['key'] as String,
                                  child: Text(
                                    item['label'] as String? ??
                                        item['key'] as String,
                                  ),
                                ),
                              ),
                            ],
                            onChanged: industries.isEmpty
                                ? null
                                : (value) => setState(() => _industry = value),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _description,
                            minLines: 3,
                            maxLines: 6,
                            decoration: const InputDecoration(
                              labelText: 'Giới thiệu công ty',
                            ),
                            validator: _required,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _address,
                            decoration: const InputDecoration(
                              labelText: 'Địa chỉ',
                            ),
                            validator: _required,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Email liên hệ',
                            ),
                            validator: _emailValidator,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _phone,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Số điện thoại',
                            ),
                            validator: _required,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _website,
                            keyboardType: TextInputType.url,
                            decoration: const InputDecoration(
                              labelText: 'Website (không bắt buộc)',
                              hintText: 'VD: https://congty.vn',
                            ),
                            validator: _websiteValidator,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _taxCode,
                            decoration: const InputDecoration(
                              labelText: 'Mã số thuế (không bắt buộc)',
                            ),
                          ),
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                _error!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed:
                                _saving ||
                                    _uploadingImagePurpose != null ||
                                    industries.isEmpty
                                ? null
                                : _save,
                            icon: _saving
                                ? const ButtonLoadingDots(size: 5)
                                : const Icon(Icons.save_outlined),
                            label: Text(
                              _saving
                                  ? 'Đang lưu…'
                                  : _selectedCompanyId == null
                                  ? 'Tạo công ty'
                                  : 'Lưu thay đổi',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_selectedCompanyId != null) ...[
                    const SizedBox(height: 12),
                    Builder(
                      builder: (context) {
                        final selectedCompany = _companies
                            .where(
                              (company) => company['id'] == _selectedCompanyId,
                            )
                            .firstOrNull;
                        final logoFileId =
                            selectedCompany?['logoFileId'] as String?;
                        final coverFileId =
                            selectedCompany?['coverFileId'] as String?;
                        return CompanyImageControls(
                          hasLogo: logoFileId != null,
                          hasCover: coverFileId != null,
                          logoFileId: logoFileId,
                          coverFileId: coverFileId,
                          enabled: !_saving,
                          uploadingPurpose: _uploadingImagePurpose,
                          onUpload: _uploadCompanyImage,
                        );
                      },
                    ),
                  ],
                      if (_selectedCompanyId != null) ...[
                        const SizedBox(height: 12),
                        Builder(
                          builder: (context) {
                            final selectedCompany = _companies
                                .where(
                                  (company) => company['id'] == _selectedCompanyId,
                                )
                                .firstOrNull;
                            final status =
                                selectedCompany?['verificationStatus']
                                    as String? ??
                                'UNVERIFIED';
                            final note =
                                selectedCompany?['verificationNote'] as String?;
                            return _CompanyVerificationCard(
                              status: status,
                              note: note,
                              submitting: _submittingVerification,
                              onSubmit: _requestVerification,
                            );
                          },
                        ),
                      ],
                      if (_selectedCompanyId != null) ...[
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => context.push(
                            '/recruiter/company/${_selectedCompanyId!}/notices',
                          ),
                      icon: const Icon(Icons.gavel_outlined),
                      label: const Text('Thông báo kiểm duyệt'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => context.push('/recruiter/jobs'),
                      icon: const Icon(Icons.work_outline),
                      label: const Text('Quản lý tin tuyển dụng'),
                    ),
                  ],
                ],
              ),
            ),
            ),
      bottomNavigationBar: const InternGoNavigationBar(
        role: UserRole.recruiter,
        selectedIndex: 4,
      ),
    );
  }
}

class CompanyImageControls extends StatelessWidget {
  const CompanyImageControls({
    required this.hasLogo,
    required this.hasCover,
    required this.enabled,
    required this.onUpload,
    this.logoFileId,
    this.coverFileId,
    this.uploadingPurpose,
    super.key,
  });

  final bool hasLogo;
  final bool hasCover;
  final String? logoFileId;
  final String? coverFileId;
  final bool enabled;
  final String? uploadingPurpose;
  final ValueChanged<String> onUpload;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Ảnh công ty', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          _control(
            context,
            purpose: 'COMPANY_LOGO',
            label: 'logo',
            hasFile: hasLogo,
            fileId: logoFileId,
            previewWidth: 44,
          ),
          const SizedBox(height: 8),
          _control(
            context,
            purpose: 'COMPANY_COVER',
            label: 'ảnh bìa',
            hasFile: hasCover,
            fileId: coverFileId,
            previewWidth: 72,
          ),
          const SizedBox(height: 4),
          Text(
            'Tệp JPG hoặc PNG. Dung lượng được máy chủ kiểm tra theo cấu hình.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );

  Widget _control(
    BuildContext context, {
    required String purpose,
    required String label,
    required bool hasFile,
    required String? fileId,
    required double previewWidth,
  }) {
    final isBusy = uploadingPurpose == purpose;
    final isDisabled = !enabled || uploadingPurpose != null;
    final title = label == 'ảnh bìa' ? 'ảnh bìa' : label;
    return Row(
      children: [
        if (hasFile) ...[
          Container(
            width: previewWidth,
            height: 44,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: AuthenticatedImage(
              fileId: fileId,
              width: previewWidth,
              height: 44,
              borderRadius: BorderRadius.circular(8),
              fallbackBuilder: (_) => Icon(
                purpose == 'COMPANY_LOGO'
                    ? Icons.business_outlined
                    : Icons.panorama_outlined,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(child: Text(hasFile ? 'Đã có $title' : 'Chưa có $title')),
        OutlinedButton.icon(
          onPressed: isDisabled ? null : () => onUpload(purpose),
          icon: isBusy
              ? const ButtonLoadingDots(size: 5)
              : const Icon(Icons.upload_outlined),
          label: Text(
            isBusy
                ? 'Đang tải ${label == 'logo' ? 'logo' : 'ảnh bìa'}…'
                : '${hasFile ? 'Thay' : 'Tải'} ${label == 'logo' ? 'logo' : 'ảnh bìa'}',
          ),
        ),
      ],
    );
  }
}

class CompanyModerationNoticesScreen extends ConsumerStatefulWidget {
  const CompanyModerationNoticesScreen({required this.companyId, super.key});
  final String companyId;

  @override
  ConsumerState<CompanyModerationNoticesScreen> createState() =>
      _CompanyModerationNoticesScreenState();
}

class _CompanyModerationNoticesScreenState
    extends ConsumerState<CompanyModerationNoticesScreen> {
  late Future<List<Map<String, dynamic>>> _notices;

  @override
  void initState() {
    super.initState();
    _notices = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final user = await ref.read(firebaseUserProvider.future);
    final token = await user?.getIdToken();
    if (token == null || token.isEmpty) {
      throw const ApiFailure(code: 'AUTHENTICATION_REQUIRED', statusCode: 401);
    }
    return ref
        .read(companyRepositoryProvider)
        .moderationNotices(token: token, companyId: widget.companyId);
  }

  void _reload() => setState(() {
        _notices = _load();
      });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Thông báo kiểm duyệt')),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _notices,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const JobListSkeleton();
        }
        if (snapshot.hasError) {
          return _CompanyMessage(
            message: snapshot.error is ApiFailure
                ? (snapshot.error! as ApiFailure).message
                : 'Không tải được thông báo.',
            onRetry: _reload,
          );
        }
        final notices = snapshot.data ?? const <Map<String, dynamic>>[];
        if (notices.isEmpty) {
          return const _CompanyMessage(
            message: 'Chưa có quyết định kiểm duyệt được công bố.',
          );
        }
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: notices.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final item = notices[index];
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.gavel_outlined),
                  title: Text(item['jobTitle'] as String? ?? 'Tin tuyển dụng'),
                  subtitle: Text(
                    '${item['action']} · ${item['moderationReason']}\n${item['publishedReason'] ?? ''}',
                  ),
                  isThreeLine: true,
                ),
              );
            },
          ),
        );
      },
    ),
  );
}

class _CompanyMessage extends StatelessWidget {
  const _CompanyMessage({required this.message, this.onRetry});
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

class _CompanyVerificationCard extends StatelessWidget {
  const _CompanyVerificationCard({
    required this.status,
    required this.note,
    required this.submitting,
    required this.onSubmit,
  });

  final String status;
  final String? note;
  final bool submitting;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final (label, color, icon) = switch (status) {
      'VERIFIED' => ('Đã xác thực', colors.success, Icons.verified_rounded),
      'PENDING' => ('Đang chờ duyệt', colors.warning, Icons.hourglass_top),
      'REJECTED' => ('Bị từ chối', colors.danger, Icons.error_outline),
      _ => ('Chưa xác thực', colors.textSecondary, Icons.verified_outlined),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Trạng thái xác thực: $label',
                    style: Theme.of(
                      context,
                    ).textTheme.titleSmall?.copyWith(color: color),
                  ),
                ),
              ],
            ),
            if (note != null && note!.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(note!, style: Theme.of(context).textTheme.bodySmall),
            ],
            if (status == 'UNVERIFIED' || status == 'REJECTED') ...[
              const SizedBox(height: 10),
              FilledButton.tonalIcon(
                onPressed: submitting ? null : onSubmit,
                icon: const Icon(Icons.verified_user_outlined, size: 18),
                label: submitting
                    ? const ButtonLoadingDots()
                    : const Text('Gửi yêu cầu xác thực (KYC)'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String? _required(String? value) =>
    value == null || value.trim().isEmpty ? 'Trường này là bắt buộc.' : null;
String? _emailValidator(String? value) =>
    value != null && value.contains('@') ? null : 'Nhập email hợp lệ.';
Object? _nullable(String value) => value.trim().isEmpty ? null : value.trim();
