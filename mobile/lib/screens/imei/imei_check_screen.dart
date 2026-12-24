import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../demo/demo_backend.dart';
import '../../core/format.dart';
import '../../core/imei.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';
import '../../widgets/imei_scanner.dart';
import '../reports/report_widgets.dart';

class ImeiCheckScreen extends StatefulWidget {
  const ImeiCheckScreen({super.key, this.initialImei});
  final String? initialImei;

  @override
  State<ImeiCheckScreen> createState() => _ImeiCheckScreenState();
}

class _ImeiCheckScreenState extends State<ImeiCheckScreen> {
  final _form = GlobalKey<FormState>();
  final _imei = TextEditingController();
  final _serial = TextEditingController();
  bool _serialMode = false;
  RegistryResult? _result;
  bool _busy = false;
  String? _error;
  List<RecentCheck> _recent = const [];

  @override
  void initState() {
    super.initState();
    if (widget.initialImei != null) {
      _imei.text = widget.initialImei!;
      WidgetsBinding.instance.addPostFrameCallback((_) => _check());
    } else {
      _loadRecent();
    }
  }

  Future<void> _loadRecent() async {
    try {
      final data = await context.read<ApiClient>().get('/registry-checks') as Map<String, dynamic>;
      if (mounted) setState(() => _recent = (data['checks'] as List).map((e) => RecentCheck.fromJson(e as Map<String, dynamic>)).toList());
    } catch (_) {
      // Recent checks are a convenience; ignore failures (e.g. offline with a real server).
    }
  }

  Future<void> _clearRecent() async {
    try {
      await context.read<ApiClient>().delete('/registry-checks');
      if (mounted) setState(() => _recent = const []);
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), error: true);
    }
  }

  Future<void> _check() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final q = _serialMode ? DemoBackend.serialKey(_serial.text) : Imei.normalize(_imei.text);
      final data = await context.read<ApiClient>().get('/registry/$q', query: {if (_serialMode) 'type': 'serial'});
      if (mounted) setState(() => _result = RegistryResult.fromJson(data as Map<String, dynamic>));
      _loadRecent();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _runSample(String value, {bool serial = false}) {
    setState(() => _serialMode = serial);
    if (serial) {
      _serial.text = value;
    } else {
      _imei.text = value;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  void _recheck(RecentCheck c) => _runSample(c.query, serial: c.kind == 'serial');

  @override
  void dispose() {
    _imei.dispose();
    _serial.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final demo = Provider.of<ApiClient>(context, listen: false).isDemo;
    return Scaffold(
      appBar: appBar(context, 'IMEI Verification', back: false, actions: [
        IconButton(
          tooltip: 'Report stolen / lost',
          icon: const Icon(Icons.add_alert_outlined, color: AppColors.redText),
          onPressed: () => context.push('/report-stolen'),
        ),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
        Text('Check before you buy', style: AppText.headlineLg),
        const SizedBox(height: 4),
        Text(
          _serialMode
              ? 'For laptops and other items, type the serial number from the sticker or the box.'
              : 'Dial *#06# on the phone you\'re buying, then type or scan the number it shows.',
          style: AppText.bodyMd,
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, children: [
          for (final m in [(false, 'IMEI (phones)', Icons.fingerprint_rounded), (true, 'Serial number', Icons.qr_code_rounded)])
            ChoiceChip(
              key: Key(m.$1 ? 'mode-serial' : 'mode-imei'),
              avatar: Icon(m.$3, size: 18, color: _serialMode == m.$1 ? Colors.white : AppColors.navy),
              label: Text(m.$2),
              selected: _serialMode == m.$1,
              showCheckmark: false,
              selectedColor: AppColors.navy,
              labelStyle: AppText.labelMd.copyWith(color: _serialMode == m.$1 ? Colors.white : AppColors.navy),
              onSelected: (_) => setState(() {
                _serialMode = m.$1;
                _result = null;
                _error = null;
              }),
            ),
        ]),
        const SizedBox(height: 16),
        Form(
          key: _form,
          child: _serialMode
              ? AppField(
                  label: 'Serial number',
                  controller: _serial,
                  hint: 'e.g. 5CD1234XYZ',
                  icon: Icons.qr_code_rounded,
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9 -]'))],
                  validator: (v) => (v ?? '').replaceAll(RegExp(r'[^A-Za-z0-9]'), '').length < 5 ? 'At least 5 letters or digits' : null,
                )
              : ImeiField(controller: _imei, label: '15-digit IMEI'),
        ),
        AppButton(
          label: _serialMode ? 'Check serial number' : 'Verify IMEI',
          icon: Icons.manage_search_rounded,
          onPressed: _check,
          loading: _busy,
          kind: ButtonKind.navy,
        ),
        if (demo) ...[
          const SizedBox(height: 16),
          Text('Try an example', style: AppText.labelLg),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in [
              ('Registered', DemoBackend.sampleRegisteredImei, AppColors.greenText, false),
              ('Reported stolen', DemoBackend.sampleStolenImei, AppColors.redText, false),
              ('Not found', DemoBackend.sampleUnknownImei, AppColors.amberText, false),
              ('Stolen laptop', DemoBackend.sampleStolenSerial, AppColors.redText, true),
            ])
              ActionChip(
                key: Key('sample-${s.$1}'),
                avatar: Icon(s.$4 ? Icons.laptop_rounded : Icons.fingerprint_rounded, size: 16, color: s.$3),
                label: Text(s.$1),
                backgroundColor: AppColors.surface,
                side: const BorderSide(color: AppColors.outline),
                shape: const StadiumBorder(),
                onPressed: () => _runSample(s.$2, serial: s.$4),
              ),
          ]),
        ],
        if (!_serialMode) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () async {
              final imei = await scanImei(context);
              if (imei != null) {
                _imei.text = imei;
                _check();
              }
            },
            icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('Scan IMEI from box or screen'),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 12),
          ErrorView(error: _error!, onRetry: _check),
        ],
        if (_result != null) ...[
          const SizedBox(height: 16),
          _ResultCard(result: _result!),
        ],
        if (_recent.isNotEmpty) ...[
          SectionHeader('My Recent Checks', action: 'Clear', onAction: _clearRecent),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              for (final c in _recent.take(10))
                ListTile(
                  dense: true,
                  leading: Icon(c.kind == 'serial' ? Icons.qr_code_rounded : Icons.fingerprint_rounded, color: AppColors.slate),
                  title: Text(c.kind == 'serial' ? c.query : formatImei(c.query), style: AppText.monoData.copyWith(color: AppColors.ink)),
                  subtitle: Text('${c.label ?? 'Not in registry'} • ${timeAgo(c.checkedAt)}', style: AppText.bodySm),
                  trailing: c.reportUnderReview && c.status == 'registered'
                      ? const StatusBadge('Under review', kind: BadgeKind.warning)
                      : statusBadge(c.status),
                  onTap: () => _recheck(c),
                ),
            ]),
          ),
        ],
        const SizedBox(height: 20),
        const PtaDisclaimer(),
      ]),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result});
  final RegistryResult result;

  @override
  Widget build(BuildContext context) {
    final r = result;
    final d = r.device;
    final c = r.stolenCase;
    final isSerial = r.queryType == 'serial';
    final idName = isSerial ? 'serial number' : 'IMEI';
    final recovered = r.status == 'registered' && c != null && c['status'] == 'recovered';
    final (Color accent, IconData icon, String title, String message) = switch (r.status) {
      'registered' when r.underReview => (
          AppColors.amber,
          Icons.schedule_rounded,
          'Theft Report Under Review',
          'Someone has reported this item stolen or lost and the admin team is checking it. Do not buy it until the check is finished.',
        ),
      'registered' => (
          AppColors.green,
          Icons.verified_rounded,
          'Registered',
          (d?['ownedByYou'] == true)
              ? 'This device is registered to you.'
              : 'This $idName is registered to a DeviceTrust user and has no open theft report.',
        ),
      'reported_stolen' => (
          AppColors.red,
          Icons.gpp_bad_rounded,
          'Reported Stolen',
          'The owner reported this item stolen and the DeviceTrust admin team approved the report. Do not buy it.',
        ),
      'not_found' => (
          AppColors.amber,
          Icons.help_outline_rounded,
          'Not Found',
          'This $idName isn\'t in the DeviceTrust registry. That does NOT mean it\'s clean or stolen — only that nobody has registered it here.',
        ),
      _ => (AppColors.red, Icons.error_outline_rounded, isSerial ? 'Invalid Serial Number' : 'Invalid IMEI', r.reason ?? 'This is not a valid $idName.'),
    };
    final showCase = c != null && (r.status == 'reported_stolen' || r.underReview);
    return AppCard(
      accent: accent,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, color: accent, size: 28),
          const SizedBox(width: 10),
          Expanded(child: Text(title, style: AppText.headlineLg)),
          if (!r.underReview) statusBadge(r.status),
        ]),
        const SizedBox(height: 10),
        Text(message, style: AppText.bodyMd),
        const SizedBox(height: 12),
        if (isSerial) InfoRow('Serial number', r.imei, mono: true) else ImeiText(r.imei, label: 'IMEI'),
        if (d != null) ...[
          const Divider(height: 24),
          InfoRow('Item', '${d['brand']} ${d['model']}${d['storageGb'] != null ? ' • ${d['storageGb']}GB' : ''}'),
          InfoRow('Type', itemTypeLabel(d['category'] as String?)),
          InfoRow('Colour', d['color'] as String?),
          if (r.status == 'reported_stolen')
            for (var i = 0; i < ((d['imeis'] as List?) ?? const []).length; i++)
              InfoRow('IMEI ${i + 1}', formatImei('${(d['imeis'] as List)[i]}'), mono: true),
          if (!showCase) InfoRow('Registered since', formatDate(d['registeredSince'] as String?)),
          if (!showCase && (d['ownerCount'] as num? ?? 0) > 0) InfoRow('Recorded owners', '${d['ownerCount']}'),
        ],
        if (showCase && c != null) ...[
          const Divider(height: 24),
          Text('Theft case', style: AppText.labelLg),
          const SizedBox(height: 8),
          InfoRow('Case number', '${c['caseNumber']}'),
          InfoRow('Status', r.status == 'reported_stolen' ? 'Stolen — report approved' : 'Under admin review'),
          InfoRow('Reported on', formatDate(c['reportedAt'] as String?)),
          InfoRow('What happened', '${incidentLabel(c['incidentType'] as String?)} on ${formatDate(c['incidentDate'] as String?)}'),
          InfoRow('Area', c['area'] as String?),
          InfoRow('City', c['city'] as String?),
          InfoRow('FIR number', c['policeReportNumber'] as String?),
          InfoRow('Police station', c['policeStation'] as String?),
          const SizedBox(height: 4),
          Text('The owner\'s name, CNIC and phone number are private and are never shown here.', style: AppText.bodySm),
          const SizedBox(height: 12),
          const StolenAdvice(),
          const SizedBox(height: 12),
          AppButton(
            key: const Key('send-tip'),
            label: 'I found it / I\'m being offered it',
            icon: Icons.campaign_outlined,
            kind: ButtonKind.dangerOutline,
            onPressed: () => sendTipDialog(context, query: r.imei, kind: r.queryType, caseNumber: '${c['caseNumber']}'),
          ),
        ],
        if (recovered && c != null) ...[
          const SizedBox(height: 8),
          StatusBadge('Recovered ${formatDate(c['recoveredAt'] as String?)}', kind: BadgeKind.success, icon: Icons.check_circle),
          const SizedBox(height: 4),
          Text('This item was reported stolen (case ${c['caseNumber']}) and the owner later marked it as recovered.', style: AppText.bodySm),
        ],
        if (r.status == 'registered' && !r.underReview && d?['ownedByYou'] != true) ...[
          const SizedBox(height: 12),
          const _SafeBuyTips(),
          if (d?['activeListingId'] != null) ...[
            const SizedBox(height: 12),
            AppButton(
              label: 'View marketplace listing',
              kind: ButtonKind.ghost,
              icon: Icons.storefront_outlined,
              onPressed: () => context.push('/listing/${d!['activeListingId']}'),
            ),
          ],
        ],
        if (r.status == 'not_found') ...[
          const SizedBox(height: 16),
          Text('What would you like to do?', style: AppText.labelLg),
          const SizedBox(height: 8),
          if (!isSerial) ...[
            AppButton(
              label: 'This is my phone — register it',
              icon: Icons.add_moderator_outlined,
              kind: ButtonKind.primary,
              onPressed: () => context.push('/devices/new?imei=${r.imei}'),
            ),
            const SizedBox(height: 8),
          ],
          AppButton(
            label: 'It was stolen from me — report it',
            icon: Icons.gpp_maybe_outlined,
            kind: ButtonKind.dangerOutline,
            onPressed: () => context.push(isSerial ? '/report-stolen?serial=${r.imei}' : '/report-stolen?imei=${r.imei}'),
          ),
          const SizedBox(height: 8),
          if (!isSerial) ...[
            AppButton(
              label: 'Check with PTA (official)',
              icon: Icons.sms_outlined,
              kind: ButtonKind.ghost,
              onPressed: () => showPtaGuide(context, r.imei),
            ),
            const SizedBox(height: 8),
          ],
          Row(children: [
            const Icon(Icons.bookmark_added_outlined, size: 18, color: AppColors.slate),
            const SizedBox(width: 6),
            Expanded(child: Text('Saved to My Recent Checks on this phone.', style: AppText.bodySm)),
          ]),
        ],
        if (r.status == 'invalid') ...[
          const SizedBox(height: 8),
          Text(
            isSerial
                ? 'Type the serial number exactly as printed on the sticker (letters and digits).'
                : 'Dial *#06# on the phone to see its real IMEI, or look on the box label. An IMEI has exactly 15 digits.',
            style: AppText.bodySm,
          ),
        ],
        const SizedBox(height: 8),
        if (r.disclaimer.isNotEmpty) ...[PtaDisclaimer(text: r.disclaimer), const SizedBox(height: 8)],
        if (r.checkedAt != null) Text('Checked ${formatDateTime(r.checkedAt)} • Source: DeviceTrust registry', style: AppText.monoData),
      ]),
    );
  }
}

class _SafeBuyTips extends StatelessWidget {
  const _SafeBuyTips();

  @override
  Widget build(BuildContext context) {
    Widget tip(String t) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.check_rounded, size: 16, color: AppColors.greenText),
            const SizedBox(width: 6),
            Expanded(child: Text(t, style: AppText.bodySm)),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.greenBg, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Before you pay', style: AppText.labelLg.copyWith(color: AppColors.greenText)),
        const SizedBox(height: 6),
        tip('Match this IMEI with *#06# on the phone and the box.'),
        tip('Ask the seller to transfer ownership to you in DeviceTrust.'),
        tip('Meet in a safe public place and keep the receipt.'),
      ]),
    );
  }
}
