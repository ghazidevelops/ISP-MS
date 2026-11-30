import '../core/billing.dart';

double _num(dynamic v) => v == null ? 0 : (v as num).toDouble();
DateTime _date(dynamic v) => DateTime.parse(v as String);

class Profile {
  final String id;
  final String companyName;
  final String? companyPhone;
  final String? companyAddress;
  final int reminderDays;
  const Profile({required this.id, required this.companyName, this.companyPhone, this.companyAddress, required this.reminderDays});

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'],
        companyName: j['company_name'] ?? 'My ISP',
        companyPhone: j['company_phone'],
        companyAddress: j['company_address'],
        reminderDays: j['reminder_days'] ?? 2,
      );
}

class Package {
  final String id;
  final String name;
  final int speedMbps;
  final double price;
  final bool isActive;
  const Package({required this.id, required this.name, required this.speedMbps, required this.price, required this.isActive});

  factory Package.fromJson(Map<String, dynamic> j) => Package(
        id: j['id'],
        name: j['name'],
        speedMbps: j['speed_mbps'],
        price: _num(j['price']),
        isActive: j['is_active'] ?? true,
      );

  String get label => '$name • $speedMbps Mbps';
}

class Subscriber {
  final String id;
  final String fullName;
  final String? fatherName;
  final String cnic;
  final String phone;
  final String? phoneAlt;
  final bool hasWhatsapp;
  final String? address;
  final String? area;
  final String? city;
  final String? pppoeUsername;
  final String? pppoePassword;
  final String connectionType;
  final String? macAddress;
  final String? staticIp;
  final String? boxPole;
  final String routerOwner;
  final double installationFee;
  final double securityDeposit;
  final String? packageId;
  final String? packageName;
  final double monthlyFee;
  final DateTime connectionDate;
  final DateTime nextBillingDate;
  final double balance;
  final bool isSuspended;
  final String? cnicFrontPath;
  final String? cnicBackPath;
  final String? photoPath;
  final String? notes;
  final DateTime createdAt;

  const Subscriber({
    required this.id, required this.fullName, this.fatherName, required this.cnic,
    required this.phone, this.phoneAlt, required this.hasWhatsapp, this.address, this.area,
    this.city, this.pppoeUsername, this.pppoePassword, required this.connectionType,
    this.macAddress, this.staticIp, this.boxPole, required this.routerOwner,
    required this.installationFee, required this.securityDeposit, this.packageId,
    this.packageName, required this.monthlyFee, required this.connectionDate,
    required this.nextBillingDate, required this.balance, required this.isSuspended,
    this.cnicFrontPath, this.cnicBackPath, this.photoPath, this.notes, required this.createdAt,
  });

  factory Subscriber.fromJson(Map<String, dynamic> j) => Subscriber(
        id: j['id'],
        fullName: j['full_name'],
        fatherName: j['father_name'],
        cnic: j['cnic'],
        phone: j['phone'],
        phoneAlt: j['phone_alt'],
        hasWhatsapp: j['has_whatsapp'] ?? true,
        address: j['address'],
        area: j['area'],
        city: j['city'],
        pppoeUsername: j['pppoe_username'],
        pppoePassword: j['pppoe_password'],
        connectionType: j['connection_type'] ?? 'fiber',
        macAddress: j['mac_address'],
        staticIp: j['static_ip'],
        boxPole: j['box_pole'],
        routerOwner: j['router_owner'] ?? 'company',
        installationFee: _num(j['installation_fee']),
        securityDeposit: _num(j['security_deposit']),
        packageId: j['package_id'],
        packageName: (j['packages'] as Map<String, dynamic>?)?['name'],
        monthlyFee: _num(j['monthly_fee']),
        connectionDate: _date(j['connection_date']),
        nextBillingDate: _date(j['next_billing_date']),
        balance: _num(j['balance']),
        isSuspended: j['is_suspended'] ?? false,
        cnicFrontPath: j['cnic_front_path'],
        cnicBackPath: j['cnic_back_path'],
        photoPath: j['photo_path'],
        notes: j['notes'],
        createdAt: DateTime.parse(j['created_at']),
      );

  /// Short identifier for lists, receipts and reminders: username, else phone.
  String get displayId => (pppoeUsername?.isNotEmpty ?? false) ? pppoeUsername! : phone;

  /// Amount to collect on the next billing date (fee + unpaid carry-over).
  double get amountDue => monthlyFee + balance;

  SubscriberStatus status(int reminderDays) => computeStatus(
        nextBillingDate: nextBillingDate,
        isSuspended: isSuspended,
        reminderDays: reminderDays,
      );
}

class Payment {
  final String id;
  final String subscriberId;
  final String? subscriberName;
  final String? subscriberUsername;
  final double amount;
  final double discount;
  final double amountDue;
  final double balanceAfter;
  final String method;
  final DateTime periodDate;
  final DateTime nextBillingDate;
  final String? note;
  final DateTime paidAt;

  const Payment({
    required this.id, required this.subscriberId, this.subscriberName, this.subscriberUsername,
    required this.amount, required this.discount, required this.amountDue, required this.balanceAfter,
    required this.method, required this.periodDate, required this.nextBillingDate, this.note,
    required this.paidAt,
  });

  factory Payment.fromJson(Map<String, dynamic> j) {
    final sub = j['subscribers'] as Map<String, dynamic>?;
    return Payment(
      id: j['id'],
      subscriberId: j['subscriber_id'],
      subscriberName: sub?['full_name'],
      subscriberUsername: sub?['pppoe_username'],
      amount: _num(j['amount']),
      discount: _num(j['discount']),
      amountDue: _num(j['amount_due']),
      balanceAfter: _num(j['balance_after']),
      method: j['method'],
      periodDate: _date(j['period_date']),
      nextBillingDate: _date(j['next_billing_date']),
      note: j['note'],
      paidAt: DateTime.parse(j['paid_at']),
    );
  }
}

class SmsTemplate {
  final String id;
  final String title;
  final String body;
  const SmsTemplate({required this.id, required this.title, required this.body});

  factory SmsTemplate.fromJson(Map<String, dynamic> j) =>
      SmsTemplate(id: j['id'], title: j['title'], body: j['body']);
}

const paymentMethods = {
  'cash': 'Cash',
  'jazzcash': 'JazzCash',
  'easypaisa': 'Easypaisa',
  'bank': 'Bank transfer',
};
const connectionTypes = {'fiber': 'Fiber / FTTH', 'wireless': 'Wireless', 'cable': 'Cable'};
