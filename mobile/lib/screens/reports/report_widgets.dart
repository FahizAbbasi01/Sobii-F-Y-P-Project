import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';

/// Item types a theft / loss report can be filed for.
const reportItemTypes = {
  'smartphone': 'Mobile phone',
  'tablet': 'Tablet',
  'smartwatch': 'Smartwatch',
  'keypad': 'Keypad phone',
  'laptop': 'Laptop',
  'other': 'Other item',
};

/// Types that are identified by an IMEI; the rest use a serial number.
const imeiItemTypes = {'smartphone', 'tablet', 'smartwatch', 'keypad'};

const incidentTypes = {'snatched': 'Snatched', 'stolen': 'Stolen', 'lost': 'Lost'};

String itemTypeLabel(String? c) => reportItemTypes[c] ?? 'Mobile phone';
String incidentLabel(String? t) => incidentTypes[t] ?? 'Stolen';

IconData itemIcon(String? c) => switch (c) {
      'laptop' => Icons.laptop_rounded,
      'other' => Icons.category_rounded,
      _ => categoryIcon(c),
    };

/// Two-column "label: value" row used on report and case cards.
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.mono = false});
  final String label;
  final String? value;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    if (value == null || value!.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 130, child: Text(label, style: AppText.bodySm)),
        Expanded(child: Text(value!, style: mono ? AppText.monoData : AppText.labelLg)),
      ]),
    );
  }
}

/// Submitted → Under review → Approved → Recovered.
class ReportTimeline extends StatelessWidget {
  const ReportTimeline({super.key, required this.steps});
  final List<Map<String, dynamic>> steps;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      for (var i = 0; i < steps.length; i++)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Column(children: [
            Icon(
              steps[i]['done'] == true ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
              size: 22,
              color: steps[i]['done'] == true ? (steps[i]['key'] == 'rejected' ? AppColors.red : AppColors.green) : AppColors.muted,
            ),
            if (i < steps.length - 1) Container(width: 2, height: 22, color: AppColors.hairline),
          ]),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${steps[i]['label']}', style: steps[i]['done'] == true ? AppText.labelLg : AppText.bodyMd),
                if (steps[i]['done'] == true && steps[i]['at'] != null)
                  Text(formatDateTime(steps[i]['at'] as String?), style: AppText.bodySm),
              ]),
            ),
          ),
        ]),
    ]);
  }
}

/// Advice shown to anyone who checks a stolen item.
class StolenAdvice extends StatelessWidget {
  const StolenAdvice({super.key});

  @override
  Widget build(BuildContext context) {
    Widget tip(IconData i, String t) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(i, size: 18, color: AppColors.redText),
            const SizedBox(width: 8),
            Expanded(child: Text(t, style: AppText.bodyMd)),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.redBg, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('What you should do', style: AppText.labelLg.copyWith(color: AppColors.redText)),
        const SizedBox(height: 8),
        tip(Icons.money_off_rounded, 'Do not buy this item and do not pay any advance.'),
        tip(Icons.badge_outlined, 'Note the seller\'s name, number, shop and location.'),
        tip(Icons.local_police_outlined, 'Call the police helpline 15 or visit the police station named above.'),
        tip(Icons.back_hand_outlined, 'Do not confront the seller — stay safe.'),
      ]),
    );
  }
}

/// Lets anyone send an anonymous tip ("I found it / I'm being offered it") to the owner and admin team.
/// Returns true when the tip was sent.
Future<bool> sendTipDialog(BuildContext context, {required String query, required String kind, required String caseNumber}) async {
  final form = GlobalKey<FormState>();
  final message = TextEditingController();
  final city = TextEditingController();
  final contact = TextEditingController();
  final api = context.read<ApiClient>();
  var busy = false;
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.canvas,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Form(
          key: form,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Send a tip — case $caseNumber', style: AppText.headlineMd),
              const SizedBox(height: 6),
              Text('Your tip goes to the owner and the DeviceTrust admin team. Your name is not shown to the owner. '
                  'Add contact details only if you are happy to be contacted.', style: AppText.bodySm),
              const SizedBox(height: 16),
              AppField(
                label: 'Where did you see it?',
                controller: message,
                maxLines: 3,
                hint: 'e.g. Offered to me at a shop in Hall Road, Lahore',
                validator: (v) => (v == null || v.trim().length < 10) ? 'At least 10 characters' : null,
              ),
              AppField(label: 'City (optional)', controller: city, icon: Icons.location_city_outlined),
              AppField(label: 'Your contact (optional)', controller: contact, icon: Icons.call_outlined, keyboardType: TextInputType.phone),
              AppButton(
                label: 'Send tip',
                icon: Icons.send_rounded,
                loading: busy,
                kind: ButtonKind.navy,
                onPressed: () async {
                  if (!form.currentState!.validate()) return;
                  setSheet(() => busy = true);
                  try {
                    await api.post('/registry/${Uri.encodeComponent(query)}/tip', {
                      'type': kind,
                      'message': message.text.trim(),
                      if (city.text.trim().isNotEmpty) 'city': city.text.trim(),
                      if (contact.text.trim().isNotEmpty) 'contact': contact.text.trim(),
                    });
                    if (ctx.mounted) Navigator.pop(ctx, true);
                  } catch (e) {
                    setSheet(() => busy = false);
                    if (ctx.mounted) showSnack(ctx, e.toString(), error: true);
                  }
                },
              ),
            ]),
          ),
        ),
      ),
    ),
  );
  message.dispose();
  city.dispose();
  contact.dispose();
  if (sent == true && context.mounted) showSnack(context, 'Tip sent. Thank you for helping.');
  return sent == true;
}

/// How to check the official PTA / DIRBS status (DeviceTrust cannot do this for you).
Future<void> showPtaGuide(BuildContext context, String imei) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.canvas,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Check with PTA (official)', style: AppText.headlineMd),
        const SizedBox(height: 12),
        for (final s in [
          '1. Open the SMS app and send the 15-digit IMEI ${imei.isEmpty ? '' : '($imei) '}to 8484.',
          '2. Or open the PTA DIRBS website (dirbs.pta.gov.pk) and use "Verify device".',
          '3. To block a stolen phone officially, file an FIR and submit a blocking request to PTA through the police or the PTA complaint portal.',
          'DeviceTrust shows its own community registry only. It is not an official PTA/DIRBS result.',
        ])
          Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(s, style: AppText.bodyMd)),
        const SizedBox(height: 8),
        AppButton(label: 'Close', kind: ButtonKind.ghost, onPressed: () => Navigator.pop(ctx)),
      ]),
    ),
  );
}
