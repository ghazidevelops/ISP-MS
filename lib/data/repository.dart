import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config.dart';
import '../models/models.dart';

/// All Supabase access lives here. RLS on the server scopes every query
/// to the signed-in owner, so we never filter by owner_id manually.
class Repository {
  Repository(this._db);
  final SupabaseClient _db;

  String get _uid => _db.auth.currentUser!.id;

  // ── Profile ──
  Future<Profile> profile() async {
    final row = await _db.from('profiles').select().eq('id', _uid).maybeSingle();
    if (row == null) {
      final created = await _db.from('profiles').insert({'id': _uid}).select().single();
      return Profile.fromJson(created);
    }
    return Profile.fromJson(row);
  }

  Future<void> updateProfile(Map<String, dynamic> values) =>
      _db.from('profiles').update(values).eq('id', _uid);

  // ── Packages ──
  Future<List<Package>> packages() async {
    final rows = await _db.from('packages').select().order('price');
    return rows.map(Package.fromJson).toList();
  }

  Future<void> savePackage({String? id, required Map<String, dynamic> values}) async {
    if (id == null) {
      await _db.from('packages').insert(values);
    } else {
      await _db.from('packages').update(values).eq('id', id);
    }
  }

  // ── SMS templates ──
  Future<List<SmsTemplate>> smsTemplates() async {
    final rows = await _db.from('sms_templates').select().order('created_at');
    return rows.map(SmsTemplate.fromJson).toList();
  }

  Future<void> saveSmsTemplate({String? id, required String title, required String body}) async {
    final values = {'title': title, 'body': body};
    if (id == null) {
      await _db.from('sms_templates').insert(values);
    } else {
      await _db.from('sms_templates').update(values).eq('id', id);
    }
  }

  Future<void> deleteSmsTemplate(String id) => _db.from('sms_templates').delete().eq('id', id);

  // ── Subscribers ──
  static const _subSelect = '*, packages(name)';

  Future<List<Subscriber>> subscribers() async {
    final rows = await _db.from('subscribers').select(_subSelect).order('next_billing_date');
    return rows.map(Subscriber.fromJson).toList();
  }

  Future<Subscriber> subscriber(String id) async {
    final row = await _db.from('subscribers').select(_subSelect).eq('id', id).single();
    return Subscriber.fromJson(row);
  }

  Future<String> saveSubscriber({String? id, required Map<String, dynamic> values}) async {
    if (id == null) {
      final row = await _db.from('subscribers').insert(values).select('id').single();
      return row['id'] as String;
    }
    await _db.from('subscribers').update(values).eq('id', id);
    return id;
  }

  Future<void> setSuspended(String id, bool suspended) =>
      _db.from('subscribers').update({'is_suspended': suspended}).eq('id', id);

  Future<void> deleteSubscriber(Subscriber s) async {
    final paths = [s.cnicFrontPath, s.cnicBackPath, s.photoPath].whereType<String>().toList();
    if (paths.isNotEmpty) {
      await _db.storage.from(AppConfig.documentsBucket).remove(paths);
    }
    await _db.from('subscribers').delete().eq('id', s.id);
  }

  // ── Documents ──
  Future<String> uploadDocument(String subscriberId, String name, Uint8List bytes) async {
    final path = '$_uid/$subscriberId/$name.jpg';
    await _db.storage.from(AppConfig.documentsBucket).uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true),
        );
    return path;
  }

  Future<String> signedUrl(String path) =>
      _db.storage.from(AppConfig.documentsBucket).createSignedUrl(path, 3600);

  // ── Payments ──
  Future<Payment> collectPayment({
    required String subscriberId,
    required double amount,
    double discount = 0,
    String method = 'cash',
    String? note,
  }) async {
    final row = await _db.rpc('collect_payment', params: {
      'p_subscriber_id': subscriberId,
      'p_amount': amount,
      'p_discount': discount,
      'p_method': method,
      'p_note': note,
    });
    return Payment.fromJson(row as Map<String, dynamic>);
  }

  static const _paySelect = '*, subscribers(full_name, pppoe_username)';

  Future<List<Payment>> payments({DateTime? from, DateTime? to, String? subscriberId}) async {
    var q = _db.from('payments').select(_paySelect);
    if (subscriberId != null) q = q.eq('subscriber_id', subscriberId);
    if (from != null) q = q.gte('paid_at', DateTime(from.year, from.month, from.day).toUtc().toIso8601String());
    if (to != null) {
      q = q.lt('paid_at', DateTime(to.year, to.month, to.day + 1).toUtc().toIso8601String());
    }
    final rows = await q.order('paid_at', ascending: false);
    return rows.map(Payment.fromJson).toList();
  }
}
