import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../models/models.dart';
import '../services/location_tracker.dart';

String _time(DateTime? t) {
  if (t == null) return '-';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
}

class LocationScreen extends StatefulWidget {
  const LocationScreen({super.key});

  @override
  State<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends State<LocationScreen> {
  LocationPoint? _server;
  String? _serverError;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadServer();
  }

  Future<void> _loadServer() async {
    setState(() => _loading = true);
    try {
      final p = await context.read<LocationTracker>().fetchLatest();
      if (mounted) setState(() {
            _server = p;
            _serverError = null;
          });
    } on ApiException catch (e) {
      if (mounted) setState(() => _serverError = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.watch<LocationTracker>();
    final scheme = Theme.of(context).colorScheme;

    return RefreshIndicator(
      onRefresh: _loadServer,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: SwitchListTile(
            value: t.onDuty,
            title: Text(t.onDuty ? 'On duty - sharing location' : 'Off duty'),
            subtitle: const Text('Your manager sees you on the live map while this is on.'),
            secondary: Icon(t.onDuty ? Icons.gps_fixed : Icons.gps_off,
                color: t.onDuty ? scheme.primary : null),
            onChanged: (on) async {
              if (on) {
                await t.start();
                _loadServer();
              } else {
                await t.stop();
              }
            },
          ),
        ),
        if (t.error != null)
          Card(
            color: scheme.errorContainer,
            child: ListTile(
              leading: Icon(Icons.warning_amber, color: scheme.onErrorContainer),
              title: Text(t.error!, style: TextStyle(color: scheme.onErrorContainer)),
            ),
          ),
        const SizedBox(height: 8),
        Card(
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.phone_android),
              title: const Text('This phone'),
              subtitle: Text(t.lastPosition == null
                  ? 'No GPS fix yet'
                  : '${t.lastPosition!.latitude.toStringAsFixed(5)}, ${t.lastPosition!.longitude.toStringAsFixed(5)}'
                      '  (±${t.lastPosition!.accuracy.toStringAsFixed(0)} m)'),
            ),
            ListTile(
              leading: const Icon(Icons.cloud_upload_outlined),
              title: const Text('Last sent to server'),
              subtitle: Text(_time(t.lastSent)),
            ),
            ListTile(
              leading: const Icon(Icons.hourglass_bottom),
              title: const Text('Waiting to upload (offline)'),
              subtitle: Text('${t.queued} point(s)'),
            ),
          ]),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.cloud_done_outlined),
            title: const Text('Last position saved on server'),
            subtitle: Text(_loading
                ? 'Loading...'
                : _serverError ??
                    (_server == null
                        ? 'None yet'
                        : '${_server!.latitude.toStringAsFixed(5)}, ${_server!.longitude.toStringAsFixed(5)}\n${_time(_server!.recordedAt)}')),
            isThreeLine: _server != null,
            trailing: IconButton(icon: const Icon(Icons.refresh), onPressed: _loadServer),
          ),
        ),
      ]),
    );
  }
}
