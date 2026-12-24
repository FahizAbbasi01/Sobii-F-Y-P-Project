import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/auth_state.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';
import 'my_reports_screen.dart';
import 'report_widgets.dart';

/// One theft / loss report: case number, timeline, item, incident, private details, tips,
/// and "Mark as recovered".
class ReportDetailScreen extends StatefulWidget {
  const ReportDetailScreen({super.key, required this.id});
  final String id;

  @override
  State<ReportDetailScreen> createState() => _ReportDetailScreenState();
}

class _ReportDetailScreenState extends State<ReportDetailScreen> {
  late Future<StolenReport> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<StolenReport> _load() async {
    final data = await context.read<ApiClient>().get('/stolen-reports/${widget.id}') as Map<String, dynamic>;
    return StolenReport.fromJson(data['report'] as Map<String, dynamic>);
  }

  Future<void> _recover(StolenReport r) async {
    if (!await confirmDialog(
      context,
      title: 'Mark ${r.deviceName} as recovered?',
      message: 'The item will no longer show as stolen to people who check it, and case ${r.caseNumber} will be closed.',
      confirm: 'Mark recovered',
    )) {
      return;
    }
    setState(() => _busy = true);
    try {
      await context.read<ApiClient>().post('/stolen-reports/${r.id}/recover');
      if (!mounted) return;
      context.read<AuthState>().refreshMe().catchError((_) {});
      showSnack(context, 'Great news! Marked as recovered.');
      setState(() => _future = _load());
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar(context, 'Report Details'),
      body: AsyncView<StolenReport>(
        future: _future,
        onRetry: () => setState(() => _future = _load()),
        builder: (context, r) {
          final who = r.reporter ?? const <String, dynamic>{};
          return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
            AppCard(
              accent: switch (r.status) { 'approved' => AppColors.red, 'pending' => AppColors.amber, 'recovered' => AppColors.green, _ => AppColors.outline },
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(itemIcon(r.category), color: AppColors.navy),
                  const SizedBox(width: 8),
                  Expanded(child: Text(r.deviceName, style: AppText.headlineMd)),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: SelectableText('Case ${r.caseNumber}', style: AppText.labelLg)),
                  reportBadge(r.status),
                ]),
                if (r.ownerMismatch) ...[
                  const SizedBox(height: 8),
                  const StatusBadge('Owner check needed', kind: BadgeKind.warning, icon: Icons.manage_accounts_outlined),
                  const SizedBox(height: 4),
                  Text('This IMEI is registered to another DeviceTrust user. The admin team will contact you to confirm ownership.', style: AppText.bodySm),
                ],
                if ((r.reviewNote ?? '').isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text('Admin note: ${r.reviewNote}', style: AppText.bodyMd),
                ],
                const Divider(height: 24),
                ReportTimeline(steps: r.timeline),
              ]),
            ),
            const SizedBox(height: 12),
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Item', style: AppText.labelLg),
                const SizedBox(height: 8),
                InfoRow('Type', itemTypeLabel(r.category)),
                InfoRow('Colour', r.color),
                for (var i = 0; i < r.imeis.length; i++) InfoRow('IMEI ${i + 1}', formatImei(r.imeis[i]), mono: true),
                InfoRow('Serial number', r.serial, mono: true),
              ]),
            ),
            const SizedBox(height: 12),
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Incident', style: AppText.labelLg),
                const SizedBox(height: 8),
                InfoRow('What happened', incidentLabel(r.incidentType)),
                InfoRow('Date', '${formatDate(r.incidentDate)}${r.incidentTime == null ? '' : ' • ${r.incidentTime}'}'),
                InfoRow('Area', r.area),
                InfoRow('City', r.city),
                InfoRow('FIR number', r.policeReportNumber),
                InfoRow('Police station', r.policeStation),
                InfoRow('Details', r.description),
              ]),
            ),
            const SizedBox(height: 12),
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text('Your details', style: AppText.labelLg)),
                  const StatusBadge('Private', kind: BadgeKind.info, icon: Icons.lock_outline),
                ]),
                const SizedBox(height: 8),
                InfoRow('Name', who['name'] as String?),
                InfoRow('CNIC', who['cnicMasked'] as String?),
                InfoRow('Mobile', who['phone'] as String?),
                InfoRow('Email', who['email'] as String?),
                InfoRow('City', who['city'] as String?),
                Text('Never shown to people who check the IMEI. Only the admin team can see them.', style: AppText.bodySm),
              ]),
            ),
            const SizedBox(height: 12),
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Tips from the public (${r.tips.length})', style: AppText.labelLg),
                const SizedBox(height: 8),
                if (r.tips.isEmpty)
                  Text('No tips yet. If someone checks this item and has seen it, their message appears here.', style: AppText.bodySm)
                else
                  for (final t in r.tips)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Icon(Icons.campaign_outlined, size: 20, color: AppColors.blue),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${t['message']}', style: AppText.bodyMd),
                            Text(
                              [timeAgo(t['createdAt'] as String?), if (t['city'] != null) '${t['city']}', if (t['contact'] != null) 'Contact: ${t['contact']}'].join(' • '),
                              style: AppText.bodySm,
                            ),
                          ]),
                        ),
                      ]),
                    ),
                if (r.tips.isNotEmpty)
                  Text('Do not try to recover the item yourself — share these tips with the police.', style: AppText.bodySm),
              ]),
            ),
            const SizedBox(height: 16),
            if (r.isOpen)
              AppButton(
                label: 'Mark as recovered',
                icon: Icons.check_circle_outline_rounded,
                loading: _busy,
                onPressed: () => _recover(r),
              ),
            const SizedBox(height: 12),
            const PtaDisclaimer(
              text: 'DeviceTrust flags the item in its own registry only. To block a phone officially, file an FIR and ask PTA (DIRBS) to block the IMEI.',
            ),
          ]);
        },
      ),
    );
  }
}
