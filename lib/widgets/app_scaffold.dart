import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Currently selected bottom tab (0 Companies, 1 Sites, 2 Duty, 3 Profile).
/// Shared so that detail screens can jump back to a tab from the footer.
final ValueNotifier<int> appTab = ValueNotifier<int>(0);

class _NavItem {
  const _NavItem(this.icon, this.activeIcon, this.label);
  final IconData icon;
  final IconData activeIcon;
  final String label;
}

const _items = [
  _NavItem(Icons.business_outlined, Icons.business_rounded, 'Companies'),
  _NavItem(Icons.location_city_outlined, Icons.location_city_rounded, 'Sites'),
  _NavItem(Icons.my_location_outlined, Icons.my_location_rounded, 'Duty'),
  _NavItem(Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
];

/// Compact gradient header. Reused by every screen.
class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.showBack = false,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final bool showBack;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [kBrandDark, kBrand],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
          child: Row(children: [
            if (showBack)
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.of(context).maybePop(),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: kAccent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.local_shipping_rounded, color: kBrandDark, size: 20),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                  if (subtitle != null)
                    Text(subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7), fontSize: 12)),
                ],
              ),
            ),
            ...actions,
          ]),
        ),
      ),
    );
  }
}

/// Floating pill footer navigation. Reused by every screen.
class AppBottomBar extends StatelessWidget {
  const AppBottomBar({super.key, required this.currentIndex, this.onTap});

  final int currentIndex;

  /// Defaults to: select the tab and go back to the main shell.
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1A1B30) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 18,
              offset: const Offset(0, -4)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Row(children: [
            for (var i = 0; i < _items.length; i++)
              Expanded(
                flex: i == currentIndex ? 3 : 2,
                child: _BarItem(
                  item: _items[i],
                  selected: i == currentIndex,
                  onTap: () {
                    if (onTap != null) {
                      onTap!(i);
                    } else {
                      appTab.value = i;
                      Navigator.of(context).popUntil((r) => r.isFirst);
                    }
                  },
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

class _BarItem extends StatelessWidget {
  const _BarItem({required this.item, required this.selected, required this.onTap});
  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final off = Theme.of(context).colorScheme.onSurfaceVariant;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 44,
        margin: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(
          color: selected ? kBrand : Colors.transparent,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(selected ? item.activeIcon : item.icon,
              size: 22, color: selected ? Colors.white : off),
          if (selected) ...[
            const SizedBox(width: 6),
            Flexible(
              child: Text(item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
            ),
          ],
        ]),
      ),
    );
  }
}

/// Simple footer for screens that have no navigation (e.g. login).
class AppFooterNote extends StatelessWidget {
  const AppFooterNote({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      color: dark ? const Color(0xFF1A1B30) : Colors.white,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Text('Buraq  •  Field workforce tracking',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ),
      ),
    );
  }
}

/// Page frame: header + rounded content + footer.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.title,
    required this.body,
    this.subtitle,
    this.showBack = false,
    this.actions = const [],
    this.tabIndex = 0,
    this.showBottomBar = true,
    this.footer,
    this.onTab,
  });

  final String title;
  final String? subtitle;
  final Widget body;
  final bool showBack;
  final List<Widget> actions;
  final int tabIndex;
  final bool showBottomBar;
  final Widget? footer;
  final ValueChanged<int>? onTab;

  @override
  Widget build(BuildContext context) {
    final bg = Theme.of(context).scaffoldBackgroundColor;
    return Scaffold(
      backgroundColor: kBrandDark,
      body: Column(children: [
        AppHeader(title: title, subtitle: subtitle, showBack: showBack, actions: actions),
        Expanded(
          child: Material(
            color: bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            clipBehavior: Clip.antiAlias,
            child: body,
          ),
        ),
      ]),
      bottomNavigationBar: footer ??
          (showBottomBar ? AppBottomBar(currentIndex: tabIndex, onTap: onTab) : null),
    );
  }
}
