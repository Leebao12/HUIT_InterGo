import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/app_motion.dart';
import '../../core/widgets/app_skeletons.dart';
import '../../core/widgets/authenticated_image.dart';
import '../auth/auth_providers.dart';
import '../company/company_providers.dart';
import 'jobs_providers.dart';

class RecruiterTalentScreen extends ConsumerStatefulWidget {
  const RecruiterTalentScreen({super.key});

  @override
  ConsumerState<RecruiterTalentScreen> createState() =>
      _RecruiterTalentScreenState();
}

class _RecruiterTalentScreenState extends ConsumerState<RecruiterTalentScreen> {
  final _searchController = TextEditingController();
  bool _matchSelectedJobOnly = true;
  late Future<List<Map<String, dynamic>>> _candidates;
  List<Map<String, dynamic>> _myJobs = const [];
  String? _selectedJobId;

  @override
  void initState() {
    super.initState();
    _candidates = _load();
    _loadMyJobs();
  }

  @override
  void dispose() {
    _searchController.dispose();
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

  Future<List<Map<String, dynamic>>> _load() async {
    final token = await _token();
    return ref.read(jobsRepositoryProvider).searchCandidates(
      token: token,
      keyword: _searchController.text,
    );
  }

  Future<void> _loadMyJobs() async {
    try {
      final token = await _token();
      final companies = await ref
          .read(companyRepositoryProvider)
          .mine(token: token);
      final activeJobs = <Map<String, dynamic>>[];
      for (final company in companies) {
        final companyId = company['id'] as String?;
        if (companyId == null) continue;
        final page = await ref
            .read(jobsRepositoryProvider)
            .companyJobs(token: token, companyId: companyId);
        activeJobs.addAll(page.items.where((j) => j['status'] == 'ACTIVE'));
      }
      if (!mounted) return;
      setState(() {
        _myJobs = activeJobs;
        if (_selectedJobId != null &&
            !activeJobs.any((j) => j['id'] == _selectedJobId)) {
          _selectedJobId = null;
        }
      });
    } catch (_) {
      // Ignore; handled when inviting if empty.
    }
  }

  void _reload() {
    setState(() {
      _candidates = _load();
    });
  }

  Future<void> _invite(Map<String, dynamic> candidate) async {
    if (_myJobs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bạn cần có ít nhất 1 tin đang tuyển để mời ứng viên.'),
        ),
      );
      return;
    }
    final candidateId = candidate['userId'] as String? ?? '';
    if (candidateId.isEmpty) return;

    String selectedJobId =
        (_selectedJobId != null &&
            _myJobs.any((j) => j['id'] == _selectedJobId))
        ? _selectedJobId!
        : _myJobs.first['id'] as String;
    final messageController = TextEditingController(
      text:
          'Chào bạn, hồ sơ của bạn rất phù hợp với vị trí tại công ty chúng tôi. Mời bạn ứng tuyển nhé!',
    );

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => SafeArea(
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
                  'Mời ${candidate['fullName'] ?? 'ứng viên'} ứng tuyển',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedJobId,
                  decoration: const InputDecoration(
                    labelText: 'Chọn tin tuyển dụng',
                  ),
                  items: _myJobs
                      .map(
                        (j) => DropdownMenuItem(
                          value: j['id'] as String,
                          child: Text(
                            j['title'] as String? ?? 'Tin tuyển dụng',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setModalState(() => selectedJobId = value);
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: messageController,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Lời nhắn mời'),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).pop(true),
                  icon: const Icon(Icons.send_outlined),
                  label: const Text('Gửi lời mời'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (confirmed != true || !mounted) {
      messageController.dispose();
      return;
    }

    try {
      final token = await _token();
      await ref.read(jobsRepositoryProvider).inviteCandidate(
        token: token,
        candidateUserId: candidateId,
        jobId: selectedJobId,
        message: messageController.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã gửi lời mời ứng tuyển tới ứng viên.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ApiFailure ? error.message : 'Không thể gửi lời mời.',
          ),
        ),
      );
    } finally {
      messageController.dispose();
    }
  }

  Map<String, dynamic>? get _selectedJob {
    if (_selectedJobId == null) return null;
    for (final job in _myJobs) {
      if (job['id'] == _selectedJobId) return job;
    }
    return null;
  }

  _CandidateMatch _matchFor(
    Map<String, dynamic> candidate,
    Map<String, dynamic>? job,
  ) {
    if (job == null) return const _CandidateMatch(score: 0, reasons: []);
    final jobSkills = (job['skills'] as List? ?? const [])
        .whereType<Map>()
        .map((s) => (s['id'] as String? ?? '').trim())
        .where((id) => id.isNotEmpty)
        .toSet();
    final candidateSkills = (candidate['skills'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    final matchedSkillNames = <String>[];
    for (final skill in candidateSkills) {
      final id = (skill['id'] as String? ?? '').trim();
      final name = (skill['name'] as String? ?? '').trim();
      if (id.isNotEmpty && jobSkills.contains(id)) {
        matchedSkillNames.add(name.isNotEmpty ? name : id);
      }
    }
    var score = matchedSkillNames.length * 3;
    final reasons = <String>[];
    if (matchedSkillNames.isNotEmpty) {
      reasons.add(
        'Khớp ${matchedSkillNames.length} kỹ năng (${matchedSkillNames.take(3).join(', ')})',
      );
    }
    final jobLocation = (job['location'] as String? ?? '').trim().toLowerCase();
    final candLocation =
        (candidate['desiredLocation'] as String? ?? '').trim().toLowerCase();
    if (jobLocation.isNotEmpty &&
        candLocation.isNotEmpty &&
        (jobLocation.contains(candLocation) ||
            candLocation.contains(jobLocation))) {
      score += 2;
      reasons.add('Khớp địa điểm');
    }
    final jobType = (job['jobTypeKey'] as String? ?? '').trim();
    final candJobType = (candidate['desiredJobTypeKey'] as String? ?? '').trim();
    if (jobType.isNotEmpty && jobType == candJobType) {
      score += 1;
      reasons.add('Khớp loại công việc');
    }
    final jobIndustry =
        ((job['company'] as Map?)?['industry'] as String? ?? '').trim();
    final candIndustry =
        (candidate['desiredIndustryKey'] as String? ?? '').trim();
    if (jobIndustry.isNotEmpty && jobIndustry == candIndustry) {
      score += 1;
      reasons.add('Khớp ngành nghề');
    }
    return _CandidateMatch(score: score, reasons: reasons);
  }

  Future<void> _showCandidateCvSheet(
    Map<String, dynamic> candidate,
    Map<String, dynamic>? selectedJob,
  ) async {
    final skills = (candidate['skills'] as List? ?? const [])
        .whereType<Map>()
        .map((s) => s['name'] as String? ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
    final match = _matchFor(candidate, selectedJob);
    final intro = (candidate['introduction'] as String? ?? '').trim();
    final location = (candidate['desiredLocation'] as String? ?? '').trim();
    final industry = (candidate['desiredIndustryKey'] as String? ?? '').trim();
    final education =
        (candidate['desiredEducationKey'] as String? ?? '').trim();
    final jobType = (candidate['desiredJobTypeKey'] as String? ?? '').trim();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        builder: (context, scrollController) => SafeArea(
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    child: ClipOval(
                      child: AuthenticatedImage(
                        fileId: candidate['avatarFileId'] as String?,
                        width: 48,
                        height: 48,
                        fallbackBuilder: (_) =>
                            const Icon(Icons.person_outline),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          candidate['fullName'] as String? ?? 'Ứng viên',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        if (location.isNotEmpty)
                          Text(
                            'Địa điểm mong muốn: $location',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              if (selectedJob != null && match.reasons.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.appColors.successSurface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Phù hợp với "${selectedJob['title']}": ${match.reasons.join(' • ')}',
                    style: TextStyle(
                      color: context.appColors.success,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Text(
                'Giới thiệu bản thân',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                intro.isNotEmpty
                    ? intro
                    : 'Ứng viên chưa cập nhật phần giới thiệu.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              Text(
                'Thông tin mong muốn',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              if (industry.isNotEmpty) Text('• Ngành nghề: $industry'),
              if (jobType.isNotEmpty) Text('• Hình thức: $jobType'),
              if (education.isNotEmpty) Text('• Trình độ: $education'),
              if (location.isNotEmpty) Text('• Khu vực: $location'),
              if (industry.isEmpty &&
                  jobType.isEmpty &&
                  education.isEmpty &&
                  location.isEmpty)
                const Text('Chưa cập nhật thông tin mong muốn.'),
              const SizedBox(height: 16),
              Text(
                'Kỹ năng (${skills.length})',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (skills.isEmpty)
                const Text('Chưa cập nhật kỹ năng.')
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: skills.map((s) => Chip(label: Text(s))).toList(),
                ),
              const SizedBox(height: 16),
              Text(
                'Lưu ý: File CV PDF chi tiết sẽ được gửi đính kèm khi ứng viên chấp nhận lời mời và nộp hồ sơ.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  _invite(candidate);
                },
                icon: const Icon(Icons.mail_outline),
                label: const Text('Mời ứng tuyển'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final selectedJob = _selectedJob;
    return Scaffold(
      appBar: AppBar(title: const Text('Tìm kiếm ứng viên')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _reload(),
              decoration: InputDecoration(
                hintText: 'Tìm theo tên, kỹ năng, địa điểm...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: _reload,
                ),
              ),
            ),
          ),
          if (_myJobs.isNotEmpty) ...[
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: const Text('Tất cả ứng viên'),
                      selected: _selectedJobId == null,
                      onSelected: (_) => setState(() => _selectedJobId = null),
                    ),
                  ),
                  ..._myJobs.map((job) {
                    final id = job['id'] as String;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(job['title'] as String? ?? 'Tin tuyển dụng'),
                        selected: _selectedJobId == id,
                        onSelected: (_) => setState(() => _selectedJobId = id),
                      ),
                    );
                  }),
                ],
              ),
            ),
            if (selectedJob != null)
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                title: const Text('Chỉ hiện ứng viên phù hợp công việc đã chọn'),
                value: _matchSelectedJobOnly,
                onChanged: (value) {
                  setState(() => _matchSelectedJobOnly = value);
                },
              ),
          ],
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => _reload(),
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _candidates,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const JobListSkeleton();
                  }
                  if (snapshot.hasError) {
                    return ListView(
                      padding: const EdgeInsets.all(24),
                      children: [
                        Center(
                          child: Text(
                            snapshot.error is ApiFailure
                                ? (snapshot.error! as ApiFailure).message
                                : 'Không thể tải danh sách ứng viên.',
                          ),
                        ),
                      ],
                    );
                  }
                  final rawItems = snapshot.data ?? const [];
                  final entries = rawItems
                      .map(
                        (candidate) => (
                          candidate: candidate,
                          match: _matchFor(candidate, selectedJob),
                        ),
                      )
                      .where(
                        (entry) =>
                            selectedJob == null ||
                            !_matchSelectedJobOnly ||
                            entry.match.score > 0,
                      )
                      .toList();
                  if (selectedJob != null) {
                    entries.sort(
                      (a, b) => b.match.score.compareTo(a.match.score),
                    );
                  }
                  if (entries.isEmpty) {
                    return ListView(
                      padding: const EdgeInsets.all(24),
                      children: [
                        Center(
                          child: Text(
                            selectedJob != null && _matchSelectedJobOnly
                                ? 'Chưa có ứng viên khớp công việc này. Tắt lọc để xem tất cả.'
                                : 'Không tìm thấy ứng viên phù hợp.',
                          ),
                        ),
                      ],
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: entries.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final candidate = entries[index].candidate;
                      final match = entries[index].match;
                      final skills = (candidate['skills'] as List? ?? const [])
                          .whereType<Map>()
                          .map((s) => s['name'] as String? ?? '')
                          .where((s) => s.isNotEmpty)
                          .toList();
                      return StaggeredItem(
                        index: index,
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 20,
                                      child: ClipOval(
                                        child: AuthenticatedImage(
                                          fileId:
                                              candidate['avatarFileId']
                                                  as String?,
                                          width: 40,
                                          height: 40,
                                          fallbackBuilder: (_) => const Icon(
                                            Icons.person_outline,
                                            size: 20,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        candidate['fullName'] as String? ??
                                            'Ứng viên',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleMedium,
                                      ),
                                    ),
                                    if (selectedJob != null && match.score > 0)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: colors.successSurface,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: Text(
                                          'Phù hợp',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: colors.success,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                if (selectedJob != null &&
                                    match.reasons.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    match.reasons.join(' • '),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: colors.success,
                                    ),
                                  ),
                                ],
                                if (candidate['desiredLocation']
                                    case final String loc) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Địa điểm mong muốn: $loc',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ],
                                if (candidate['introduction']
                                    case final String intro) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    intro,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodyMedium,
                                  ),
                                ],
                                if (skills.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: skills
                                        .take(5)
                                        .map((s) => Chip(label: Text(s)))
                                        .toList(),
                                  ),
                                ],
                                const SizedBox(height: 10),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: () => _showCandidateCvSheet(
                                        candidate,
                                        selectedJob,
                                      ),
                                      icon: const Icon(
                                        Icons.description_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Xem CV'),
                                    ),
                                    const SizedBox(width: 8),
                                    FilledButton.tonalIcon(
                                      onPressed: () => _invite(candidate),
                                      icon: const Icon(
                                        Icons.mail_outline,
                                        size: 18,
                                      ),
                                      label: const Text('Mời ứng tuyển'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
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

class _CandidateMatch {
  const _CandidateMatch({required this.score, required this.reasons});

  final int score;
  final List<String> reasons;
}
