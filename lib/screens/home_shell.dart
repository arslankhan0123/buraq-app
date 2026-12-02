import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../providers/auth_provider.dart';
import '../widgets/app_scaffold.dart';
import 'companies_screen.dart';
import 'location_screen.dart';
import 'profile_screen.dart';
import 'sites_screen.dart';

class HomeShell extends StatelessWidget {
  const HomeShell({super.key});

  static const _titles = ['Companies', 'Sites', 'Duty & location', 'Profile'];

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final name = user?.name ?? 'User';

    return ValueListenableBuilder<int>(
      valueListenable: appTab,
      builder: (context, index, _) => AppScaffold(
        title: _titles[index],
        subtitle: 'Hello, ${name.split(' ').first}',
        tabIndex: index,
        onTab: (i) => appTab.value = i,
        actions: [
          GestureDetector(
            onTap: () => appTab.value = 3,
            child: CircleAvatar(
              radius: 17,
              backgroundColor: kAccent,
              child: Text(_initials(name),
                  style: const TextStyle(
                      color: kBrandDark, fontWeight: FontWeight.w800, fontSize: 13)),
            ),
          ),
        ],
        body: IndexedStack(index: index, children: const [
          CompaniesScreen(),
          SitesScreen(),
          LocationScreen(),
          ProfileScreen(),
        ]),
      ),
    );
  }
}
