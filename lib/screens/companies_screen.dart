import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../models/models.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/common.dart';
import '../widgets/paged_list_view.dart';
import 'sites_screen.dart';

class CompaniesScreen extends StatelessWidget {
  const CompaniesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final api = context.read<ApiClient>();
    return PagedListView<Company>(
      searchHint: 'Search name, email or city',
      emptyText: 'No companies yet',
      fetch: (page, search, status) async {
        final res = await api.get('companies', query: {
          'page': '$page',
          'per_page': '20',
          if (search.isNotEmpty) 'search': search,
          if (status != null) 'status': status,
        });
        return Paged.fromJson(res, Company.fromJson);
      },
      itemBuilder: (context, c) => ListCard(
        icon: Icons.business_rounded,
        title: c.name,
        subtitle: [
          if ((c.city ?? '').isNotEmpty) c.city,
          '${c.sitesCount} site(s)',
        ].join(' • '),
        status: c.status,
        onTap: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => CompanyDetailScreen(id: c.id, name: c.name))),
      ),
    );
  }
}

class CompanyDetailScreen extends StatefulWidget {
  const CompanyDetailScreen({super.key, required this.id, required this.name});
  final int id;
  final String name;

  @override
  State<CompanyDetailScreen> createState() => _CompanyDetailScreenState();
}

class _CompanyDetailScreenState extends State<CompanyDetailScreen> {
  late Future<Company> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Company> _load() async {
    final res = await context.read<ApiClient>().get('companies/${widget.id}');
    return Company.fromJson(res['data'] as Map<String, dynamic>);
  }

  void _reload() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: widget.name,
      subtitle: 'Company details',
      showBack: true,
      tabIndex: 0,
      body: FutureBuilder<Company>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            final e = snap.error;
            return ErrorView(message: e is ApiException ? e.message : '$e', onRetry: _reload);
          }
          final c = snap.data!;
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView(children: [
              ListTile(title: Text(c.name, style: Theme.of(context).textTheme.titleLarge), trailing: StatusChip(c.status)),
              InfoRow(Icons.email_outlined, 'Email', c.email),
              InfoRow(Icons.phone_outlined, 'Phone', c.phone),
              InfoRow(Icons.badge_outlined, 'Registration no.', c.registrationNo),
              InfoRow(Icons.place_outlined, 'Address', c.address),
              InfoRow(Icons.location_city, 'City', c.city),
              InfoRow(Icons.public, 'Country', c.country),
              const Divider(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text('Sites (${c.sites.length})', style: Theme.of(context).textTheme.titleMedium),
              ),
              if (c.sites.isEmpty)
                const Padding(padding: EdgeInsets.all(16), child: Text('No sites for this company.')),
              for (final s in c.sites)
                ListTile(
                  leading: const Icon(Icons.location_city),
                  title: Text(s.name),
                  subtitle: Text([s.code, s.city].where((e) => (e ?? '').isNotEmpty).join(' • ')),
                  trailing: StatusChip(s.status),
                  onTap: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => SiteDetailScreen(id: s.id, name: s.name))),
                ),
            ]),
          );
        },
      ),
    );
  }
}
