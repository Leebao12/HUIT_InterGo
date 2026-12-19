import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_navigation_bar.dart';
import '../../app/theme.dart';
import '../../core/config/build_environment.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/app_motion.dart';
import '../../core/widgets/app_skeletons.dart';
import '../../core/widgets/authenticated_image.dart';
import '../auth/auth_providers.dart';
import '../auth/auth_models.dart';
import '../notifications/notification_bell_button.dart';
import '../profile/profile_providers.dart';
import 'candidate_browse_components.dart';
import 'job_models.dart';
import 'jobs_providers.dart';
import 'jobs_repository.dart';

enum _JobTab { discover, recommended, saved }

enum _CandidateJobsAction {
  profile,
  applications,
  interviews,
  conversations,
  notifications,
  reports,
  refresh,
  signOut,
}

class CandidateJobsScreen extends ConsumerStatefulWidget {
  const CandidateJobsScreen({this.showSavedOnly = false, super.key});

  final bool showSavedOnly;

  @override
  ConsumerState<CandidateJobsScreen> createState() =>
      _CandidateJobsScreenState();
}

class _CandidateJobsScreenState extends ConsumerState<CandidateJobsScreen> {
  final _searchController = TextEditingController();
  late _JobTab _tab;
  late Future<JobPageModel> _page;
  late final Future<Map<String, dynamic>> _browseCatalogs;
  final Map<_JobTab, JobPageModel> _cachedPages = {};
  String? _industry;
  String? _industryLabel;
  String? _location;
  String? _jobType;
  String? _workMode;
  String? _workModeLabel;
  int? _salaryMin;
  String _sort = 'newest';

  @override
  void initState() {
    super.initState();
    _tab = widget.showSavedOnly ? _JobTab.saved : _JobTab.discover;
    _page = _load();
    _browseCatalogs = ref.read(jobsRepositoryProvider).publicBrowseCatalogs();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<String?> _token() async {
    final user = await ref.read(firebaseUserProvider.future);
    final token = await user?.getIdToken();
    return token == null || token.isEmpty ? null : token;
  }

  Future<JobPageModel> _load() async {
    final tab = _tab;
    final token = await _token();
    final repository = ref.read(jobsRepositoryProvider);
    if (tab != _JobTab.discover && token == null) {
      throw const ApiFailure(code: 'AUTHENTICATION_REQUIRED', statusCode: 401);
    }
    final page = await switch (tab) {
      _JobTab.discover => repository.browse(
        token: token,
        query: _searchController.text,
        industry: _industry,
        location: _location,
        jobType: _jobType,
        workMode: _workMode,
        salaryMin: _salaryMin,
        sort: _sort,
      ),
      _JobTab.recommended => _loadRecommendedWithSkillFallback(
        repository: repository,
        token: token!,
      ),
      _JobTab.saved => repository.saved(token: token!),
    };
    _cachedPages[tab] = page;
    return page;
  }

  Future<JobPageModel> _loadRecommendedWithSkillFallback({
    required JobsRepository repository,
    required String token,
  }) async {
    final serverPage = await repository.recommendations(token: token);
    if (serverPage.items.isNotEmpty) return serverPage;
    try {
      final profile = await ref
          .read(profileRepositoryProvider)
          .profile(token: token);
      final skillNames = (profile['skills'] as List? ?? const [])
          .whereType<Map>()
          .map((s) => (s['name'] as String? ?? '').trim())
          .where((name) => name.isNotEmpty)
          .map((name) => name.toLowerCase())
          .toSet();
      if (skillNames.isEmpty) return serverPage;
      final browsePage = await repository.browse(token: token);
      final desiredLocation =
          (profile['desiredLocation'] as String? ?? '').trim().toLowerCase();
      final desiredJobType = (profile['desiredJobTypeKey'] as String? ?? '')
          .trim();
      final scored = <({JobCardModel job, int score})>[];
      for (final job in browsePage.items) {
        final matchedSkills = job.skills
            .where((s) => skillNames.contains(s.trim().toLowerCase()))
            .toList(growable: false);
        if (matchedSkills.isEmpty) continue;
        final reasons = <String>[
          ...matchedSkills.map((s) => 'Kỹ năng phù hợp: $s'),
        ];
        var score = matchedSkills.length * 3;
        if (desiredJobType.isNotEmpty && job.jobTypeKey == desiredJobType) {
          score += 1;
          reasons.add('Loại công việc phù hợp');
        }
        if (desiredLocation.isNotEmpty &&
            (job.location ?? '').toLowerCase().contains(desiredLocation)) {
          score += 2;
          reasons.add('Địa điểm phù hợp: ${job.location}');
        }
        scored.add((
          job: job.copyWith(matchReasons: reasons),
          score: score,
        ));
      }
      scored.sort((a, b) => b.score.compareTo(a.score));
      final items = scored.map((e) => e.job).toList(growable: false);
      return JobPageModel(
        items: items,
        page: 1,
        pageSize: browsePage.pageSize,
        total: items.length,
      );
    } catch (_) {
      return serverPage;
    }
  }

  void _reload() {
    setState(() {
      _page = _load();
    });
  }

  Future<void> _refresh() async {
    final request = _load();
    setState(() {
      _page = request;
    });
    try {
      await request;
    } catch (_) {
      // FutureBuilder renders the request error in the page.
    }
  }

  void _changeTab(_JobTab tab) {
    setState(() {
      _tab = tab;
      _page = _load();
    });
  }

  Future<JobBrowseOption?> _pickCatalogOption(String key, String title) async {
    final catalogs = await _browseCatalogs;
    if (!mounted) return null;
    final options = parseBrowseOptions(catalogs[key]);
    return showModalBottomSheet<JobBrowseOption>(
      context: context,
      isScrollControlled: true,
      builder: (context) => BrowseCatalogChoiceSheet(
        title: title,
        allLabel: key == 'industries' ? 'Tất cả lĩnh vực' : 'Tất cả hình thức',
        options: options,
        selectedKey: key == 'industries' ? _industry : _workMode,
      ),
    );
  }

  Future<void> _chooseIndustry() async {
    try {
      final selected = await _pickCatalogOption('industries', 'Chọn lĩnh vực');
      if (selected == null || !mounted) return;
      setState(() {
        _industry = selected.key.isEmpty ? null : selected.key;
        _industryLabel = selected.key.isEmpty ? null : selected.label;
        _page = _load();
      });
    } catch (_) {
      _showFilterError();
    }
  }

  Future<void> _chooseWorkMode() async {
    try {
      final selected = await _pickCatalogOption(
        'workModes',
        'Hình thức làm việc',
      );
      if (selected == null || !mounted) return;
      setState(() {
        _workMode = selected.key.isEmpty ? null : selected.key;
        _workModeLabel = selected.key.isEmpty ? null : selected.label;
        _page = _load();
      });
    } catch (_) {
      _showFilterError();
    }
  }

  Future<void> _chooseLocation() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _LocationPickerSheet(initialLocation: _location ?? ''),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _location = selected.isEmpty ? null : selected;
      _page = _load();
    });
  }

  void _selectJobType(String? value) {
    setState(() {
      _jobType = value;
      _page = _load();
    });
  }

  void _showFilterError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Không thể tải danh mục bộ lọc.')),
    );
  }

  Future<void> _chooseAdvancedFilters() async {
    final result = await showModalBottomSheet<({int? salaryMin, String sort})>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _AdvancedFilterSheet(
        initialSalaryMin: _salaryMin,
        initialSort: _sort,
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _salaryMin = result.salaryMin;
      _sort = result.sort;
      _page = _load();
    });
  }

  Future<void> _openJobAlertsSheet() async {
    final token = await _token();
    if (!mounted) return;
    if (token == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng đăng nhập để dùng Job Alerts.')),
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _JobAlertsSheet(
        token: token,
        repository: ref.read(jobsRepositoryProvider),
        currentKeyword: _searchController.text.trim(),
        currentIndustry: _industry,
        currentIndustryLabel: _industryLabel,
        currentLocation: _location,
        currentWorkMode: _workMode,
        currentWorkModeLabel: _workModeLabel,
        currentJobType: _jobType,
        currentSalaryMin: _salaryMin,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isGuest = ref.watch(authSessionProvider).asData?.value == null;
    final colors = context.appColors;
    final actions = <Widget>[
      if (isGuest)
        IconButton(
          tooltip: 'Đăng nhập',
          onPressed: () => context.go('/login'),
          icon: Icon(Icons.login_rounded, color: colors.heroText),
        ),
      if (!isGuest) NotificationBellButton(color: colors.heroText),
      if (!isGuest)
        PopupMenuButton<_CandidateJobsAction>(
          tooltip: 'Các mục khác',
          iconColor: colors.heroText,
          onSelected: (action) async {
            final route = switch (action) {
              _CandidateJobsAction.profile => '/candidate/profile',
              _CandidateJobsAction.applications => '/candidate/applications',
              _CandidateJobsAction.interviews => '/candidate/interviews',
              _CandidateJobsAction.conversations => '/conversations',
              _CandidateJobsAction.notifications => '/notifications',
              _CandidateJobsAction.reports => '/candidate/jobs/reports',
              _CandidateJobsAction.refresh => null,
              _CandidateJobsAction.signOut => null,
            };
            if (action == _CandidateJobsAction.refresh) {
              _reload();
            } else if (action == _CandidateJobsAction.signOut) {
              await ref.read(authGatewayProvider)?.signOut();
              ref.invalidate(authSessionProvider);
            } else {
              context.push(route!);
            }
          },
          itemBuilder: (context) => const [
            PopupMenuItem(
              value: _CandidateJobsAction.profile,
              child: Text('Hồ sơ ứng viên'),
            ),
            PopupMenuItem(
              value: _CandidateJobsAction.applications,
              child: Text('Đơn ứng tuyển của tôi'),
            ),
            PopupMenuItem(
              value: _CandidateJobsAction.interviews,
              child: Text('Phỏng vấn của tôi'),
            ),
            PopupMenuItem(
              value: _CandidateJobsAction.conversations,
              child: Text('Tin nhắn'),
            ),
            PopupMenuItem(
              value: _CandidateJobsAction.notifications,
              child: Text('Thông báo'),
            ),
            PopupMenuItem(
              value: _CandidateJobsAction.reports,
              child: Text('Báo cáo của tôi'),
            ),
            PopupMenuItem(
              value: _CandidateJobsAction.refresh,
              child: Text('Tải lại danh sách'),
            ),
            PopupMenuDivider(),
            PopupMenuItem(
              value: _CandidateJobsAction.signOut,
              child: Text('Đăng xuất'),
            ),
          ],
        ),
    ];
    final isSaved = _tab == _JobTab.saved;

    return Scaffold(
      body: SafeArea(
        top: false,
        child: FutureBuilder<JobPageModel>(
          future: _page,
          initialData: _cachedPages[_tab],
          builder: (context, snapshot) {
            final jobs = snapshot.data?.items ?? const <JobCardModel>[];
            return RefreshIndicator(
              onRefresh: _refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: JobBrowseHeader(
                      title: isSaved ? 'Việc làm đã lưu' : 'InternGo',
                      subtitle: isSaved
                          ? 'Những cơ hội bạn muốn xem lại'
                          : 'Khám phá cơ hội thực tập phù hợp',
                      actions: actions,
                      showSearch: _tab == _JobTab.discover,
                      showFilters: _tab == _JobTab.discover,
                      searchController: _searchController,
                      onSearch: (_) => _reload(),
                      industryLabel: _industryLabel ?? 'Chọn lĩnh vực',
                      locationLabel: _location ?? 'Chọn địa điểm',
                      onIndustryTap: _chooseIndustry,
                      onLocationTap: _chooseLocation,
                    ),
                  ),
                  if (_tab == _JobTab.discover)
                    const SliverToBoxAdapter(
                      child: JobPromoCarousel(),
                    ),
                  if (_tab != _JobTab.saved && !isGuest)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                        child: SegmentedButton<_JobTab>(
                          segments: const [
                            ButtonSegment(
                              value: _JobTab.discover,
                              label: Text('Khám phá'),
                              icon: Icon(Icons.search_rounded),
                            ),
                            ButtonSegment(
                              value: _JobTab.recommended,
                              label: Text('Gợi ý'),
                              icon: Icon(Icons.auto_awesome_outlined),
                            ),
                          ],
                          selected: {_tab},
                          onSelectionChanged: (selection) =>
                              _changeTab(selection.first),
                          showSelectedIcon: false,
                        ),
                      ),
                    ),
                  if (_tab == _JobTab.discover)
                    SliverToBoxAdapter(
                      child: JobTypeFilterChips(
                        catalogs: _browseCatalogs,
                        selectedKey: _jobType,
                        onSelected: _selectJobType,
                        workModeLabel: _workModeLabel ?? 'Hình thức',
                        onWorkMode: _chooseWorkMode,
                      ),
                    ),
                  SliverToBoxAdapter(
                    child: BrowseResultsHeading(
                      title: switch (_tab) {
                        _JobTab.discover => 'Việc làm dành cho bạn',
                        _JobTab.recommended => 'Gợi ý phù hợp',
                        _JobTab.saved => 'Danh sách đã lưu',
                      },
                      resultCount: snapshot.data?.total,
                      trailing: _tab == _JobTab.discover
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Lương & Sắp xếp',
                                  onPressed: _chooseAdvancedFilters,
                                  icon: Icon(
                                    Icons.filter_list_rounded,
                                    color:
                                        (_salaryMin != null ||
                                            _sort != 'newest')
                                        ? context.appColors.primary
                                        : context.appColors.textSecondary,
                                  ),
                                ),
                                if (!isGuest)
                                  IconButton(
                                    tooltip: 'Thông báo việc làm',
                                    onPressed: _openJobAlertsSheet,
                                    icon: Icon(
                                      Icons.notifications_active_outlined,
                                      color: context.appColors.primary,
                                    ),
                                  ),
                              ],
                            )
                          : null,
                    ),
                  ),
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData)
                    const SliverToBoxAdapter(child: JobListSkeleton())
                  else if (snapshot.hasError && !snapshot.hasData)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _LoadError(
                        message: _errorMessage(snapshot.error),
                        onRetry: _reload,
                      ),
                    )
                  else if (jobs.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _EmptyJobs(tab: _tab, onRefresh: _reload),
                    )
                  else ...[
                    if (snapshot.connectionState == ConnectionState.waiting)
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16),
                          child: AppRefreshBar(height: 3),
                        ),
                      ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      sliver: SliverList.separated(
                        itemCount: jobs.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) => StaggeredItem(
                          index: index,
                          child: _JobCard(
                            job: jobs[index],
                            onTap: () async {
                              await context.push(
                                '/candidate/jobs/${jobs[index].id}',
                                extra: _tab == _JobTab.saved,
                              );
                              if (mounted && _tab == _JobTab.saved) {
                                _reload();
                              }
                            },
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SliverToBoxAdapter(child: SizedBox(height: 14)),
                ],
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: InternGoNavigationBar(
        role: UserRole.candidate,
        selectedIndex: _tab == _JobTab.saved ? 1 : 0,
        isGuest: isGuest,
      ),
    );
  }
}

class _LocationPickerSheet extends StatefulWidget {
  const _LocationPickerSheet({required this.initialLocation});

  final String initialLocation;

  @override
  State<_LocationPickerSheet> createState() => _LocationPickerSheetState();
}

class _LocationPickerSheetState extends State<_LocationPickerSheet> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialLocation);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit(String location) {
    Navigator.of(context).pop(location.trim());
  }

  @override
  Widget build(BuildContext context) => AnimatedPadding(
    duration: const Duration(milliseconds: 180),
    curve: Curves.easeOut,
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Chọn địa điểm',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.done,
                onSubmitted: _submit,
                decoration: const InputDecoration(
                  hintText: 'Nhập tỉnh/thành phố',
                  prefixIcon: Icon(Icons.location_on_outlined),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => _submit(_controller.text),
                child: const Text('Áp dụng địa điểm'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(''),
                child: const Text('Không giới hạn địa điểm'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class CandidateJobDetailScreen extends ConsumerStatefulWidget {
  const CandidateJobDetailScreen({
    required this.jobId,
    this.wasSaved = false,
    super.key,
  });

  final String jobId;
  final bool wasSaved;

  @override
  ConsumerState<CandidateJobDetailScreen> createState() =>
      _CandidateJobDetailScreenState();
}

class _CandidateJobDetailScreenState
    extends ConsumerState<CandidateJobDetailScreen> {
  late Future<JobCardModel> _job;
  late bool _saved;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _saved = widget.wasSaved;
    _job = _load();
  }

  Future<JobCardModel> _load() async {
    final account = ref.read(authSessionProvider).asData?.value;
    final token = account == null
        ? null
        : await (await ref.read(firebaseUserProvider.future))?.getIdToken();
    final job = await ref
        .read(jobsRepositoryProvider)
        .detail(
          token: token == null || token.isEmpty ? null : token,
          jobId: widget.jobId,
        );
    final resolvedSaved = job.isSaved ?? widget.wasSaved;
    if (mounted && _saved != resolvedSaved) {
      setState(() => _saved = resolvedSaved);
    }
    return job;
  }

  Future<void> _toggleSave() async {
    setState(() => _saving = true);
    try {
      final user = await ref.read(firebaseUserProvider.future);
      final token = await user?.getIdToken();
      if (token == null || token.isEmpty) {
        throw const ApiFailure(
          code: 'AUTHENTICATION_REQUIRED',
          statusCode: 401,
        );
      }
      final repository = ref.read(jobsRepositoryProvider);
      if (_saved) {
        await repository.unsave(token: token, jobId: widget.jobId);
      } else {
        await repository.save(token: token, jobId: widget.jobId);
      }
      if (!mounted) return;
      setState(() => _saved = !_saved);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_saved ? 'Đã lưu công việc.' : 'Đã bỏ lưu công việc.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_errorMessage(error))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isGuest = ref.watch(authSessionProvider).asData?.value == null;
    final canSignIn = ref.watch(firebaseClientConfiguredProvider);
    final colors = context.appColors;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: colors.heroGradientStart,
        foregroundColor: colors.heroText,
        iconTheme: IconThemeData(color: colors.heroText),
        titleTextStyle: Theme.of(context).textTheme.titleLarge?.copyWith(
          color: colors.heroText,
        ),
        title: const Text('Chi tiết công việc'),
        actions: [
          if (isGuest && canSignIn)
            TextButton.icon(
              onPressed: () => context.go('/login'),
              icon: const Icon(Icons.login_rounded),
              label: const Text('Đăng nhập'),
              style: TextButton.styleFrom(foregroundColor: colors.heroText),
            ),
        ],
      ),
      body: FutureBuilder<JobCardModel>(
        future: _job,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const DetailPageSkeleton();
          }
          if (snapshot.hasError || snapshot.data == null) {
            return _LoadError(
              message: _errorMessage(snapshot.error),
              onRetry: () => setState(() {
                _job = _load();
              }),
            );
          }
          final job = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              _JobDetailHero(job: job),
              const SizedBox(height: 14),
              _JobFactCard(
                location: job.location,
                deadline: _date(job.applicationDeadline),
              ),
              const SizedBox(height: 14),
              _DetailSection(title: 'Mô tả công việc', body: job.description),
              _DetailSection(title: 'Yêu cầu', body: job.requirements),
              if (job.skills.isNotEmpty)
                _DetailSection(title: 'Kỹ năng', body: job.skills.join(' · ')),
              if (job.matchReasons.isNotEmpty)
                _DetailSection(
                  title: 'Vì sao phù hợp',
                  body: job.matchReasons.join('\n'),
                ),
              if (!isGuest) ...[
                const SizedBox(height: 4),
                OutlinedButton.icon(
                  onPressed: () =>
                      context.push('/candidate/jobs/${widget.jobId}/chat'),
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: const Text('Nhắn tin nhà tuyển dụng'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _saving ? null : _toggleSave,
                  icon: Icon(
                    _saved
                        ? Icons.bookmark_remove_outlined
                        : Icons.bookmark_add_outlined,
                  ),
                  label: Text(
                    _saving
                        ? 'Đang lưu…'
                        : _saved
                        ? 'Bỏ lưu công việc'
                        : 'Lưu công việc',
                  ),
                ),
                const SizedBox(height: 2),
                TextButton.icon(
                  onPressed: () =>
                      context.push('/candidate/jobs/${widget.jobId}/report'),
                  icon: const Icon(Icons.flag_outlined),
                  label: const Text('Báo cáo tin tuyển dụng'),
                ),
              ],
            ],
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: colors.surfaceCard,
            border: Border(top: BorderSide(color: colors.borderSubtle)),
          ),
          child: FutureBuilder<JobCardModel>(
            future: _job,
            builder: (context, snapshot) => FilledButton.icon(
              onPressed: snapshot.hasData
                  ? () => context.push('/candidate/jobs/${widget.jobId}/apply')
                  : null,
              icon: const Icon(Icons.send_rounded),
              label: Text(
                isGuest ? 'Đăng nhập để ứng tuyển' : 'Ứng tuyển ngay',
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _JobDetailHero extends StatelessWidget {
  const _JobDetailHero({required this.job});

  final JobCardModel job;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return FadeSlideIn(
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              colors.heroGradientEnd,
              colors.heroGradientStart,
              colors.primary,
            ],
            stops: const [0.0, 0.58, 1.0],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.16),
          ),
          boxShadow: [
            BoxShadow(
              color: colors.heroGradientStart.withValues(alpha: 0.28),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -36,
              top: -36,
              child: Container(
                width: 148,
                height: 148,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.18),
                      Colors.white.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        alignment: Alignment.center,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: colors.heroChipBg,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(color: colors.heroChipBorder),
                        ),
                        child: AuthenticatedImage(
                          fileId: job.companyLogoFileId,
                          allowPublicFallback: true,
                          width: 46,
                          height: 46,
                          borderRadius: BorderRadius.circular(14),
                          fallbackBuilder: (_) => Text(
                            job.displayCompanyName.isEmpty
                                ? 'I'
                                : job.displayCompanyName[0].toUpperCase(),
                            style: TextStyle(
                              color: colors.heroText,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                job.displayCompanyName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(color: colors.heroText),
                              ),
                            ),
                            if (job.isCompanyVerified) ...[
                              const SizedBox(width: 6),
                              Tooltip(
                                message: 'Nhà tuyển dụng đã xác thực',
                                child: Icon(
                                  Icons.verified_rounded,
                                  size: 18,
                                  color: colors.heroText,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    job.displayTitle,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: colors.heroText,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _HeroBadge(label: _catalogLabel(job.jobTypeKey)),
                      _HeroBadge(label: _catalogLabel(job.workModeKey)),
                      if (job.viewCount > 0)
                        _HeroBadge(label: '${job.viewCount} lượt xem'),
                    ]
                        .where((badge) => badge.label.isNotEmpty)
                        .toList(growable: false),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.payments_outlined,
                          color: colors.heroText,
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                job.salaryLabel,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(
                                      color: colors.heroText,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                              if (job.salaryPeriodKey != null)
                                Text(
                                  _catalogLabel(job.salaryPeriodKey),
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: const Color(0xFFDCEBFF),
                                      ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroBadge extends StatelessWidget {
  const _HeroBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.heroChipBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.heroChipBorder),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: colors.heroText,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _JobFactCard extends StatelessWidget {
  const _JobFactCard({required this.location, required this.deadline});

  final String? location;
  final String deadline;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _FactRow(
            icon: Icons.location_on_outlined,
            label: 'Địa điểm',
            value: location?.isNotEmpty == true ? location! : 'Linh hoạt',
          ),
          const Divider(height: 22),
          _FactRow(
            icon: Icons.event_available_outlined,
            label: 'Hạn ứng tuyển',
            value: deadline,
          ),
        ],
      ),
    ),
  );
}

class _FactRow extends StatelessWidget {
  const _FactRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: colors.primarySurface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 19, color: colors.primary),
        ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            Text(value, style: Theme.of(context).textTheme.labelLarge),
          ],
        ),
      ),
    ],
    );
  }
}

String _catalogLabel(String? key) {
  if (key == null || key.isEmpty) return '';
  return switch (key) {
    'INTERNSHIP' => 'Thực tập',
    'PART_TIME' => 'Bán thời gian',
    'FULL_TIME' => 'Toàn thời gian',
    'CONTRACT' => 'Hợp đồng',
    'REMOTE' => 'Làm việc từ xa',
    'HYBRID' => 'Kết hợp',
    'ONSITE' => 'Tại văn phòng',
    'HOUR' || 'HOURLY' => 'Theo giờ',
    'DAY' || 'DAILY' => 'Theo ngày',
    'MONTH' || 'MONTHLY' => 'Theo tháng',
    _ =>
      key
          .split('_')
          .map(
            (part) => part.isEmpty
                ? part
                : '${part[0]}${part.substring(1).toLowerCase()}',
          )
          .join(' '),
  };
}

class _JobCard extends StatelessWidget {
  const _JobCard({required this.job, required this.onTap});

  final JobCardModel job;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return PressableScale(
      onTap: onTap,
      child: Card(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: colors.primarySurface,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: AuthenticatedImage(
                        fileId: job.companyLogoFileId,
                        allowPublicFallback: true,
                        width: 46,
                        height: 46,
                        borderRadius: BorderRadius.circular(15),
                        fallbackBuilder: (_) => Icon(
                          Icons.business_outlined,
                          color: colors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              job.displayCompanyName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(color: colors.primary),
                            ),
                          ),
                          if (job.isCompanyVerified) ...[
                            const SizedBox(width: 5),
                            Tooltip(
                              message: 'Đã xác thực',
                              child: Icon(
                                Icons.verified_rounded,
                                size: 16,
                                color: colors.primary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      color: colors.textSecondary,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  job.displayTitle,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    _JobMetadata(
                      icon: Icons.location_on_outlined,
                      label: job.location ?? 'Địa điểm linh hoạt',
                    ),
                    _JobMetadata(
                      icon: Icons.payments_outlined,
                      label: job.salaryLabel,
                    ),
                  ],
                ),
                if (job.skills.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: job.skills
                        .take(4)
                        .map((skill) => Chip(label: Text(skill)))
                        .toList(growable: false),
                  ),
                ],
                if (job.matchReasons.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: colors.successSurface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.check_circle_outline,
                          size: 17,
                          color: colors.success,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            job.matchReasons.first,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.success,
                            ),
                          ),
                        ),
                      ],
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

class _JobMetadata extends StatelessWidget {
  const _JobMetadata({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: colors.textSecondary),
      const SizedBox(width: 5),
      Flexible(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
    ],
    );
  }
}

class _DetailSection extends StatelessWidget {
  const _DetailSection({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(body, style: Theme.of(context).textTheme.bodyMedium),
      ],
    ),
  );
}

class _EmptyJobs extends StatelessWidget {
  const _EmptyJobs({required this.tab, required this.onRefresh});

  final _JobTab tab;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final message = switch (tab) {
      _JobTab.discover => 'Chưa có công việc phù hợp với tìm kiếm này.',
      _JobTab.recommended =>
        'Hoàn thiện kỹ năng và thông tin mong muốn để nhận gợi ý phù hợp.',
      _JobTab.saved => 'Các công việc bạn lưu sẽ xuất hiện ở đây.',
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.work_outline,
              size: 44,
              color: context.appColors.textSecondary,
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh),
              label: const Text('Tải lại'),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.cloud_off_outlined,
            size: 44,
            color: context.appColors.warning,
          ),
          const SizedBox(height: 16),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Thử lại'),
          ),
        ],
      ),
    ),
  );
}

String _errorMessage(Object? error) => error is ApiFailure
    ? error.message
    : 'Không thể tải dữ liệu. Vui lòng thử lại.';

String _date(DateTime value) {
  final date = value.toLocal();
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

class _AdvancedFilterSheet extends StatefulWidget {
  const _AdvancedFilterSheet({
    required this.initialSalaryMin,
    required this.initialSort,
  });

  final int? initialSalaryMin;
  final String initialSort;

  @override
  State<_AdvancedFilterSheet> createState() => _AdvancedFilterSheetState();
}

class _AdvancedFilterSheetState extends State<_AdvancedFilterSheet> {
  int? _salaryMin;
  late String _sort;

  @override
  void initState() {
    super.initState();
    _salaryMin = widget.initialSalaryMin;
    _sort = widget.initialSort;
  }

  @override
  Widget build(BuildContext context) {
    final salaryOptions = <(String, int?)>[
      ('Tất cả', null),
      ('Từ 3 triệu', 3000000),
      ('Từ 5 triệu', 5000000),
      ('Từ 8 triệu', 8000000),
      ('Từ 12 triệu', 12000000),
    ];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Bộ lọc nâng cao',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            Text(
              'Mức lương tối thiểu',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (label, value) in salaryOptions)
                  ChoiceChip(
                    label: Text(label),
                    selected: _salaryMin == value,
                    onSelected: (_) => setState(() => _salaryMin = value),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Sắp xếp', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'newest', label: Text('Mới nhất')),
                ButtonSegment(
                  value: 'salary_desc',
                  label: Text('Lương cao nhất'),
                ),
              ],
              selected: {_sort},
              onSelectionChanged: (v) => setState(() => _sort = v.first),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                TextButton(
                  onPressed: () =>
                      Navigator.of(context).pop((salaryMin: null, sort: 'newest')),
                  child: const Text('Đặt lại'),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: () => Navigator.of(
                    context,
                  ).pop((salaryMin: _salaryMin, sort: _sort)),
                  child: const Text('Áp dụng'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _JobAlertsSheet extends StatefulWidget {
  const _JobAlertsSheet({
    required this.token,
    required this.repository,
    required this.currentKeyword,
    required this.currentIndustry,
    required this.currentIndustryLabel,
    required this.currentLocation,
    required this.currentWorkMode,
    required this.currentWorkModeLabel,
    required this.currentJobType,
    required this.currentSalaryMin,
  });

  final String token;
  final JobsRepository repository;
  final String currentKeyword;
  final String? currentIndustry;
  final String? currentIndustryLabel;
  final String? currentLocation;
  final String? currentWorkMode;
  final String? currentWorkModeLabel;
  final String? currentJobType;
  final int? currentSalaryMin;

  @override
  State<_JobAlertsSheet> createState() => _JobAlertsSheetState();
}

class _JobAlertsSheetState extends State<_JobAlertsSheet> {
  late Future<List<Map<String, dynamic>>> _alerts;
  bool _saving = false;
  String? _savedAlertId;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _alerts = widget.repository.jobAlerts(token: widget.token);
  }

  void _reload() {
    setState(() {
      _alerts = widget.repository.jobAlerts(token: widget.token);
    });
  }

  Future<void> _saveCurrent() async {
    if (_saving || _savedAlertId != null) return;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      final alert = await widget.repository.createJobAlert(
        token: widget.token,
        keyword: widget.currentKeyword,
        industryKey: widget.currentIndustry,
        location: widget.currentLocation,
        workModeKey: widget.currentWorkMode,
        jobTypeKey: widget.currentJobType,
        salaryMin: widget.currentSalaryMin,
      );
      if (!mounted) return;
      setState(() {
        _savedAlertId = alert['id'] as String;
        _alerts = widget.repository.jobAlerts(token: widget.token);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _saveError = error is ApiFailure
          ? 'Không thể lưu thông báo. ${error.message}'
          : 'Không thể lưu thông báo việc làm. Vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteAlert(String id) async {
    try {
      await widget.repository.deleteJobAlert(token: widget.token, alertId: id);
      if (!mounted) return;
      if (_savedAlertId == id) _savedAlertId = null;
      _reload();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể xóa thông báo việc làm.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final criteria = [
      if (widget.currentKeyword.isNotEmpty) 'Từ khóa: ${widget.currentKeyword}',
      ?widget.currentIndustryLabel,
      ?widget.currentLocation,
      if (widget.currentJobType case final jobType?) _catalogLabel(jobType),
      ?widget.currentWorkModeLabel,
      if (widget.currentSalaryMin case final salary?) 'Lương từ $salary đ',
    ];
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Thông báo việc làm (Job Alerts)',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              'Nhận thông báo khi có việc làm mới khớp bộ lọc của bạn.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Text(
              criteria.isEmpty ? 'Tất cả việc làm mới' : criteria.join(' • '),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _saving || _savedAlertId != null ? null : _saveCurrent,
              child: _saving
                  ? ButtonLoadingDots(color: colors.heroText)
                  : Text(_savedAlertId == null ? 'Lưu thông báo' : 'Đã lưu'),
            ),
            if (_saveError != null || _savedAlertId != null) ...[
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Text(
                  _saveError ?? 'Đã lưu thông báo việc làm.',
                  style: TextStyle(
                    color: _saveError == null
                        ? colors.success
                        : Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Flexible(
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _alerts,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: AppShimmer(child: SkeletonBox(height: 56)),
                    );
                  }
                  if (snapshot.hasError) {
                    return TextButton(
                      onPressed: _reload,
                      child: const Text('Không tải được danh sách. Thử lại'),
                    );
                  }
                  final items = snapshot.data ?? const [];
                  if (items.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        'Chưa có thông báo nào được lưu.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      final id = item['id'] as String? ?? '';
                      final kw = item['keyword'] as String?;
                      final industry = item['industryKey'] as String?;
                      final location = item['location'] as String?;
                      final jobType = item['jobTypeKey'] as String?;
                      final workMode = item['workModeKey'] as String?;
                      final salary = item['salaryMin'] as num?;
                      final summary = [
                        if (kw != null && kw.isNotEmpty) kw,
                        if (industry != null)
                          industry == widget.currentIndustry
                              ? widget.currentIndustryLabel ?? _catalogLabel(industry)
                              : _catalogLabel(industry),
                        if (location != null && location.isNotEmpty) location,
                        if (jobType != null) _catalogLabel(jobType),
                        if (workMode != null) _catalogLabel(workMode),
                        if (salary != null) 'Lương từ ${salary.toInt()} đ',
                      ];
                      return ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: colors.borderSubtle),
                        ),
                        leading: Icon(
                          Icons.notifications_active_outlined,
                          color: colors.primary,
                        ),
                        title: Text(summary.isEmpty
                            ? 'Thông báo việc làm mới'
                            : summary.join(' • ')),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: id.isEmpty ? null : () => _deleteAlert(id),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
