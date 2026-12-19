import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/widgets/app_logo.dart';

class JobBrowseOption {
  const JobBrowseOption({required this.key, required this.label});

  final String key;
  final String label;
}

List<JobBrowseOption> parseBrowseOptions(Object? value) => value is List
    ? value
          .whereType<Map>()
          .map((item) {
            final key = item['key'] as String? ?? '';
            return JobBrowseOption(
              key: key,
              label: item['label'] as String? ?? key,
            );
          })
          .where((item) => item.key.isNotEmpty)
          .toList(growable: false)
    : const [];

class JobBrowseHeader extends StatelessWidget {
  const JobBrowseHeader({
    required this.title,
    required this.subtitle,
    required this.actions,
    required this.showSearch,
    required this.showFilters,
    required this.onIndustryTap,
    required this.onLocationTap,
    required this.industryLabel,
    required this.locationLabel,
    this.searchController,
    this.onSearch,
    super.key,
  });

  final String title;
  final String subtitle;
  final List<Widget> actions;
  final bool showSearch;
  final bool showFilters;
  final TextEditingController? searchController;
  final ValueChanged<String>? onSearch;
  final VoidCallback onIndustryTap;
  final VoidCallback onLocationTap;
  final String industryLabel;
  final String locationLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [colors.heroGradientEnd, colors.heroGradientStart],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          MediaQuery.paddingOf(context).top + 10,
          18,
          20,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const AppLogo(size: 40),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: colors.heroText,
                          fontSize: 19,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.heroSubtext,
                        ),
                      ),
                    ],
                  ),
                ),
                ...actions,
              ],
            ),
            if (showSearch) ...[
              const SizedBox(height: 16),
              TextField(
                controller: searchController,
                textInputAction: TextInputAction.search,
                onSubmitted: onSearch,
                decoration: InputDecoration(
                  hintText: 'Tìm vị trí, kỹ năng, công ty…',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: IconButton(
                    tooltip: 'Tìm kiếm',
                    onPressed: () => onSearch?.call(searchController?.text ?? ''),
                    icon: const Icon(Icons.arrow_forward_rounded),
                  ),
                  filled: true,
                  fillColor: colors.surfaceCard,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(17),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(17),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          if (showFilters) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _BrowseFilterPill(
                    icon: Icons.category_outlined,
                    label: industryLabel,
                    onTap: onIndustryTap,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _BrowseFilterPill(
                    icon: Icons.location_on_outlined,
                    label: locationLabel,
                    onTap: onLocationTap,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    ),
    );
  }
}

class _BrowseFilterPill extends StatelessWidget {
  const _BrowseFilterPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Material(
      color: colors.heroChipBg,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Icon(icon, color: colors.heroText, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.heroText,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(
                Icons.expand_more_rounded,
                color: colors.heroText,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class JobPromoCarousel extends StatefulWidget {
  const JobPromoCarousel({super.key});

  @override
  State<JobPromoCarousel> createState() => _JobPromoCarouselState();
}

class _JobPromoCarouselState extends State<JobPromoCarousel> {
  final _controller = PageController(viewportFraction: 0.91);
  int _page = 0;

  static const _slides = [
    (
      asset: 'assets/images/carousel/career-opportunities.jpg',
      semanticLabel:
          'Cơ hội cho sinh viên: Tìm việc phù hợp. Cơ hội tốt bắt đầu từ hôm nay.',
    ),
    (
      asset: 'assets/images/carousel/employer-connection.jpg',
      semanticLabel:
          'Kết nối cơ hội: Gặp nhà tuyển dụng. Tự tin ứng tuyển ngay.',
    ),
    (
      asset: 'assets/images/carousel/career-growth.jpg',
      semanticLabel:
          'Phát triển bản thân: Bắt đầu sự nghiệp. Tích lũy kinh nghiệm mỗi ngày.',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bannerHeight = MediaQuery.sizeOf(context).width * 0.91 / 3 + 22;

    return Column(
      children: [
        SizedBox(
          height: bannerHeight,
          child: PageView.builder(
            controller: _controller,
            itemCount: _slides.length,
            onPageChanged: (page) => setState(() => _page = page),
            itemBuilder: (context, index) {
              final slide = _slides[index];
              return Padding(
                padding: const EdgeInsets.fromLTRB(7, 14, 7, 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Image.asset(
                    slide.asset,
                    fit: BoxFit.cover,
                    semanticLabel: slide.semanticLabel,
                  ),
                ),
              );
            },
          ),
        ),
        Builder(
          builder: (context) {
            final colors = context.appColors;
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var index = 0; index < _slides.length; index++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    margin: const EdgeInsets.symmetric(
                      horizontal: 3,
                      vertical: 2,
                    ),
                    width: _page == index ? 18 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: _page == index
                          ? colors.primary
                          : colors.primary.withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class JobTypeFilterChips extends StatelessWidget {
  const JobTypeFilterChips({
    required this.catalogs,
    required this.selectedKey,
    required this.onSelected,
    required this.workModeLabel,
    required this.onWorkMode,
    super.key,
  });

  final Future<Map<String, dynamic>> catalogs;
  final String? selectedKey;
  final ValueChanged<String?> onSelected;
  final String workModeLabel;
  final VoidCallback onWorkMode;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
    child: Row(
      children: [
        Expanded(
          child: FutureBuilder<Map<String, dynamic>>(
            future: catalogs,
            builder: (context, snapshot) {
              final options = parseBrowseOptions(snapshot.data?['jobTypes']);
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _JobTypeChip(
                      label: 'Tất cả',
                      selected: selectedKey == null,
                      onSelected: () => onSelected(null),
                    ),
                    for (final option in options)
                      _JobTypeChip(
                        label: option.label,
                        selected: selectedKey == option.key,
                        onSelected: () => onSelected(option.key),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 4),
        TextButton.icon(
          onPressed: onWorkMode,
          icon: const Icon(Icons.tune_rounded, size: 18),
          label: Text(
            workModeLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            minimumSize: const Size(48, 42),
          ),
        ),
      ],
    ),
  );
}

class _JobTypeChip extends StatelessWidget {
  const _JobTypeChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onSelected(),
        showCheckmark: false,
        backgroundColor: colors.surfaceCard,
        selectedColor: colors.primary,
        labelStyle: TextStyle(
          color: selected ? Theme.of(context).colorScheme.onPrimary : colors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
        side: BorderSide(
          color: selected ? colors.primary : colors.borderSubtle,
        ),
      ),
    );
  }
}

class BrowseCatalogChoiceSheet extends StatefulWidget {
  const BrowseCatalogChoiceSheet({
    required this.title,
    required this.allLabel,
    required this.options,
    required this.selectedKey,
    super.key,
  });

  final String title;
  final String allLabel;
  final List<JobBrowseOption> options;
  final String? selectedKey;

  @override
  State<BrowseCatalogChoiceSheet> createState() =>
      _BrowseCatalogChoiceSheetState();
}

class _BrowseCatalogChoiceSheetState extends State<BrowseCatalogChoiceSheet> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final options = [
      JobBrowseOption(key: '', label: widget.allLabel),
      ...widget.options,
    ].where((item) => item.label.toLowerCase().contains(_query.toLowerCase()));
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Đóng',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value.trim()),
                decoration: const InputDecoration(
                  hintText: 'Tìm kiếm',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final option in options)
                        ChoiceChip(
                          label: Text(option.label),
                          selected: option.key == widget.selectedKey,
                          showCheckmark: false,
                          onSelected: (_) => Navigator.pop(context, option),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BrowseResultsHeading extends StatelessWidget {
  const BrowseResultsHeading({
    required this.title,
    required this.resultCount,
    this.trailing,
    super.key,
  });

  final String title;
  final int? resultCount;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
    child: Row(
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              if (resultCount != null) ...[
                const SizedBox(height: 2),
                Text(
                  '$resultCount việc làm',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    ),
  );
}
