import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/app_skeletons.dart';
import '../auth/auth_models.dart';
import '../auth/auth_providers.dart';
import 'admin_repository.dart';

String _adminError(Object error, String fallback) =>
    error is ApiFailure ? error.message : fallback;

class AdminCompanyTransferScreen extends ConsumerStatefulWidget {
  const AdminCompanyTransferScreen({super.key});

  @override
  ConsumerState<AdminCompanyTransferScreen> createState() =>
      _AdminCompanyTransferScreenState();
}

class _AdminCompanyTransferScreenState
    extends ConsumerState<AdminCompanyTransferScreen> {
  final _formKey = GlobalKey<FormState>();
  final _companySearch = TextEditingController();
  final _recruiterSearch = TextEditingController();
  final _reason = TextEditingController();
  List<Map<String, dynamic>> _companies = const [];
  List<Map<String, dynamic>> _recruiters = const [];
  Map<String, dynamic>? _selectedCompany;
  Map<String, dynamic>? _selectedRecruiter;
  bool _searchingCompanies = false;
  bool _searchingRecruiters = false;
  bool _submitting = false;
  String? _message;
  String? _error;

  @override
  void dispose() {
    _companySearch.dispose();
    _recruiterSearch.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<String> _token() async {
    final token = await ref.read(firebaseIdTokenProvider.future);
    if (token == null || token.isEmpty) {
      throw const ApiFailure(code: 'AUTHENTICATION_REQUIRED', statusCode: 401);
    }
    return token;
  }

  Future<void> _searchCompanies() async {
    setState(() {
      _searchingCompanies = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(adminRepositoryProvider)
          .searchCompanies(token: await _token(), query: _companySearch.text);
      if (mounted) setState(() => _companies = result.items);
    } catch (error) {
      if (mounted) {
        setState(() => _error = _adminError(error, 'Không thể tìm công ty.'));
      }
    } finally {
      if (mounted) setState(() => _searchingCompanies = false);
    }
  }

  Future<void> _searchRecruiters() async {
    setState(() {
      _searchingRecruiters = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(adminRepositoryProvider)
          .searchRecruiters(
            token: await _token(),
            query: _recruiterSearch.text,
          );
      if (mounted) setState(() => _recruiters = result.items);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = _adminError(error, 'Không thể tìm nhà tuyển dụng.'),
        );
      }
    } finally {
      if (mounted) setState(() => _searchingRecruiters = false);
    }
  }

  Future<void> _transfer() async {
    final company = _selectedCompany;
    final recruiter = _selectedRecruiter;
    if (company == null) {
      setState(() => _error = 'Hãy tìm và chọn công ty cần chuyển.');
      return;
    }
    if (recruiter == null) {
      setState(() => _error = 'Hãy tìm và chọn nhà tuyển dụng mới.');
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    final companyId = company['id'] as String;
    final recruiterId = recruiter['id'] as String;
    final currentRecruiter =
        company['currentRecruiter'] as Map<String, dynamic>?;
    if (currentRecruiter == null) {
      setState(
        () => _error =
            'Công ty chưa có đúng một chủ sở hữu hiện tại; không thể chuyển.',
      );
      return;
    }
    if (recruiter['status'] != 'ACTIVE') {
      setState(
        () => _error = 'Chỉ có thể chuyển cho nhà tuyển dụng đang hoạt động.',
      );
      return;
    }
    if (recruiterId == currentRecruiter['id']) {
      setState(
        () => _error = 'Hãy chọn nhà tuyển dụng khác chủ sở hữu hiện tại.',
      );
      return;
    }
    final reason = _reason.text.trim();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xác nhận chuyển quyền sở hữu?'),
        content: Text(
          'Công ty: ${company['name']}\n'
          'Chủ sở hữu hiện tại: ${currentRecruiter['displayName']}\n'
          'Nhà tuyển dụng mới: ${recruiter['displayName']} (${recruiter['email']})\n\n'
          'Lý do: $reason',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xác nhận chuyển'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _submitting = true;
      _error = null;
      _message = null;
    });
    try {
      final result = await ref
          .read(adminRepositoryProvider)
          .transferCompany(
            token: await _token(),
            companyId: companyId,
            newRecruiterUserId: recruiterId,
            reason: reason,
          );
      if (!mounted) return;
      setState(() {
        _message =
            'Đã chuyển quyền sở hữu. Chủ sở hữu mới: ${result['newOwnerUserId'] ?? recruiterId}';
        _selectedCompany = null;
        _selectedRecruiter = null;
        _reason.clear();
      });
      await _searchCompanies();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = _adminError(
            error,
            'Không thể chuyển quyền sở hữu công ty. Hãy kiểm tra ID và thử lại.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Widget _companyResult(Map<String, dynamic> company) {
    final owner = company['currentRecruiter'] as Map<String, dynamic>?;
    final selected = _selectedCompany?['id'] == company['id'];
    return Card(
      child: ListTile(
        selected: selected,
        leading: const Icon(Icons.business_outlined),
        title: Text(company['name'] as String? ?? 'Company'),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ID: ${company['id']}'),
            Text(
              'Ngành: ${company['industryKey'] ?? '—'} · Địa chỉ: ${company['address'] ?? '—'}',
            ),
            Text('Số tin: ${company['jobCount'] ?? 0}'),
            Text(
              owner == null
                  ? 'Chủ sở hữu hiện tại: chưa xác định duy nhất'
                  : 'Chủ sở hữu: ${owner['displayName']} · ${owner['email']} · ${_accountStatus(owner['status'])}',
            ),
          ],
        ),
        trailing: selected
            ? Icon(Icons.check_circle, color: context.appColors.primary)
            : null,
        onTap: () => setState(() {
          _selectedCompany = company;
          _selectedRecruiter = null;
          _error = null;
        }),
      ),
    );
  }

  Widget _recruiterResult(Map<String, dynamic> recruiter) {
    final selected = _selectedRecruiter?['id'] == recruiter['id'];
    return Card(
      child: ListTile(
        selected: selected,
        leading: const Icon(Icons.person_outline),
        title: Text(recruiter['displayName'] as String? ?? 'Recruiter'),
        subtitle: Text(
          'ID: ${recruiter['id']}\n${recruiter['email']} · ${_accountStatus(recruiter['status'])}',
        ),
        trailing: selected
            ? Icon(Icons.check_circle, color: context.appColors.primary)
            : null,
        onTap: () => setState(() {
          _selectedRecruiter = recruiter;
          _error = null;
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Chuyển công ty')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Chuyển quyền sở hữu sẽ kết thúc quyền quản lý hiện tại và cấp quyền cho nhà tuyển dụng mới. Hệ thống ghi lại lý do trong nhật ký kiểm toán.',
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _companySearch,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _searchCompanies(),
          decoration: const InputDecoration(
            labelText: 'Tìm công ty theo tên',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: _searchingCompanies ? null : _searchCompanies,
          icon: _searchingCompanies
              ? const ButtonLoadingDots(size: 5)
              : const Icon(Icons.search),
          label: const Text('Tìm công ty'),
        ),
        if (_companies.isEmpty && !_searchingCompanies)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('Chưa có kết quả. Hãy tìm công ty theo tên.'),
          ),
        for (final company in _companies) _companyResult(company),
        if (_selectedCompany != null) ...[
          const SizedBox(height: 8),
          Text(
            'Công ty đã chọn: ${_selectedCompany!['name']} · ${_selectedCompany!['id']}',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _recruiterSearch,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _searchRecruiters(),
            decoration: const InputDecoration(
              labelText: 'Tìm nhà tuyển dụng theo tên hoặc email',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _searchingRecruiters ? null : _searchRecruiters,
            icon: _searchingRecruiters
                ? const ButtonLoadingDots(size: 5)
                : const Icon(Icons.search),
            label: const Text('Tìm nhà tuyển dụng'),
          ),
          for (final recruiter in _recruiters) _recruiterResult(recruiter),
        ],
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _reason,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Lý do chuyển',
                  alignLabelWithHint: true,
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Nhập lý do kiểm toán.'
                    : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                _AdminInlineMessage(message: _error!, isError: true),
              ],
              if (_message != null) ...[
                const SizedBox(height: 12),
                _AdminInlineMessage(message: _message!),
              ],
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _submitting ? null : _transfer,
                icon: _submitting
                    ? const ButtonLoadingDots(size: 5)
                    : const Icon(Icons.swap_horiz),
                label: const Text('Chuyển quyền sở hữu'),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

String _accountStatus(Object? status) => switch (status) {
  'ACTIVE' => 'Đang hoạt động',
  'LOCKED' => 'Đang khóa',
  'DISABLED' => 'Đã vô hiệu hóa',
  _ => 'Không rõ trạng thái',
};

class AdminCapabilitiesScreen extends ConsumerStatefulWidget {
  const AdminCapabilitiesScreen({super.key});

  @override
  ConsumerState<AdminCapabilitiesScreen> createState() =>
      _AdminCapabilitiesScreenState();
}

class _AdminCapabilitiesScreenState
    extends ConsumerState<AdminCapabilitiesScreen> {
  final _createFormKey = GlobalKey<FormState>();
  final _permissionFormKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _createReason = TextEditingController();
  final _adminSearch = TextEditingController();
  final _permissionReason = TextEditingController();
  List<Map<String, dynamic>> _admins = const [];
  Map<String, dynamic>? _selectedAdmin;
  String _permission = 'CAN_CREATE_ADMIN';
  bool _grant = true;
  bool _creating = false;
  bool _changing = false;
  bool _searchingAdmins = false;
  bool _initialAdminSearchScheduled = false;
  String? _createdAdminId;
  String? _createError;
  String? _adminListError;
  String? _permissionMessage;
  String? _permissionError;

  @override
  void dispose() {
    _email.dispose();
    _createReason.dispose();
    _adminSearch.dispose();
    _permissionReason.dispose();
    super.dispose();
  }

  Future<String> _token() async {
    final token = await ref.read(firebaseIdTokenProvider.future);
    if (token == null || token.isEmpty) {
      throw const ApiFailure(code: 'AUTHENTICATION_REQUIRED', statusCode: 401);
    }
    return token;
  }

  Future<void> _searchAdmins() async {
    setState(() {
      _searchingAdmins = true;
      _adminListError = null;
    });
    try {
      final result = await ref
          .read(adminRepositoryProvider)
          .searchAdmins(token: await _token(), query: _adminSearch.text);
      if (!mounted) return;
      final selectedId = _selectedAdmin?['id'];
      setState(() {
        _admins = result.items;
        if (selectedId != null) {
          for (final admin in result.items) {
            if (admin['id'] == selectedId) {
              _selectedAdmin = admin;
              break;
            }
          }
        }
      });
    } catch (error) {
      if (mounted) {
        setState(
          () => _adminListError = _adminError(
            error,
            'Không thể tải danh sách Admin.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _searchingAdmins = false);
    }
  }

  Future<void> _createAdmin() async {
    if (!_createFormKey.currentState!.validate()) return;
    setState(() {
      _creating = true;
      _createError = null;
      _createdAdminId = null;
    });
    try {
      final result = await ref
          .read(adminRepositoryProvider)
          .createAdmin(
            token: await _token(),
            email: _email.text.trim(),
            reason: _createReason.text.trim(),
          );
      if (mounted) {
        setState(() {
          _createdAdminId = result['id'] as String?;
          _createReason.clear();
        });
        await _searchAdmins();
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _createError = _adminError(
            error,
            'Không thể tạo tài khoản Admin. Hãy kiểm tra email và thử lại.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  bool _hasPermission(Map<String, dynamic> admin, String permission) =>
      permission == 'CAN_READ_CASE_CHAT'
      ? admin['canReadCaseChat'] == true
      : admin['canCreateAdmin'] == true;

  Future<void> _changePermission() async {
    final selectedAdmin = _selectedAdmin;
    if (selectedAdmin == null) {
      setState(() => _permissionError = 'Hãy chọn Admin trong danh sách.');
      return;
    }
    if (!_permissionFormKey.currentState!.validate()) return;
    setState(() {
      _changing = true;
      _permissionError = null;
      _permissionMessage = null;
    });
    try {
      await ref
          .read(adminRepositoryProvider)
          .setAdminCapability(
            token: await _token(),
            adminUserId: selectedAdmin['id'] as String,
            permission: _permission,
            granted: _grant,
            reason: _permissionReason.text.trim(),
          );
      if (mounted) {
        setState(() {
          _permissionMessage = 'Đã cập nhật quyền quản trị.';
          _permissionReason.clear();
        });
        await _searchAdmins();
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _permissionError = _adminError(
            error,
            'Không thể cập nhật $_permission. Hãy kiểm tra ID và thử lại.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _changing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accountState = ref.watch(authSessionProvider);
    final account = accountState.asData?.value;
    if (accountState.isLoading) {
      return const Scaffold(body: DashboardSkeleton());
    }
    if (account?.role != UserRole.admin ||
        !account!.permissions.contains('CAN_CREATE_ADMIN')) {
      return Scaffold(
        appBar: AppBar(title: const Text('Quản lý Admin')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Tài khoản cần quyền CAN_CREATE_ADMIN để mở chức năng này.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    if (!_initialAdminSearchScheduled) {
      _initialAdminSearchScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchAdmins();
      });
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Quản lý Admin')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _createFormKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Tạo tài khoản Admin',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email Admin mới',
                      ),
                      validator: (value) =>
                          value == null ||
                              !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                  .hasMatch(value.trim())
                          ? 'Nhập email hợp lệ.'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _createReason,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Lý do tạo tài khoản',
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Nhập lý do kiểm toán.'
                          : null,
                    ),
                    if (_createError != null) ...[
                      const SizedBox(height: 12),
                      _AdminInlineMessage(
                        message: _createError!,
                        isError: true,
                      ),
                    ],
                    if (_createdAdminId != null) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'Đã tạo Admin. Tài khoản mới đặt mật khẩu qua OTP.',
                      ),
                      SelectableText('Admin User ID: $_createdAdminId'),
                    ],
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _creating ? null : _createAdmin,
                      child: _creating
                          ? const ButtonLoadingDots(size: 5)
                          : const Text('Tạo Admin'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Danh sách Admin',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _adminSearch,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _searchAdmins(),
                    decoration: const InputDecoration(
                      labelText: 'Tìm theo tên hoặc email',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _searchingAdmins ? null : _searchAdmins,
                    icon: _searchingAdmins
                        ? const ButtonLoadingDots(size: 5)
                        : const Icon(Icons.search),
                    label: const Text('Tìm Admin'),
                  ),
                  if (_adminListError != null)
                    _AdminInlineMessage(
                      message: _adminListError!,
                      isError: true,
                    ),
                  if (_admins.isEmpty && !_searchingAdmins)
                    const Text('Chưa có Admin phù hợp.'),
                  for (final admin in _admins)
                    Card(
                      child: ListTile(
                        selected: _selectedAdmin?['id'] == admin['id'],
                        leading: const Icon(
                          Icons.admin_panel_settings_outlined,
                        ),
                        title: Text(admin['displayName'] as String? ?? 'Admin'),
                        subtitle: Text(
                          '${admin['email']}\n'
                          'ID: ${admin['id']}\n'
                          'Trạng thái: ${_accountStatus(admin['status'])}\n'
                          'CAN_CREATE_ADMIN: ${admin['canCreateAdmin'] == true ? 'Đã cấp' : 'Chưa cấp'}\n'
                          'CAN_READ_CASE_CHAT: ${admin['canReadCaseChat'] == true ? 'Đã cấp' : 'Chưa cấp'}',
                        ),
                        trailing: _selectedAdmin?['id'] == admin['id']
                            ? Icon(Icons.check_circle, color: context.appColors.primary)
                            : null,
                        onTap: () => setState(() {
                          _selectedAdmin = admin;
                          _grant = !_hasPermission(admin, _permission);
                          _permissionError = null;
                          _permissionMessage = null;
                        }),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _permissionFormKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Quyền quản trị',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Hỗ trợ CAN_CREATE_ADMIN và CAN_READ_CASE_CHAT. Chọn tài khoản trong danh sách để xem trạng thái và thay đổi quyền.',
                    ),
                    const SizedBox(height: 12),
                    if (_selectedAdmin == null)
                      const Text('Chưa chọn Admin.')
                    else
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          _selectedAdmin!['displayName'] as String? ?? 'Admin',
                        ),
                        subtitle: Text(
                          '${_selectedAdmin!['email']} · ${_selectedAdmin!['id']}',
                        ),
                      ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: _permission,
                      decoration: const InputDecoration(
                        labelText: 'Loại quyền',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'CAN_CREATE_ADMIN',
                          child: Text('CAN_CREATE_ADMIN'),
                        ),
                        DropdownMenuItem(
                          value: 'CAN_READ_CASE_CHAT',
                          child: Text('CAN_READ_CASE_CHAT'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() {
                          _permission = value;
                          if (_selectedAdmin != null) {
                            _grant = !_hasPermission(_selectedAdmin!, value);
                          }
                        });
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        _grant ? 'Cấp $_permission' : 'Thu hồi $_permission',
                      ),
                      value: _grant,
                      onChanged: (value) => setState(() => _grant = value),
                    ),
                    TextFormField(
                      controller: _permissionReason,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Lý do thay đổi quyền',
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Nhập lý do kiểm toán.'
                          : null,
                    ),
                    if (_permissionError != null) ...[
                      const SizedBox(height: 12),
                      _AdminInlineMessage(
                        message: _permissionError!,
                        isError: true,
                      ),
                    ],
                    if (_permissionMessage != null) ...[
                      const SizedBox(height: 12),
                      _AdminInlineMessage(message: _permissionMessage!),
                    ],
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _changing ? null : _changePermission,
                      child: _changing
                          ? const ButtonLoadingDots(size: 5)
                          : Text(_grant ? 'Cấp quyền' : 'Thu hồi quyền'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AdminCompanyVerificationScreen extends ConsumerStatefulWidget {
  const AdminCompanyVerificationScreen({super.key});

  @override
  ConsumerState<AdminCompanyVerificationScreen> createState() =>
      _AdminCompanyVerificationScreenState();
}

class _AdminCompanyVerificationScreenState
    extends ConsumerState<AdminCompanyVerificationScreen> {
  String _statusFilter = 'PENDING';
  late Future<ApiListResult> _companies;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _companies = _load();
  }

  Future<String> _token() async {
    final user = await ref.read(firebaseUserProvider.future);
    final token = await user?.getIdToken();
    if (token == null || token.isEmpty) {
      throw const ApiFailure(code: 'AUTHENTICATION_REQUIRED', statusCode: 401);
    }
    return token;
  }

  Future<ApiListResult> _load() async {
    final token = await _token();
    return ref.read(adminRepositoryProvider).searchCompanies(
      token: token,
      verificationStatus: _statusFilter,
      pageSize: 50,
    );
  }

  void _reload() {
    setState(() {
      _companies = _load();
    });
  }

  Future<void> _decide(Map<String, dynamic> company, String decision) async {
    final companyId = company['id'] as String? ?? '';
    if (companyId.isEmpty || _submitting) return;
    final noteController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          decision == 'VERIFIED'
              ? 'Xác thực doanh nghiệp'
              : 'Từ chối xác thực',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(company['name'] as String? ?? 'Công ty'),
            const SizedBox(height: 12),
            TextField(
              controller: noteController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Ghi chú (tùy chọn)',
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
            child: Text(decision == 'VERIFIED' ? 'Xác nhận' : 'Từ chối'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      noteController.dispose();
      return;
    }
    setState(() => _submitting = true);
    try {
      final token = await _token();
      await ref.read(adminRepositoryProvider).verifyCompany(
        token: token,
        companyId: companyId,
        decision: decision,
        note: noteController.text.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            decision == 'VERIFIED'
                ? 'Đã xác thực doanh nghiệp.'
                : 'Đã từ chối hồ sơ xác thực.',
          ),
        ),
      );
      _reload();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _adminError(error, 'Không thể cập nhật trạng thái xác thực.'),
          ),
        ),
      );
    } finally {
      noteController.dispose();
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _toggleRecruiterLock(
    Map<String, dynamic> company,
    Map<String, dynamic> recruiter,
  ) async {
    final recruiterId = recruiter['id'] as String? ?? '';
    if (recruiterId.isEmpty || _submitting) return;
    final isLocked = recruiter['status'] == 'LOCKED';
    final nextStatus = isLocked ? 'ACTIVE' : 'LOCKED';
    final reasonController = TextEditingController(
      text: isLocked ? 'Đã xem xét lại hồ sơ công ty và mở khóa.' : '',
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          isLocked
              ? 'Mở khóa tài khoản nhà tuyển dụng'
              : 'Khóa tài khoản nhà tuyển dụng',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${company['name'] ?? 'Công ty'}\n'
              'Tài khoản: ${recruiter['displayName'] ?? ''} (${recruiter['email'] ?? ''})',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Lý do (bắt buộc)',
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
            child: Text(isLocked ? 'Mở khóa' : 'Khóa tài khoản'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      reasonController.dispose();
      return;
    }
    final reason = reasonController.text.trim();
    reasonController.dispose();
    if (reason.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập lý do.')),
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      final token = await _token();
      await ref.read(adminRepositoryProvider).setRecruiterAccountStatus(
        token: token,
        userId: recruiterId,
        status: nextStatus,
        reason: reason,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isLocked
                ? 'Đã mở khóa tài khoản nhà tuyển dụng.'
                : 'Đã khóa tài khoản nhà tuyển dụng.',
          ),
        ),
      );
      _reload();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _adminError(error, 'Không thể cập nhật trạng thái tài khoản.'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Scaffold(
      appBar: AppBar(title: const Text('Xác thực doanh nghiệp')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'PENDING', label: Text('Chờ duyệt')),
                  ButtonSegment(value: 'VERIFIED', label: Text('Đã duyệt')),
                  ButtonSegment(value: 'REJECTED', label: Text('Từ chối')),
                  ButtonSegment(value: '', label: Text('Tất cả')),
                ],
                selected: {_statusFilter},
                onSelectionChanged: (v) {
                  setState(() {
                    _statusFilter = v.first;
                    _companies = _load();
                  });
                },
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => _reload(),
              child: FutureBuilder<ApiListResult>(
                future: _companies,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const JobListSkeleton();
                  }
                  if (snapshot.hasError) {
                    return ListView(
                      padding: const EdgeInsets.all(24),
                      children: [
                        _AdminInlineMessage(
                          message: _adminError(
                            snapshot.error!,
                            'Không thể tải danh sách công ty.',
                          ),
                          isError: true,
                        ),
                      ],
                    );
                  }
                  final items = snapshot.data?.items ?? const [];
                  if (items.isEmpty) {
                    return ListView(
                      padding: const EdgeInsets.all(24),
                      children: const [
                        Center(
                          child: Text(
                            'Không có doanh nghiệp nào trong trạng thái này.',
                          ),
                        ),
                      ],
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final company = items[index];
                      final taxCode = company['taxCode'] as String?;
                      final note = company['verificationNote'] as String?;
                      final currentRecruiter =
                          company['currentRecruiter'] as Map<String, dynamic>?;
                      final recruiterLocked =
                          currentRecruiter?['status'] == 'LOCKED';
                      final verificationStatus =
                          company['verificationStatus'] as String? ?? 'PENDING';
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                company['name'] as String? ?? 'Công ty',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'MST: ${taxCode ?? 'Chưa cập nhật'} · ${company['address'] ?? '—'}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              if (currentRecruiter != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Chủ sở hữu: ${currentRecruiter['displayName'] ?? ''} (${currentRecruiter['email'] ?? ''}) · ${recruiterLocked ? 'Đang khóa' : 'Đang hoạt động'}',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: recruiterLocked
                                            ? Theme.of(context)
                                                .colorScheme
                                                .error
                                            : colors.textSecondary,
                                        fontWeight: recruiterLocked
                                            ? FontWeight.w600
                                            : null,
                                      ),
                                ),
                              ],
                              if (note != null && note.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  'Ghi chú: $note',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: colors.textSecondary),
                                ),
                              ],
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  if (verificationStatus != 'VERIFIED')
                                    FilledButton.icon(
                                      onPressed: _submitting
                                          ? null
                                          : () => _decide(company, 'VERIFIED'),
                                      icon: const Icon(
                                        Icons.verified_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Duyệt'),
                                    ),
                                  if (verificationStatus != 'REJECTED')
                                    OutlinedButton(
                                      onPressed: _submitting
                                          ? null
                                          : () => _decide(company, 'REJECTED'),
                                      child: const Text('Từ chối'),
                                    ),
                                  if (currentRecruiter != null)
                                    recruiterLocked
                                        ? FilledButton.tonalIcon(
                                            onPressed: _submitting
                                                ? null
                                                : () => _toggleRecruiterLock(
                                                    company,
                                                    currentRecruiter,
                                                  ),
                                            icon: const Icon(
                                              Icons.lock_open_rounded,
                                              size: 18,
                                            ),
                                            label: const Text('Mở khóa TK'),
                                          )
                                        : OutlinedButton.icon(
                                            onPressed: _submitting
                                                ? null
                                                : () => _toggleRecruiterLock(
                                                    company,
                                                    currentRecruiter,
                                                  ),
                                            icon: const Icon(
                                              Icons.lock_outline,
                                              size: 18,
                                            ),
                                            label: const Text('Khóa TK'),
                                          ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminInlineMessage extends StatelessWidget {
  const _AdminInlineMessage({required this.message, this.isError = false});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) => Text(
    message,
    style: TextStyle(
      color: isError ? Theme.of(context).colorScheme.error : null,
    ),
  );
}
