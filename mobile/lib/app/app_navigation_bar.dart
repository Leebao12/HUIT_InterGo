import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/auth_models.dart';
import 'theme.dart';

class InternGoNavigationBar extends StatelessWidget {
  const InternGoNavigationBar({
    required this.role,
    required this.selectedIndex,
    this.isGuest = false,
    super.key,
  });

  final UserRole role;
  final int selectedIndex;
  final bool isGuest;

  static const _candidateDestinations = <_NavigationDestinationData>[
    _NavigationDestinationData(
      label: 'Khám phá',
      icon: Icons.search_outlined,
      selectedIcon: Icons.search,
      location: '/candidate',
    ),
    _NavigationDestinationData(
      label: 'Đã lưu',
      icon: Icons.bookmark_border,
      selectedIcon: Icons.bookmark,
      location: '/candidate/saved',
    ),
    _NavigationDestinationData(
      label: 'Ứng tuyển',
      icon: Icons.description_outlined,
      selectedIcon: Icons.description,
      location: '/candidate/applications',
    ),
    _NavigationDestinationData(
      label: 'Tin nhắn',
      icon: Icons.chat_bubble_outline,
      selectedIcon: Icons.chat_bubble,
      location: '/conversations',
    ),
    _NavigationDestinationData(
      label: 'Hồ sơ',
      icon: Icons.person_outline,
      selectedIcon: Icons.person,
      location: '/candidate/profile',
    ),
  ];

  static const _guestDestinations = <_NavigationDestinationData>[
    _NavigationDestinationData(
      label: 'Khám phá',
      icon: Icons.search_outlined,
      selectedIcon: Icons.search,
      location: '/candidate',
    ),
    _NavigationDestinationData(
      label: 'Đăng nhập',
      icon: Icons.login_outlined,
      selectedIcon: Icons.login,
      location: '/login',
    ),
  ];

  static const _recruiterDestinations = <_NavigationDestinationData>[
    _NavigationDestinationData(
      label: 'Tổng quan',
      icon: Icons.space_dashboard_outlined,
      selectedIcon: Icons.space_dashboard,
      location: '/recruiter',
    ),
    _NavigationDestinationData(
      label: 'Việc làm',
      icon: Icons.work_outline,
      selectedIcon: Icons.work,
      location: '/recruiter/jobs',
    ),
    _NavigationDestinationData(
      label: 'Ứng viên',
      icon: Icons.people_outline,
      selectedIcon: Icons.people,
      location: '/recruiter/applications',
    ),
    _NavigationDestinationData(
      label: 'Tin nhắn',
      icon: Icons.chat_bubble_outline,
      selectedIcon: Icons.chat_bubble,
      location: '/conversations',
    ),
    _NavigationDestinationData(
      label: 'Công ty',
      icon: Icons.business_outlined,
      selectedIcon: Icons.business,
      location: '/recruiter/company',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final destinations = switch (role) {
      UserRole.candidate =>
        isGuest ? _guestDestinations : _candidateDestinations,
      UserRole.recruiter => _recruiterDestinations,
      UserRole.admin => const <_NavigationDestinationData>[],
    };
    if (destinations.isEmpty) return const SizedBox.shrink();

    final colors = context.appColors;
    final safeIndex = selectedIndex.clamp(0, destinations.length - 1).toInt();
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: SizedBox(
          height: 72,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                height: 72,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: colors.surfaceCard,
                  borderRadius: BorderRadius.circular(36),
                  border: Border.all(color: colors.borderSubtle),
                  boxShadow: [
                    BoxShadow(
                      color: colors.navShadow,
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    for (var index = 0; index < destinations.length; index++)
                      Expanded(
                        child: _NavigationItem(
                          destination: destinations[index],
                          selected: index == safeIndex,
                          onTap: () => context.go(destinations[index].location),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavigationItem extends StatelessWidget {
  const _NavigationItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final _NavigationDestinationData destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(28),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: selected ? colors.primarySurface : Colors.transparent,
              borderRadius: BorderRadius.circular(28),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 7),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedScale(
                    scale: selected ? 1.08 : 1.0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutBack,
                    child: Icon(
                      selected ? destination.selectedIcon : destination.icon,
                      size: 21,
                      color: selected ? colors.primary : colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    destination.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: InternGoTheme.fontFamily,
                      fontSize: 10,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? colors.primary : colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavigationDestinationData {
  const _NavigationDestinationData({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.location,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String location;
}
