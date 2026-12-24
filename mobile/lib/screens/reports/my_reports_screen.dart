import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';
import 'report_widgets.dart';

class MyReportsScreen extends StatefulWidget {
  const MyReportsScreen({super.key});

  @override
  State<MyReportsScreen> createState() => _MyReportsScreenState();
}

class _MyReportsScreenState extends State<MyReportsScreen> {
  late Future<List<StolenReport>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<StolenReport>> _load() async {
    final data = await context.read<ApiClient>().get('/stolen-reports') as Map<String, dynamic>;
    return (data['reports'] as List).map((e) => StolenReport.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> _open(String route) async {
    await context.push(route);
    if (mounted) setState(() => _future = _load());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar(context, 'My Stolen Reports'),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-report',
        backgroundColor: AppColors.red,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_alert_rounded),
        label: const Text('Report stolen / lost'),
        onPressed: () => _open('/report-stolen'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(() => _future = _load());
          await _future;
        },
        child: AsyncView<List<StolenReport>>(
          future: _future,
          onRetry: () => setState(() => _future = _load()),
          builder: (context, items) {
            if (items.isEmpty) {
              return ListView(children: const [
                SizedBox(height: 80),
                EmptyView(
                  icon: Icons.verified_user_outlined,
                  title: 'No reports',
                  message: 'If your phone, laptop or anything else is stolen or lost, tap "Report stolen / lost". You get a case number and the item is flagged in DeviceTrust.',
                ),
              ]);
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                final r = items[i];
                return AppCard(
                  onTap: () => _open('/reports/${r.id}'),
                  accent: switch (r.status) {
                    'approved' => AppColors.red,
                    'pending' => AppColors.amber,
                    'recovered' => AppColors.green,
                    _ => AppColors.outline,
                  },
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(itemIcon(r.category), size: 20, color: AppColors.navy),
                      const SizedBox(width: 8),
                      Expanded(child: Text(r.deviceName, style: AppText.labelLg)),
                      reportBadge(r.status),
                    ]),
                    const SizedBox(height: 4),
                    Text('Case ${r.caseNumber}', style: AppText.monoData),
                    Text('${incidentLabel(r.incidentType)} ${formatDate(r.incidentDate)} • ${r.location}', style: AppText.bodySm),
                    Text('Filed ${timeAgo(r.createdAt)}${r.tipCount > 0 ? ' • ${r.tipCount} tip${r.tipCount == 1 ? '' : 's'} received' : ''}', style: AppText.bodySm),
                    if (r.status == 'pending') ...[
                      const SizedBox(height: 10),
                      Row(children: [
                        const Icon(Icons.schedule_rounded, size: 18, color: AppColors.amberText),
                        const SizedBox(width: 8),
                        Expanded(child: Text('Waiting for admin review. Pull down to refresh.', style: AppText.bodySm)),
                      ]),
                    ],
                  ]),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// Status badge for a theft report.
StatusBadge reportBadge(String status) => switch (status) {
      'approved' => const StatusBadge('Stolen — approved', kind: BadgeKind.danger, icon: Icons.gpp_bad),
      'pending' => const StatusBadge('Under review', kind: BadgeKind.warning, icon: Icons.schedule),
      'recovered' => const StatusBadge('Recovered', kind: BadgeKind.success, icon: Icons.check_circle),
      'rejected' => const StatusBadge('Rejected', kind: BadgeKind.neutral),
      _ => StatusBadge(status),
    };
