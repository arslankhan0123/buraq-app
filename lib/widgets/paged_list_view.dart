import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../models/models.dart';
import 'common.dart';

/// Search + status filter + infinite scroll + pull to refresh for the
/// paginated list endpoints (`page`, `per_page`, `search`, `status`).
class PagedListView<T> extends StatefulWidget {
  const PagedListView({
    super.key,
    required this.fetch,
    required this.itemBuilder,
    this.searchHint = 'Search',
    this.emptyText = 'Nothing found',
  });

  final Future<Paged<T>> Function(int page, String search, String? status) fetch;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final String searchHint;
  final String emptyText;

  @override
  State<PagedListView<T>> createState() => _PagedListViewState<T>();
}

class _PagedListViewState<T> extends State<PagedListView<T>> {
  final _items = <T>[];
  final _scroll = ScrollController();
  Timer? _debounce;
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  String? _error;
  String _search = '';
  String? _status;
  int _total = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) {
        _load();
      }
    });
    _load(reset: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading) return;
    if (!reset && !_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _page = 0;
        _hasMore = true;
      }
    });
    try {
      final res = await widget.fetch(_page + 1, _search, _status);
      if (!mounted) return;
      setState(() {
        if (reset) _items.clear();
        _items.addAll(res.items);
        _page = res.currentPage;
        _hasMore = res.hasMore;
        _total = res.total;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Row(children: [
          Expanded(
            child: TextField(
              decoration: InputDecoration(
                hintText: widget.searchHint,
                prefixIcon: const Icon(Icons.search_rounded),
              ),
              onChanged: (v) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 400), () {
                  _search = v.trim();
                  _load(reset: true);
                });
              },
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(14),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String?>(
                value: _status,
                borderRadius: BorderRadius.circular(14),
                icon: const Icon(Icons.tune_rounded, size: 18),
                items: const [
                  DropdownMenuItem(value: null, child: Text('All')),
                  DropdownMenuItem(value: 'active', child: Text('Active')),
                  DropdownMenuItem(value: 'inactive', child: Text('Inactive')),
                ],
                onChanged: (v) {
                  _status = v;
                  _load(reset: true);
                },
              ),
            ),
          ),
        ]),
      ),
      Expanded(child: _body()),
    ]);
  }

  Widget _body() {
    if (_items.isEmpty && _loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_items.isEmpty && _error != null) {
      return ErrorView(message: _error!, onRetry: () => _load(reset: true));
    }
    if (_items.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.inbox_rounded, size: 56, color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 8),
          Text(widget.emptyText),
        ]),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _load(reset: true),
      child: ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: _items.length + 1,
        itemBuilder: (context, i) {
          if (i < _items.length) return widget.itemBuilder(context, _items[i]);
          if (_loading) {
            return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()));
          }
          if (_error != null) {
            return TextButton(onPressed: _load, child: Text('$_error - tap to retry'));
          }
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Center(
                child: Text('$_total total',
                    style: TextStyle(color: Theme.of(context).colorScheme.outline))),
          );
        },
      ),
    );
  }
}
