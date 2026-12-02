import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../models/models.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/common.dart';
import '../widgets/paged_list_view.dart';

class SitesScreen extends StatelessWidget {
  const SitesScreen({super.key, this.companyId});

  /// When set, only the sites of that company are listed.
  final int? companyId;

  @override
  Widget build(BuildContext context) {
    final api = context.read<ApiClient>();
    return PagedListView<Site>(
      searchHint: 'Search name, code or city',
      emptyText: 'No sites yet',
      fetch: (page, search, status) async {
        final res = await api.get('sites', query: {
          'page': '$page',
          'per_page': '20',
          if (companyId != null) 'company_id': '$companyId',
          if (search.isNotEmpty) 'search': search,
          if (status != null) 'status': status,
        });
        return Paged.fromJson(res, Site.fromJson);
      },
      itemBuilder: (context, s) => ListCard(
        icon: Icons.location_city_rounded,
        title: s.name,
        subtitle: [
          if ((s.companyName ?? '').isNotEmpty) s.companyName,
          if ((s.code ?? '').isNotEmpty) s.code,
          if ((s.city ?? '').isNotEmpty) s.city,
        ].join(' • '),
        status: s.status,
        onTap: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => SiteDetailScreen(id: s.id, name: s.name))),
      ),
    );
  }
}

class SiteDetailScreen extends StatefulWidget {
  const SiteDetailScreen({super.key, required this.id, required this.name});
  final int id;
  final String name;

  @override
  State<SiteDetailScreen> createState() => _SiteDetailScreenState();
}

class _SiteDetailScreenState extends State<SiteDetailScreen> {
  late Future<Site> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Site> _load() async {
    final res = await context.read<ApiClient>().get('sites/${widget.id}');
    return Site.fromJson(res['data'] as Map<String, dynamic>);
  }

  void _reload() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: widget.name,
      subtitle: 'Site details',
      showBack: true,
      tabIndex: 1,
      body: FutureBuilder<Site>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            final e = snap.error;
            return ErrorView(message: e is ApiException ? e.message : '$e', onRetry: _reload);
          }
          final s = snap.data!;
          return ListView(children: [
            ListTile(title: Text(s.name, style: Theme.of(context).textTheme.titleLarge), trailing: StatusChip(s.status)),
            InfoRow(Icons.business, 'Company', s.companyName),
            InfoRow(Icons.tag, 'Code', s.code),
            InfoRow(Icons.place_outlined, 'Address', s.address),
            InfoRow(Icons.location_city, 'City', s.city),
            InfoRow(Icons.person_outline, 'Contact person', s.contactPerson),
            InfoRow(Icons.phone_outlined, 'Contact phone', s.contactPhone),
          ]);
        },
      ),
    );
  }
}
