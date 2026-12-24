import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/auth_state.dart';
import '../../core/format.dart';
import '../../core/imei.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';
import '../../widgets/imei_scanner.dart';
import 'report_widgets.dart';

/// Report a stolen / lost item in 4 steps: your details → the item → the incident → review.
///
/// Works for any logged-in user and any item: phones/tablets/watches by IMEI, laptops and
/// other things by serial number. When [deviceId] is given (from My Devices) the item step
/// is filled in from the registered device.
class ReportItemScreen extends StatefulWidget {
  const ReportItemScreen({super.key, this.deviceId, this.initialImei, this.initialSerial});
  final String? deviceId;
  final String? initialImei;
  final String? initialSerial;

  @override
  State<ReportItemScreen> createState() => _ReportItemScreenState();
}

class _ReportItemScreenState extends State<ReportItemScreen> {
  static const _stepTitles = ['You', 'Item', 'Incident', 'Review'];
  final _forms = [GlobalKey<FormState>(), GlobalKey<FormState>(), GlobalKey<FormState>()];
  int _step = 0;
  bool _busy = false;
  StolenReport? _done;

  // Step 1 — your details
  final _name = TextEditingController();
  final _cnic = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _city = TextEditingController();

  // Step 2 — the item
  Device? _device;
  bool _loadingDevice = false;
  String _category = 'smartphone';
  bool _noImei = false;
  final _brand = TextEditingController();
  final _model = TextEditingController();
  final _color = TextEditingController();
  final _imei1 = TextEditingController();
  final _imei2 = TextEditingController();
  final _serial = TextEditingController();
  DateTime? _purchaseDate;
  XFile? _receipt;

  // Step 3 — the incident
  DateTime _date = DateTime.now();
  TimeOfDay? _time;
  String _type = 'stolen';
  final _incCity = TextEditingController();
  final _area = TextEditingController();
  final _fir = TextEditingController();
  final _station = TextEditingController();
  final _description = TextEditingController();
  XFile? _firPhoto;

  @override
  void initState() {
    super.initState();
    final u = context.read<AuthState>().user;
    if (u != null) {
      _name.text = u.fullName;
      _phone.text = u.phone ?? '';
      _email.text = u.email;
      _city.text = u.city ?? '';
      _incCity.text = u.city ?? '';
    }
    if (widget.initialImei != null && widget.initialImei!.isNotEmpty) _imei1.text = widget.initialImei!;
    if (widget.initialSerial != null && widget.initialSerial!.isNotEmpty) {
      _serial.text = widget.initialSerial!;
      _category = 'laptop';
    }
    if (widget.deviceId != null) _loadDevice();
  }

  Future<void> _loadDevice() async {
    setState(() => _loadingDevice = true);
    try {
      final d = await context.read<ApiClient>().get('/devices/${widget.deviceId}') as Map<String, dynamic>;
      if (mounted) setState(() => _device = Device.fromJson(d['device'] as Map<String, dynamic>));
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _loadingDevice = false);
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _cnic, _phone, _email, _city, _brand, _model, _color, _imei1, _imei2, _serial, _incCity, _area, _fir, _station, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _usesImei => imeiItemTypes.contains(_category) && !_noImei;

  String get _itemName => _device?.name ?? '${_brand.text.trim()} ${_model.text.trim()}'.trim();

  void _next() {
    FocusScope.of(context).unfocus();
    if (_step < 3 && !_forms[_step].currentState!.validate()) return;
    if (_step == 1 && _device == null && _usesImei && _imei2.text.isNotEmpty && Imei.normalize(_imei1.text) == Imei.normalize(_imei2.text)) {
      showSnack(context, 'IMEI 1 and IMEI 2 must be different.', error: true);
      return;
    }
    setState(() => _step++);
  }

  void _back() {
    if (_step == 0) {
      context.pop();
    } else {
      setState(() => _step--);
    }
  }

  Future<XFile?> _pickPhoto() => ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 2000);

  Future<void> _submit() async {
    if (!await confirmDialog(
      context,
      title: 'Submit this report?',
      message: 'The item is frozen in DeviceTrust straight away (no sale or transfer). After an admin checks it, anyone who checks '
          'this ${_usesImei || _device != null ? 'IMEI' : 'serial number'} will see "Reported Stolen". Your personal details are never shown publicly.',
      confirm: 'Submit',
      danger: true,
    )) {
      return;
    }
    setState(() => _busy = true);
    final api = context.read<ApiClient>();
    try {
      final res = await api.post('/stolen-reports', {
        'reporterName': _name.text.trim(),
        'reporterCnic': _cnic.text.trim(),
        'reporterPhone': _phone.text.trim(),
        'reporterEmail': _email.text.trim(),
        'reporterCity': _city.text.trim(),
        if (_device != null) 'deviceId': _device!.id,
        if (_device == null) ...{
          'category': _category,
          'brand': _brand.text.trim(),
          'model': _model.text.trim(),
          if (_color.text.trim().isNotEmpty) 'color': _color.text.trim(),
          if (_usesImei) 'imei1': Imei.normalize(_imei1.text),
          if (_usesImei && _imei2.text.trim().isNotEmpty) 'imei2': Imei.normalize(_imei2.text),
          if (!_usesImei) 'serial': _serial.text.trim(),
          if (_purchaseDate != null) 'purchaseDate': DateFormat('yyyy-MM-dd').format(_purchaseDate!),
        },
        'incidentDate': DateFormat('yyyy-MM-dd').format(_date),
        if (_time != null) 'incidentTime': '${_time!.hour.toString().padLeft(2, '0')}:${_time!.minute.toString().padLeft(2, '0')}',
        'incidentType': _type,
        'city': _incCity.text.trim(),
        'area': _area.text.trim(),
        if (_fir.text.trim().isNotEmpty) 'policeReportNumber': _fir.text.trim(),
        if (_station.text.trim().isNotEmpty) 'policeStation': _station.text.trim(),
        if (_description.text.trim().isNotEmpty) 'description': _description.text.trim(),
      }) as Map<String, dynamic>;
      final report = StolenReport.fromJson(res['report'] as Map<String, dynamic>);
      for (final (photo, kind) in [(_firPhoto, 'police_report'), (_receipt, 'receipt')]) {
        if (photo == null) continue;
        try {
          await api.multipart('/documents', files: [UploadFile('file', photo.path)], fields: {
            'kind': kind,
            'stolenReportId': report.id,
            if (_device != null) 'deviceId': _device!.id,
          });
        } catch (e) {
          if (mounted) showSnack(context, 'Report filed, but a photo could not be attached: $e', error: true);
        }
      }
      if (mounted) setState(() => _done = report);
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ------------------------------------------------------------------ UI

  @override
  Widget build(BuildContext context) {
    if (_done != null) return _success(_done!);
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: appBar(context, 'Report Stolen / Lost'),
        body: Column(children: [
          _stepper(),
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
              switch (_step) {
                0 => _you(),
                1 => _item(),
                2 => _incident(),
                _ => _review(),
              },
            ]),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(children: [
                if (_step > 0) ...[
                  Expanded(child: AppButton(label: 'Back', kind: ButtonKind.ghost, onPressed: _busy ? null : _back)),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  flex: 2,
                  child: _step < 3
                      ? AppButton(label: 'Next', icon: Icons.arrow_forward_rounded, kind: ButtonKind.navy, onPressed: _loadingDevice ? null : _next)
                      : AppButton(label: 'Submit report', icon: Icons.gpp_maybe_rounded, kind: ButtonKind.danger, loading: _busy, onPressed: _submit),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _stepper() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(children: [
        for (var i = 0; i < 4; i++) ...[
          Expanded(
            child: Column(children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: i < _step ? AppColors.green : (i == _step ? AppColors.navy : AppColors.surfaceLow),
                child: i < _step
                    ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                    : Text('${i + 1}', style: AppText.labelMd.copyWith(color: i == _step ? Colors.white : AppColors.slate)),
              ),
              const SizedBox(height: 4),
              Text(_stepTitles[i], style: AppText.labelSm.copyWith(color: i == _step ? AppColors.navy : AppColors.slate)),
            ]),
          ),
        ],
      ]),
    );
  }

  Widget _heading(String title, String subtitle) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: AppText.headlineLg),
          const SizedBox(height: 4),
          Text(subtitle, style: AppText.bodyMd),
        ]),
      );

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(t, style: AppText.labelMd.copyWith(color: AppColors.navy, fontWeight: FontWeight.w600)),
      );

  Widget _picker({required String text, required IconData icon, required VoidCallback onTap, Key? key}) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: InkWell(
          key: key,
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: InputDecorator(decoration: fieldDecoration(icon: icon), child: Text(text, style: AppText.bodyLg)),
        ),
      );

  Widget _photo(String label, XFile? file, ValueChanged<XFile?> onChanged) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: file != null
            ? Row(children: [
                ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.file(File(file.path), width: 56, height: 56, fit: BoxFit.cover)),
                const SizedBox(width: 12),
                Expanded(child: Text('$label attached', style: AppText.bodyMd)),
                IconButton(tooltip: 'Remove', onPressed: () => onChanged(null), icon: const Icon(Icons.close)),
              ])
            : AppButton(
                label: 'Attach $label (optional)',
                kind: ButtonKind.ghost,
                icon: Icons.attach_file_rounded,
                onPressed: () async => onChanged(await _pickPhoto()),
              ),
      );

  // Step 1
  Widget _you() => Form(
        key: _forms[0],
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _heading('Your details', 'Only you and the DeviceTrust admin team can see these. They are never shown to people who check the IMEI.'),
          AppField(
            label: 'Full name',
            controller: _name,
            icon: Icons.person_outline,
            validator: (v) => (v == null || v.trim().length < 3) ? 'Enter your full name' : null,
          ),
          AppField(
            label: 'CNIC number',
            controller: _cnic,
            hint: '12345-1234567-1',
            icon: Icons.badge_outlined,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9-]')), LengthLimitingTextInputFormatter(15)],
            validator: (v) => (v ?? '').replaceAll(RegExp(r'[^0-9]'), '').length == 13 ? null : 'CNIC must have 13 digits',
          ),
          AppField(
            label: 'Mobile number',
            controller: _phone,
            hint: '03001234567',
            icon: Icons.call_outlined,
            keyboardType: TextInputType.phone,
            validator: (v) {
              final d = (v ?? '').replaceAll(RegExp(r'[^0-9]'), '');
              return (d.length < 10 || d.length > 13) ? 'Enter a valid mobile number' : null;
            },
          ),
          AppField(
            label: 'Email',
            controller: _email,
            icon: Icons.mail_outline,
            keyboardType: TextInputType.emailAddress,
            validator: (v) => (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
          ),
          AppField(
            label: 'Your city',
            controller: _city,
            icon: Icons.location_city_outlined,
            validator: (v) => (v == null || v.trim().length < 2) ? 'Enter your city' : null,
          ),
        ]),
      );

  // Step 2
  Widget _item() {
    if (_loadingDevice) return const LoadingView();
    final d = _device;
    return Form(
      key: _forms[1],
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _heading('Which item was stolen?', 'Phones, tablets and watches are identified by IMEI (dial *#06#, or see the box). Laptops and other things by serial number.'),
        if (d != null)
          AppCard(
            accent: AppColors.red,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(itemIcon(d.category), color: AppColors.navy),
                const SizedBox(width: 8),
                Expanded(child: Text(d.name, style: AppText.headlineMd)),
              ]),
              const SizedBox(height: 8),
              if (d.primaryImei != null) ImeiText(d.primaryImei!, label: 'IMEI 1', copyable: false),
              Text('Registered to you in DeviceTrust', style: AppText.bodySm),
            ]),
          )
        else ...[
          _label('Item type'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in reportItemTypes.entries)
              ChoiceChip(
                key: Key('rep-cat-${e.key}'),
                avatar: Icon(itemIcon(e.key), size: 18, color: _category == e.key ? Colors.white : AppColors.navy),
                label: Text(e.value),
                selected: _category == e.key,
                showCheckmark: false,
                selectedColor: AppColors.navy,
                labelStyle: AppText.labelMd.copyWith(color: _category == e.key ? Colors.white : AppColors.navy),
                onSelected: (_) => setState(() => _category = e.key),
              ),
          ]),
          const SizedBox(height: 16),
          AppField(
            label: 'Brand',
            controller: _brand,
            hint: 'e.g. Samsung, Apple, Dell',
            icon: Icons.business_rounded,
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter the brand' : null,
          ),
          AppField(
            label: 'Model',
            controller: _model,
            hint: 'e.g. Galaxy A54, Latitude 5420',
            icon: Icons.devices_other_rounded,
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter the model' : null,
          ),
          AppField(label: 'Colour (optional)', controller: _color, icon: Icons.palette_outlined),
          if (imeiItemTypes.contains(_category))
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('It has no IMEI (use serial number)', style: AppText.labelLg),
              value: _noImei,
              onChanged: (v) => setState(() => _noImei = v),
            ),
          if (_usesImei) ...[
            ImeiField(controller: _imei1, label: 'IMEI 1'),
            ImeiField(controller: _imei2, label: 'IMEI 2 (optional)', optional: true),
          ] else
            AppField(
              label: 'Serial number',
              controller: _serial,
              hint: 'On the sticker under the laptop / on the box',
              icon: Icons.qr_code_rounded,
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9 -]'))],
              validator: (v) => (v ?? '').replaceAll(RegExp(r'[^A-Za-z0-9]'), '').length < 5 ? 'At least 5 letters or digits' : null,
            ),
          _label('Purchase date (optional)'),
          _picker(
            text: _purchaseDate == null ? 'Select date' : DateFormat('d MMMM yyyy').format(_purchaseDate!),
            icon: Icons.shopping_bag_outlined,
            onTap: () async {
              final now = DateTime.now();
              final p = await showDatePicker(context: context, initialDate: _purchaseDate ?? now, firstDate: DateTime(now.year - 15), lastDate: now);
              if (p != null) setState(() => _purchaseDate = p);
            },
          ),
        ],
        const SizedBox(height: 8),
        _photo('receipt or box photo', _receipt, (f) => setState(() => _receipt = f)),
      ]),
    );
  }

  // Step 3
  Widget _incident() => Form(
        key: _forms[2],
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _heading('What happened?', 'Tell us when and where. File an FIR at the nearest police station — it makes the report much stronger.'),
          _label('What happened'),
          Wrap(spacing: 8, children: [
            for (final e in incidentTypes.entries)
              ChoiceChip(
                key: Key('inc-${e.key}'),
                label: Text(e.value),
                selected: _type == e.key,
                showCheckmark: false,
                selectedColor: AppColors.navy,
                labelStyle: AppText.labelMd.copyWith(color: _type == e.key ? Colors.white : AppColors.navy),
                onSelected: (_) => setState(() => _type = e.key),
              ),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _label('Date'),
                _picker(
                  key: const Key('inc-date'),
                  text: DateFormat('d MMM yyyy').format(_date),
                  icon: Icons.event_outlined,
                  onTap: () async {
                    final now = DateTime.now();
                    final p = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(now.year - 3), lastDate: now);
                    if (p != null) setState(() => _date = p);
                  },
                ),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _label('Time (optional)'),
                _picker(
                  text: _time == null ? 'Select' : _time!.format(context),
                  icon: Icons.schedule_rounded,
                  onTap: () async {
                    final p = await showTimePicker(context: context, initialTime: _time ?? TimeOfDay.now());
                    if (p != null) setState(() => _time = p);
                  },
                ),
              ]),
            ),
          ]),
          AppField(
            label: 'City',
            controller: _incCity,
            icon: Icons.location_city_outlined,
            validator: (v) => (v == null || v.trim().length < 2) ? 'Enter the city' : null,
          ),
          AppField(
            label: 'Area / place',
            controller: _area,
            hint: 'e.g. Saddar, near the bus stop',
            icon: Icons.place_outlined,
            validator: (v) => (v == null || v.trim().length < 2) ? 'Enter the area' : null,
          ),
          AppField(label: 'FIR number (if filed)', controller: _fir, hint: 'e.g. FIR-245/26', icon: Icons.local_police_outlined),
          AppField(label: 'Police station', controller: _station, hint: 'e.g. PS Saddar, Rawalpindi', icon: Icons.account_balance_outlined),
          AppField(
            label: 'Details (optional)',
            controller: _description,
            maxLines: 3,
            maxLength: 2000,
            validator: (v) => (v != null && v.trim().isNotEmpty && v.trim().length < 10) ? 'At least 10 characters' : null,
          ),
          _photo('FIR photo', _firPhoto, (f) => setState(() => _firPhoto = f)),
        ]),
      );

  // Step 4
  Widget _review() {
    final cnic = _cnic.text.replaceAll(RegExp(r'[^0-9]'), '');
    final masked = cnic.length == 13 ? '${cnic.substring(0, 5)}-•••••••-${cnic.substring(12)}' : cnic;
    Widget section(String title, int step, List<Widget> rows) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(title, style: AppText.labelLg)),
                TextButton(onPressed: () => setState(() => _step = step), child: const Text('Edit')),
              ]),
              ...rows,
            ]),
          ),
        );
    final d = _device;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _heading('Check and submit', 'You\'ll get a case number. The admin team reviews the report, then the item shows as stolen to anyone who checks it.'),
      section('Your details (private)', 0, [
        InfoRow('Name', _name.text.trim()),
        InfoRow('CNIC', masked),
        InfoRow('Mobile', _phone.text.trim()),
        InfoRow('Email', _email.text.trim()),
        InfoRow('City', _city.text.trim()),
      ]),
      section('Item', 1, [
        InfoRow('Type', itemTypeLabel(d?.category ?? _category)),
        InfoRow('Item', _itemName),
        InfoRow('Colour', d?.color ?? _color.text.trim()),
        if (d != null) InfoRow('IMEI', d.primaryImei == null ? null : formatImei(d.primaryImei!), mono: true),
        if (d == null && _usesImei) InfoRow('IMEI 1', formatImei(Imei.normalize(_imei1.text)), mono: true),
        if (d == null && _usesImei && _imei2.text.trim().isNotEmpty) InfoRow('IMEI 2', formatImei(Imei.normalize(_imei2.text)), mono: true),
        if (d == null && !_usesImei) InfoRow('Serial number', _serial.text.trim().toUpperCase(), mono: true),
        if (_purchaseDate != null) InfoRow('Purchased', DateFormat('d MMM yyyy').format(_purchaseDate!)),
        if (_receipt != null) const InfoRow('Receipt photo', 'Attached'),
      ]),
      section('Incident', 2, [
        InfoRow('What happened', incidentLabel(_type)),
        InfoRow('When', '${DateFormat('d MMM yyyy').format(_date)}${_time == null ? '' : ' • ${_time!.format(context)}'}'),
        InfoRow('Where', '${_area.text.trim()}, ${_incCity.text.trim()}'),
        InfoRow('FIR', _fir.text.trim()),
        InfoRow('Police station', _station.text.trim()),
        InfoRow('Details', _description.text.trim()),
        if (_firPhoto != null) const InfoRow('FIR photo', 'Attached'),
      ]),
      if (_fir.text.trim().isEmpty)
        const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: PtaDisclaimer(text: 'No FIR yet? You can still submit, but please file an FIR at your nearest police station (or call 15) as soon as possible.'),
        ),
      const PtaDisclaimer(
        text: 'This flags the item in the DeviceTrust registry only. It is not an official PTA/DIRBS block — for that, file an FIR and ask PTA to block the IMEI.',
      ),
    ]);
  }

  Widget _success(StolenReport r) {
    return Scaffold(
      appBar: appBar(context, 'Report Submitted', back: false),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        AppCard(
          accent: AppColors.amber,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.assignment_turned_in_rounded, color: AppColors.amberText, size: 28),
              const SizedBox(width: 10),
              Expanded(child: Text('Report submitted', style: AppText.headlineLg)),
            ]),
            const SizedBox(height: 12),
            Text('Your case number', style: AppText.bodySm),
            SelectableText(r.caseNumber, style: AppText.headlineLg.copyWith(color: AppColors.navy)),
            const SizedBox(height: 8),
            InfoRow('Item', r.deviceName),
            const InfoRow('Status', 'Pending admin review'),
            const SizedBox(height: 8),
            Text(
              r.ownerMismatch
                  ? 'This IMEI is registered to another DeviceTrust user, so the admin team will check ownership before approving.'
                  : 'We\'ll notify you when the admin team approves it. Until then the item cannot be sold or transferred in DeviceTrust.',
              style: AppText.bodyMd,
            ),
            const SizedBox(height: 16),
            ReportTimeline(steps: r.timeline),
          ]),
        ),
        const SizedBox(height: 16),
        AppButton(label: 'View report', icon: Icons.open_in_new_rounded, kind: ButtonKind.navy, onPressed: () => context.pushReplacement('/reports/${r.id}')),
        const SizedBox(height: 10),
        AppButton(label: 'Done', kind: ButtonKind.ghost, onPressed: () => context.pop(true)),
      ]),
    );
  }
}
