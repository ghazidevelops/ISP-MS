
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/billing.dart';
import '../../core/formatters.dart';
import '../../models/models.dart';
import '../../providers.dart';
import '../../widgets/common.dart';
import '../../l10n/strings.dart';

/// Add / edit subscriber in 4 steps: Personal → CNIC → Connection → Package & billing.
class UserFormScreen extends ConsumerStatefulWidget {
  const UserFormScreen({super.key, this.editId});
  final String? editId;
  @override
  ConsumerState<UserFormScreen> createState() => _UserFormScreenState();
}

class _UserFormScreenState extends ConsumerState<UserFormScreen> {
  final _keys = List.generate(4, (_) => GlobalKey<FormState>());
  int _step = 0;
  bool _busy = false, _loaded = false;
  Subscriber? _existing;

  // personal
  final _name = TextEditingController();
  final _father = TextEditingController();
  final _cnic = TextEditingController();
  final _phone = TextEditingController();
  final _phoneAlt = TextEditingController();
  final _address = TextEditingController();
  final _area = TextEditingController();
  final _city = TextEditingController();
  bool _whatsapp = true;
  // documents
  Uint8List? _cnicFront, _cnicBack, _photo;
  // connection
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _mac = TextEditingController();
  final _ip = TextEditingController();
  final _box = TextEditingController();
  final _installFee = TextEditingController(text: '0');
  final _deposit = TextEditingController(text: '0');
  final _notes = TextEditingController();
  String _connType = 'fiber', _router = 'company';
  // billing
  String? _packageId;
  final _fee = TextEditingController();
  DateTime _connDate = dateOnly(DateTime.now());
  DateTime? _nextBill; // null → auto from connection date

  bool get _isEdit => widget.editId != null;
  DateTime get _effectiveNextBill => _nextBill ?? firstBillDate(_connDate);

  void _fill(Subscriber s) {
    _existing = s;
    _name.text = s.fullName;
    _father.text = s.fatherName ?? '';
    _cnic.text = s.cnic;
    _phone.text = s.phone;
    _phoneAlt.text = s.phoneAlt ?? '';
    _address.text = s.address ?? '';
    _area.text = s.area ?? '';
    _city.text = s.city ?? '';
    _whatsapp = s.hasWhatsapp;
    _username.text = s.pppoeUsername ?? '';
    _password.text = s.pppoePassword ?? '';
    _mac.text = s.macAddress ?? '';
    _ip.text = s.staticIp ?? '';
    _box.text = s.boxPole ?? '';
    _installFee.text = s.installationFee.round().toString();
    _deposit.text = s.securityDeposit.round().toString();
    _notes.text = s.notes ?? '';
    _connType = s.connectionType;
    _router = s.routerOwner;
    _packageId = s.packageId;
    _fee.text = s.monthlyFee.round().toString();
    _connDate = s.connectionDate;
    _nextBill = s.nextBillingDate;
  }

  Future<Uint8List?> _pick() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (c) => SafeArea(
        child: Wrap(children: [
          ListTile(
            leading: Icon(Icons.photo_camera),
            title: Text(context.t.camera),
            onTap: () => Navigator.pop(c, ImageSource.camera),
          ),
          ListTile(
            leading: Icon(Icons.photo_library),
            title: Text(context.t.gallery),
            onTap: () => Navigator.pop(c, ImageSource.gallery),
          ),
        ]),
      ),
    );
    if (source == null) return null;
    final f = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 75);
    return f?.readAsBytes();
  }

  String? _req(String? v) => (v == null || v.trim().isEmpty) ? context.t.required : null;
  String? _opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    for (var i = 0; i < _keys.length; i++) {
      if (_keys[i].currentState != null && !_keys[i].currentState!.validate()) {
        setState(() => _step = i);
        return;
      }
    }
    setState(() => _busy = true);
    final repo = ref.read(repoProvider);
    try {
      final values = <String, dynamic>{
        'full_name': _name.text.trim(),
        'father_name': _opt(_father),
        'cnic': _cnic.text.trim(),
        'phone': _phone.text.trim(),
        'phone_alt': _opt(_phoneAlt),
        'has_whatsapp': _whatsapp,
        'address': _opt(_address),
        'area': _opt(_area),
        'city': _opt(_city),
        'pppoe_username': _opt(_username),
        'pppoe_password': _opt(_password),
        'connection_type': _connType,
        'mac_address': _opt(_mac),
        'static_ip': _opt(_ip),
        'box_pole': _opt(_box),
        'router_owner': _router,
        'installation_fee': double.tryParse(_installFee.text) ?? 0,
        'security_deposit': double.tryParse(_deposit.text) ?? 0,
        'package_id': _packageId,
        'monthly_fee': double.tryParse(_fee.text) ?? 0,
        'connection_date': isoDate(_connDate),
        'next_billing_date': isoDate(_effectiveNextBill),
        'notes': _opt(_notes),
      };
      final id = await repo.saveSubscriber(id: widget.editId, values: values);

      final docs = <String, dynamic>{};
      if (_cnicFront != null) docs['cnic_front_path'] = await repo.uploadDocument(id, 'cnic_front', _cnicFront!);
      if (_cnicBack != null) docs['cnic_back_path'] = await repo.uploadDocument(id, 'cnic_back', _cnicBack!);
      if (_photo != null) docs['photo_path'] = await repo.uploadDocument(id, 'photo', _photo!);
      if (docs.isNotEmpty) await repo.saveSubscriber(id: id, values: docs);

      refreshAll(ref);
      if (!mounted) return;
      showSnack(context, _isEdit ? context.t.userUpdated : context.t.userAdded(fmtDate(_effectiveNextBill)));
      if (_isEdit) {
        context.pop();
      } else {
        context.pushReplacement('/user/$id');
      }
    } on PostgrestException catch (e) {
      final msg = e.code == '23505'
          ? (e.message.contains('cnic') ? context.t.cnicExists : context.t.usernameTaken)
          : e.message;
      if (mounted) showSnack(context, msg);
    } catch (e) {
      if (mounted) showSnack(context, context.t.failed(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isEdit && !_loaded) {
      final async = ref.watch(subscriberProvider(widget.editId!));
      return async.when(
        loading: () => Scaffold(body: Center(child: CircularProgressIndicator())),
        error: (e, _) => Scaffold(appBar: AppBar(), body: AsyncErrorView(e)),
        data: (s) {
          WidgetsBinding.instance.addPostFrameCallback((_) => setState(() {
                _fill(s);
                _loaded = true;
              }));
          return Scaffold(body: Center(child: CircularProgressIndicator()));
        },
      );
    }

    final packages = ref.watch(packagesProvider).value ?? [];
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? context.t.editUser : context.t.addNewUser)),
      body: Stepper(
        currentStep: _step,
        onStepTapped: (i) => setState(() => _step = i),
        onStepContinue: () {
          if (_keys[_step].currentState?.validate() ?? true) {
            if (_step < 3) {
              setState(() => _step++);
            } else {
              _save();
            }
          }
        },
        onStepCancel: _step == 0 ? null : () => setState(() => _step--),
        controlsBuilder: (context, d) => Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            FilledButton(
              onPressed: _busy ? null : d.onStepContinue,
              child: _busy && _step == 3
                  ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(_step == 3 ? (_isEdit ? context.t.saveChanges : context.t.createUser) : context.t.next),
            ),
            if (_step > 0) TextButton(onPressed: d.onStepCancel, child: Text(context.t.back)),
          ]),
        ),
        steps: [
          Step(
            title: Text(context.t.personalDetails),
            isActive: _step >= 0,
            content: Form(key: _keys[0], child: _personal()),
          ),
          Step(
            title: Text(context.t.cnicAndPhoto),
            subtitle: Text(context.t.optionalSkip),
            isActive: _step >= 1,
            content: Form(key: _keys[1], child: _documents()),
          ),
          Step(
            title: Text(context.t.connection),
            subtitle: Text(context.t.optionalSkip),
            isActive: _step >= 2,
            content: Form(key: _keys[2], child: _connection()),
          ),
          Step(
            title: Text(context.t.packageBilling),
            isActive: _step >= 3,
            content: Form(key: _keys[3], child: _billing(packages)),
          ),
        ],
      ),
    );
  }

  Widget _gap() => SizedBox(height: 12);

  Widget _personal() => Column(children: [
        TextFormField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: context.t.fullNameReq),
          validator: _req,
        ),
        _gap(),
        TextFormField(
          controller: _father,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: context.t.fatherHusbandName),
        ),
        _gap(),
        TextFormField(
          controller: _cnic,
          keyboardType: TextInputType.number,
          inputFormatters: [CnicInputFormatter()],
          decoration: InputDecoration(labelText: context.t.cnicReq, hintText: '12345-1234567-1'),
          validator: (v) => cnicRegex.hasMatch(v ?? '') ? null : context.t.cnicFormat,
        ),
        _gap(),
        TextFormField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          inputFormatters: [PkPhoneInputFormatter()],
          decoration: InputDecoration(labelText: context.t.mobileReq, hintText: '0300-1234567'),
          validator: (v) => pkMobileRegex.hasMatch(v ?? '') ? null : context.t.mobileFormat,
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(context.t.onWhatsapp),
          value: _whatsapp,
          onChanged: (v) => setState(() => _whatsapp = v),
        ),
        TextFormField(
          controller: _phoneAlt,
          keyboardType: TextInputType.phone,
          inputFormatters: [PkPhoneInputFormatter()],
          decoration: InputDecoration(labelText: context.t.alternateNumber),
        ),
        _gap(),
        TextFormField(controller: _address, decoration: InputDecoration(labelText: context.t.houseStreet)),
        _gap(),
        Row(children: [
          Expanded(child: TextFormField(controller: _area, decoration: InputDecoration(labelText: context.t.areaSector))),
          SizedBox(width: 12),
          Expanded(child: TextFormField(controller: _city, decoration: InputDecoration(labelText: context.t.city))),
        ]),
      ]);

  Widget _documents() {
    Widget tile(String label, Uint8List? bytes, String? existingPath, ValueChanged<Uint8List> onPicked) {
      final has = bytes != null || existingPath != null;
      return Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () async {
            final b = await _pick();
            if (b != null) setState(() => onPicked(b));
          },
          child: SizedBox(
            height: 140,
            child: bytes != null
                ? Image.memory(bytes, fit: BoxFit.cover, width: double.infinity)
                : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(has ? Icons.check_circle : Icons.add_a_photo, size: 36),
                    SizedBox(height: 8),
                    Text(has ? context.t.uploadedTapReplace(label) : label),
                  ]),
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      tile(context.t.cnicFront, _cnicFront, _existing?.cnicFrontPath, (b) => _cnicFront = b),
      _gap(),
      tile(context.t.cnicBack, _cnicBack, _existing?.cnicBackPath, (b) => _cnicBack = b),
      _gap(),
      tile(context.t.customerPhotoOpt, _photo, _existing?.photoPath, (b) => _photo = b),
    ]);
  }

  Widget _connection() => Column(children: [
        TextFormField(
          controller: _username,
          autocorrect: false,
          decoration: InputDecoration(labelText: context.t.pppoeUsername),
        ),
        _gap(),
        TextFormField(
          controller: _password,
          autocorrect: false,
          decoration: InputDecoration(labelText: context.t.pppoePassword),
        ),
        _gap(),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: _connType,
          decoration: InputDecoration(labelText: context.t.connectionType),
          items: connectionTypes.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(context.t.connType(e.key)))).toList(),
          onChanged: (v) => setState(() => _connType = v!),
        ),
        _gap(),
        Row(children: [
          Expanded(child: TextFormField(controller: _mac, decoration: InputDecoration(labelText: context.t.routerMac))),
          SizedBox(width: 12),
          Expanded(child: TextFormField(controller: _ip, decoration: InputDecoration(labelText: context.t.staticIp))),
        ]),
        _gap(),
        TextFormField(controller: _box, decoration: InputDecoration(labelText: context.t.boxPoleSplitter)),
        _gap(),
        SegmentedButton<String>(
          segments: [
            ButtonSegment(value: 'company', label: Text(context.t.companyRouter)),
            ButtonSegment(value: 'customer', label: Text(context.t.customerRouter)),
          ],
          selected: {_router},
          onSelectionChanged: (s) => setState(() => _router = s.first),
        ),
        _gap(),
        Row(children: [
          Expanded(
            child: TextFormField(
              controller: _installFee,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(labelText: context.t.installationFee, prefixText: context.t.rsPrefix),
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: TextFormField(
              controller: _deposit,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(labelText: context.t.securityDeposit, prefixText: context.t.rsPrefix),
            ),
          ),
        ]),
        _gap(),
        TextFormField(controller: _notes, maxLines: 2, decoration: InputDecoration(labelText: context.t.notes)),
      ]);

  Widget _billing(List<Package> packages) {
    final active = packages.where((p) => p.isActive || p.id == _packageId).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (packages.isEmpty)
        Card(
          child: ListTile(
            leading: Icon(Icons.info_outline),
            title: Text(context.t.noPackagesYet),
            subtitle: Text(context.t.createPackagesHint),
            trailing: TextButton(onPressed: () => context.push('/packages'), child: Text(context.t.add)),
          ),
        )
      else
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: active.any((p) => p.id == _packageId) ? _packageId : null,
          decoration: InputDecoration(labelText: context.t.internetPackage),
          items: active
              .map((p) => DropdownMenuItem(value: p.id, child: Text('${p.label} – ${rs(p.price)}')))
              .toList(),
          onChanged: (id) => setState(() {
            _packageId = id;
            _fee.text = packages.firstWhere((p) => p.id == id).price.round().toString();
          }),
        ),
      _gap(),
      TextFormField(
        controller: _fee,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(labelText: context.t.monthlyFeeReq, prefixText: context.t.rsPrefix),
        validator: _req,
      ),
      _gap(),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.event),
        title: Text(context.t.connectionStartDate),
        subtitle: Text(fmtDate(_connDate)),
        trailing: Icon(Icons.edit_calendar),
        onTap: () async {
          final d = await showDatePicker(
            context: context,
            initialDate: _connDate,
            firstDate: DateTime(2015),
            lastDate: DateTime.now().add(Duration(days: 60)),
          );
          if (d != null) {
            setState(() {
              _connDate = d;
              if (!_isEdit) _nextBill = null; // re-derive for new users
            });
          }
        },
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.event_repeat),
        title: Text(context.t.nextBillingDate),
        subtitle: Text('${fmtDate(_effectiveNextBill)}${_nextBill == null ? context.t.autoPlusMonth : ''}'),
        trailing: Icon(Icons.edit_calendar),
        onTap: () async {
          final d = await showDatePicker(
            context: context,
            initialDate: _effectiveNextBill,
            firstDate: DateTime(2015),
            lastDate: DateTime.now().add(Duration(days: 400)),
          );
          if (d != null) setState(() => _nextBill = d);
        },
      ),
    ]);
  }
}
