import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App languages. Urdu is right-to-left; Roman Urdu is Urdu in Latin script (LTR).
enum AppLang {
  en('English', 'English'),
  ur('اردو', 'Urdu'),
  roman('Roman Urdu', 'Roman Urdu');

  const AppLang(this.nativeName, this.englishName);
  final String nativeName, englishName;

  /// Locale for Flutter's built-in widgets (date pickers, text direction).
  Locale get locale => this == AppLang.ur ? const Locale('ur') : const Locale('en');
}

// ───────────── Persisted language choice ─────────────

const _prefKey = 'app_lang';

/// Overridden in main() with the value loaded from SharedPreferences.
final sharedPrefsProvider = Provider<SharedPreferences>((_) => throw UnimplementedError());

class LanguageNotifier extends Notifier<AppLang> {
  @override
  AppLang build() {
    final saved = ref.read(sharedPrefsProvider).getString(_prefKey);
    return AppLang.values.firstWhere((l) => l.name == saved, orElse: () => AppLang.en);
  }

  void set(AppLang lang) {
    state = lang;
    ref.read(sharedPrefsProvider).setString(_prefKey, lang.name);
  }
}

final languageProvider = NotifierProvider<LanguageNotifier, AppLang>(LanguageNotifier.new);
final trProvider = Provider<Tr>((ref) => Tr(ref.watch(languageProvider)));

// ───────────── Access from widgets: context.t.save ─────────────

class TrScope extends InheritedWidget {
  const TrScope({super.key, required this.tr, required super.child});
  final Tr tr;

  @override
  bool updateShouldNotify(TrScope old) => old.tr.lang != tr.lang;
}

extension TrContext on BuildContext {
  Tr get t => dependOnInheritedWidgetOfExactType<TrScope>()?.tr ?? const Tr(AppLang.en);
}

// ───────────── Strings ─────────────

class Tr {
  const Tr(this.lang);
  final AppLang lang;

  String _(String en, String ur, String roman) => switch (lang) {
        AppLang.en => en,
        AppLang.ur => ur,
        AppLang.roman => roman,
      };

  // Common
  String get save => _('Save', 'محفوظ کریں', 'Save karein');
  String get cancel => _('Cancel', 'منسوخ', 'Cancel');
  String get delete => _('Delete', 'حذف کریں', 'Delete karein');
  String get edit => _('Edit', 'ترمیم', 'Edit');
  String get add => _('Add', 'شامل کریں', 'Add karein');
  String get next => _('Next', 'آگے', 'Aage');
  String get back => _('Back', 'پیچھے', 'Peeche');
  String get retry => _('Retry', 'دوبارہ کوشش کریں', 'Dobara koshish karein');
  String get required => _('Required', 'ضروری ہے', 'Zaroori hai');
  String get rsPrefix => _('Rs ', 'روپے ', 'Rs ');
  String failed(Object e) => _('Failed: $e', 'ناکام: $e', 'Nakaam: $e');

  // Language
  String get language => _('Language', 'زبان', 'Zubaan');

  // Navigation
  String get dashboard => _('Dashboard', 'ڈیش بورڈ', 'Dashboard');
  String get users => _('Users', 'صارفین', 'Users');
  String get ledger => _('Ledger', 'کھاتہ', 'Khata');
  String get settings => _('Settings', 'ترتیبات', 'Settings');
  String get addNewUser => _('Add new user', 'نیا صارف شامل کریں', 'Naya user add karein');

  // Login
  String get appTitle => _('Internet Users Manager', 'انٹرنیٹ صارفین مینیجر', 'Internet Users Manager');
  String get createOwnerAccount => _('Create owner account', 'مالک کا اکاؤنٹ بنائیں', 'Owner ka account banayein');
  String get signInToContinue => _('Sign in to continue', 'جاری رکھنے کے لیے سائن اِن کریں', 'Aage barhne ke liye sign in karein');
  String get email => _('Email', 'ای میل', 'Email');
  String get enterValidEmail => _('Enter a valid email', 'درست ای میل درج کریں', 'Sahi email likhein');
  String get password => _('Password', 'پاس ورڈ', 'Password');
  String get min6Chars => _('At least 6 characters', 'کم از کم 6 حروف', 'Kam az kam 6 huroof');
  String get createAccount => _('Create account', 'اکاؤنٹ بنائیں', 'Account banayein');
  String get signIn => _('Sign in', 'سائن اِن', 'Sign in');
  String get haveAccount => _('Have an account? Sign in', 'اکاؤنٹ موجود ہے؟ سائن اِن کریں', 'Account hai? Sign in karein');
  String get newHere => _('New here? Create account', 'نئے ہیں؟ اکاؤنٹ بنائیں', 'Naye hain? Account banayein');
  String get accountCreatedConfirm => _('Account created. Check your email to confirm, then sign in.',
      'اکاؤنٹ بن گیا۔ ای میل سے تصدیق کریں، پھر سائن اِن کریں۔',
      'Account ban gaya. Email se tasdeeq karein, phir sign in karein.');

  // Status
  String get statusActive => _('Active', 'فعال', 'Active');
  String get statusDueSoon => _('Due soon', 'جلد واجب', 'Jald due');
  String get statusExpired => _('Expired', 'میعاد ختم', 'Expired');
  String get statusSuspended => _('Suspended', 'معطل', 'Band');

  // Dashboard
  String get greeting => _('Assalam o Alaikum 👋', 'السلام علیکم 👋', 'Assalam o Alaikum 👋');
  String get totalUsers => _('Total users', 'کل صارفین', 'Kul users');
  String get billsToCollect => _('Bills to collect', 'وصول کرنے والے بل', 'Wasool karne wale bill');
  String get noBillsDue => _('🎉 No bills due right now', '🎉 ابھی کوئی بل واجب نہیں', '🎉 Abhi koi bill due nahi');
  String get collect => _('Collect', 'وصول کریں', 'Wasool karein');
  String get collectedThisMonth => _('Collected this month', 'اس ماہ وصول ہوا', 'Is mahine wasool hua');
  String percentCollected(int p) => _('$p% collected', '$p% وصول', '$p% wasool');
  String get stillToCollect => _('Still to collect  ', 'باقی وصولی  ', 'Baqi wasooli  ');
  String get dueToday => _('Due today', 'آج واجب', 'Aaj due');
  String dueInDays(int d) => _('Due in $d day${d == 1 ? '' : 's'}', '$d دن میں واجب', '$d din mein due');
  String overdueDays(int d) => _('Overdue $d day${d == 1 ? '' : 's'}', '$d دن سے بقایا', '$d din se baqaya');

  // Users list
  String get allUsers => _('All users', 'تمام صارفین', 'Tamam users');
  String get searchHint =>
      _('Search name, phone, CNIC, username, area', 'نام، فون، شناختی کارڈ، یوزرنیم، علاقہ تلاش کریں', 'Naam, phone, CNIC, username, area talash karein');
  String get all => _('All', 'سب', 'Sab');
  String get noUsersYet => _('No users yet. Tap + to add one.', 'ابھی کوئی صارف نہیں۔ + دبا کر شامل کریں۔', 'Abhi koi user nahi. + daba kar add karein.');
  String get noMatches => _('No matches', 'کوئی نتیجہ نہیں', 'Koi natija nahi');
  String get noPackage => _('No package', 'کوئی پیکج نہیں', 'Koi package nahi');
  String billOn(String date, String amount) => _('Bill: $date • $amount', 'بل: $date • $amount', 'Bill: $date • $amount');

  // User detail
  String get reactivate => _('Reactivate', 'دوبارہ فعال کریں', 'Dobara chalu karein');
  String get suspendConnection => _('Suspend connection', 'کنکشن معطل کریں', 'Connection band karein');
  String get deleteUser => _('Delete user', 'صارف حذف کریں', 'User delete karein');
  String get deleteUserQ => _('Delete user?', 'صارف حذف کریں؟', 'User delete karein?');
  String deleteUserBody(String name) => _(
      '$name and all their payment history and documents will be permanently deleted.',
      '$name اور ان کی تمام ادائیگیوں کی تفصیل اور دستاویزات ہمیشہ کے لیے حذف ہو جائیں گی۔',
      '$name aur un ki tamam payment history aur documents hamesha ke liye delete ho jayenge.');
  String collectAmount(String a) => _('Collect $a', '$a وصول کریں', '$a wasool karein');
  String nextBill(String d) => _('Next bill: $d', 'اگلا بل: $d', 'Agla bill: $d');
  String includesBalance(String a) => _('Includes previous balance $a', 'پچھلا بقایا $a شامل ہے', 'Pichla baqaya $a shamil hai');
  String get call => _('Call', 'کال', 'Call');
  String get callUnavailable => _('Calling is not available on this device', 'اس ڈیوائس پر کال کی سہولت موجود نہیں', 'Is device par call ki sahulat nahi');
  String get whatsappReminder => _('WhatsApp reminder', 'واٹس ایپ یاددہانی', 'WhatsApp yaad-dihani');
  String get sms => _('SMS', 'ایس ایم ایس', 'SMS');
  String get personal => _('Personal', 'ذاتی معلومات', 'Zaati maloomat');
  String get fatherHusband => _('Father/Husband', 'والد/شوہر', 'Walid/Shohar');
  String get cnic => _('CNIC', 'شناختی کارڈ', 'CNIC');
  String get phone => _('Phone', 'فون', 'Phone');
  String get altPhone => _('Alt. phone', 'متبادل فون', 'Doosra phone');
  String get address => _('Address', 'پتہ', 'Pata');
  String get connection => _('Connection', 'کنکشن', 'Connection');
  String get username => _('Username', 'یوزرنیم', 'Username');
  String get type => _('Type', 'قسم', 'Qism');
  String get package => _('Package', 'پیکج', 'Package');
  String get monthlyFee => _('Monthly fee', 'ماہانہ فیس', 'Mahana fees');
  String get connectedOn => _('Connected on', 'کنکشن کی تاریخ', 'Connection ki tareekh');
  String get mac => _('MAC', 'MAC', 'MAC');
  String get staticIp => _('Static IP', 'سٹیٹک آئی پی', 'Static IP');
  String get boxPole => _('Box / pole', 'باکس / پول', 'Box / pole');
  String get router => _('Router', 'راؤٹر', 'Router');
  String get companyOwned => _('Company-owned', 'کمپنی کا', 'Company ka');
  String get customerOwned => _('Customer-owned', 'گاہک کا', 'Customer ka');
  String get installationFee => _('Installation fee', 'تنصیب فیس', 'Installation fees');
  String get securityDeposit => _('Security deposit', 'سیکیورٹی ڈپازٹ', 'Security deposit');
  String get notes => _('Notes', 'نوٹس', 'Notes');
  String get documents => _('Documents', 'دستاویزات', 'Documents');
  String get cnicFront => _('CNIC front', 'شناختی کارڈ (سامنے)', 'CNIC (samne)');
  String get cnicBack => _('CNIC back', 'شناختی کارڈ (پیچھے)', 'CNIC (peeche)');
  String get photo => _('Photo', 'تصویر', 'Tasveer');
  String get paymentHistory => _('Payment history', 'ادائیگیوں کی تفصیل', 'Payment history');
  String get noPaymentsYet => _('No payments yet', 'ابھی کوئی ادائیگی نہیں', 'Abhi koi payment nahi');
  String forBill(String d) => _('For bill $d', 'بل برائے $d', 'Bill $d ke liye');
  String balance(String a) => _('Balance $a', 'بقایا $a', 'Baqaya $a');
  String get shareReceipt => _('Share receipt', 'رسید بھیجیں', 'Raseed bhejein');
  String copied(String what) => _('$what copied', '$what کاپی ہو گیا', '$what copy ho gaya');

  /// Message sent to the customer on WhatsApp / SMS.
  String reminderMessage({required String name, required String amount, String? username, required String date, required String company}) =>
      _(
        'Assalam o Alaikum $name, your internet bill of $amount${username != null ? ' (username: $username)' : ''} is due on $date. Please pay on time to avoid disconnection. – $company',
        'السلام علیکم $name، آپ کا انٹرنیٹ بل $amount${username != null ? ' (یوزرنیم: $username)' : ''} مورخہ $date کو واجب الادا ہے۔ کنکشن منقطع ہونے سے بچنے کے لیے بروقت ادائیگی کریں۔ – $company',
        'Assalam o Alaikum $name, aap ka internet bill $amount${username != null ? ' (username: $username)' : ''} $date ko due hai. Connection band hone se bachne ke liye waqt par payment karein. – $company',
      );

  // Collect payment
  String get collectBill => _('Collect bill', 'بل وصول کریں', 'Bill wasool karein');
  String get previousBalance => _('Previous balance', 'پچھلا بقایا', 'Pichla baqaya');
  String get totalDue => _('Total due', 'کل واجب الادا', 'Kul due');
  String get billDate => _('Bill date', 'بل کی تاریخ', 'Bill ki tareekh');
  String get amountReceived => _('Amount received', 'وصول شدہ رقم', 'Wasool shuda raqam');
  String get discount => _('Discount', 'رعایت', 'Discount');
  String get noteOptional => _('Note (optional)', 'نوٹ (اختیاری)', 'Note (optional)');
  String get remainingBalance => _('Remaining balance', 'باقی بقایا', 'Baqi baqaya');
  String get nextBillingDate => _('Next billing date', 'اگلی بل کی تاریخ', 'Agle bill ki tareekh');
  String get saveReceipt => _('Save + receipt', 'محفوظ + رسید', 'Save + raseed');
  String collectedFrom(String amount, String name) =>
      _('$amount collected from $name', '$name سے $amount وصول ہو گئے', '$name se $amount wasool ho gaye');

  String method(String key) => switch (key) {
        'cash' => _('Cash', 'نقد', 'Cash'),
        'jazzcash' => 'JazzCash',
        'easypaisa' => 'Easypaisa',
        'bank' => _('Bank transfer', 'بینک ٹرانسفر', 'Bank transfer'),
        _ => key,
      };

  String connType(String key) => switch (key) {
        'fiber' => _('Fiber / FTTH', 'فائبر / FTTH', 'Fiber / FTTH'),
        'wireless' => _('Wireless', 'وائرلیس', 'Wireless'),
        'cable' => _('Cable', 'کیبل', 'Cable'),
        _ => key,
      };

  // User form
  String get editUser => _('Edit user', 'صارف میں ترمیم', 'User edit karein');
  String get camera => _('Camera', 'کیمرہ', 'Camera');
  String get gallery => _('Gallery', 'گیلری', 'Gallery');
  String get userUpdated => _('User updated', 'صارف اپڈیٹ ہو گیا', 'User update ho gaya');
  String userAdded(String d) => _('User added • first bill $d', 'صارف شامل ہو گیا • پہلا بل $d', 'User add ho gaya • pehla bill $d');
  String get cnicExists => _('A user with this CNIC already exists', 'اس شناختی کارڈ کا صارف پہلے سے موجود ہے', 'Is CNIC ka user pehle se mojood hai');
  String get usernameTaken => _('This username is already taken', 'یہ یوزرنیم پہلے سے استعمال میں ہے', 'Yeh username pehle se istemal mein hai');
  String get saveChanges => _('Save changes', 'تبدیلیاں محفوظ کریں', 'Tabdeeliyan save karein');
  String get createUser => _('Create user', 'صارف بنائیں', 'User banayein');
  String get personalDetails => _('Personal details', 'ذاتی معلومات', 'Zaati maloomat');
  String get cnicAndPhoto => _('CNIC & photo', 'شناختی کارڈ اور تصویر', 'CNIC aur tasveer');
  String get optionalSkip => _('Optional – tap Next to skip', 'اختیاری – چھوڑنے کے لیے آگے دبائیں', 'Optional – chorne ke liye Aage dabayein');
  String get packageBilling => _('Package & billing', 'پیکج اور بلنگ', 'Package aur billing');
  String get fullNameReq => _('Full name *', 'پورا نام *', 'Poora naam *');
  String get fatherHusbandName => _('Father / husband name', 'والد / شوہر کا نام', 'Walid / shohar ka naam');
  String get cnicReq => _('CNIC *', 'شناختی کارڈ نمبر *', 'CNIC *');
  String get cnicFormat => _('Format: 12345-1234567-1', 'طریقہ: 12345-1234567-1', 'Format: 12345-1234567-1');
  String get mobileReq => _('Mobile number *', 'موبائل نمبر *', 'Mobile number *');
  String get mobileFormat => _('Format: 03XX-XXXXXXX', 'طریقہ: 03XX-XXXXXXX', 'Format: 03XX-XXXXXXX');
  String get onWhatsapp => _('Number is on WhatsApp', 'نمبر واٹس ایپ پر ہے', 'Number WhatsApp par hai');
  String get alternateNumber => _('Alternate number', 'متبادل نمبر', 'Doosra number');
  String get houseStreet => _('House / street', 'مکان / گلی', 'Makan / gali');
  String get areaSector => _('Area / sector', 'علاقہ / سیکٹر', 'Ilaqa / sector');
  String get city => _('City', 'شہر', 'Shehar');
  String get customerPhotoOpt => _('Customer photo (optional)', 'گاہک کی تصویر (اختیاری)', 'Customer ki tasveer (optional)');
  String uploadedTapReplace(String label) =>
      _('$label (uploaded – tap to replace)', '$label (اپلوڈ شدہ – تبدیل کرنے کے لیے دبائیں)', '$label (upload ho chuki – badalne ke liye dabayein)');
  String get pppoeUsername => _('PPPoE username', 'PPPoE یوزرنیم', 'PPPoE username');
  String get pppoePassword => _('PPPoE password', 'PPPoE پاس ورڈ', 'PPPoE password');
  String get connectionType => _('Connection type', 'کنکشن کی قسم', 'Connection ki qism');
  String get routerMac => _('Router/ONU MAC', 'راؤٹر/ONU MAC', 'Router/ONU MAC');
  String get boxPoleSplitter => _('Box / pole / splitter', 'باکس / پول / سپلٹر', 'Box / pole / splitter');
  String get companyRouter => _('Company router', 'کمپنی کا راؤٹر', 'Company ka router');
  String get customerRouter => _('Customer router', 'گاہک کا راؤٹر', 'Customer ka router');
  String get noPackagesYet => _('No packages yet', 'ابھی کوئی پیکج نہیں', 'Abhi koi package nahi');
  String get createPackagesHint => _('Create packages in Settings → Packages, or just enter the fee below.',
      'ترتیبات ← پیکجز میں پیکج بنائیں، یا نیچے فیس درج کریں۔',
      'Settings → Packages mein package banayein, ya neeche fees likh dein.');
  String get internetPackage => _('Internet package', 'انٹرنیٹ پیکج', 'Internet package');
  String get monthlyFeeReq => _('Monthly fee *', 'ماہانہ فیس *', 'Mahana fees *');
  String get connectionStartDate => _('Connection start date', 'کنکشن شروع ہونے کی تاریخ', 'Connection shuru hone ki tareekh');
  String get autoPlusMonth => _('  (auto: +1 month)', '  (خودکار: +1 مہینہ)', '  (auto: +1 mahina)');

  // Ledger
  String get presetToday => _('Today', 'آج', 'Aaj');
  String get presetThisMonth => _('This month', 'اس ماہ', 'Is mahine');
  String get presetLastMonth => _('Last month', 'پچھلا ماہ', 'Pichla mahina');
  String get presetThisYear => _('This year', 'اس سال', 'Is saal');
  String get presetCustom => _('Custom', 'مخصوص', 'Custom');
  String exportFailed(Object e) => _('Export failed: $e', 'ایکسپورٹ ناکام: $e', 'Export nakaam: $e');
  String get exportReport => _('Export report', 'رپورٹ ایکسپورٹ کریں', 'Report export karein');
  String get exportPdf => _('Export PDF', 'PDF ایکسپورٹ', 'PDF export');
  String get exportExcel => _('Export Excel', 'Excel ایکسپورٹ', 'Excel export');
  String get totalConnections => _('Total connections', 'کل کنکشنز', 'Kul connections');
  String get receivablePeriod => _('Receivable (period)', 'قابلِ وصول (مدت)', 'Qabil-e-wasool (muddat)');
  String receivedPayments(int n) => _('Received ($n payments)', 'وصول شدہ ($n ادائیگیاں)', 'Wasool shuda ($n payments)');
  String get outstandingOverdue => _('Outstanding (overdue now)', 'بقایا (اب واجب)', 'Baqaya (ab due)');
  String discountsGiven(String a) => _('Discounts given: $a', 'دی گئی رعایت: $a', 'Di gayi discount: $a');
  String get transactions => _('Transactions', 'لین دین', 'Len-den');
  String get noPaymentsPeriod => _('No payments in this period', 'اس مدت میں کوئی ادائیگی نہیں', 'Is muddat mein koi payment nahi');
  String get deletedUser => _('Deleted user', 'حذف شدہ صارف', 'Delete shuda user');
  String balShort(String a) => _('bal $a', 'بقایا $a', 'baqaya $a');

  // Settings
  String get companyDetails => _('Company details', 'کمپنی کی تفصیلات', 'Company ki tafseelat');
  String get internetPackages => _('Internet packages', 'انٹرنیٹ پیکجز', 'Internet packages');
  String get speedsPrices => _('Speeds and monthly prices', 'رفتار اور ماہانہ قیمتیں', 'Speed aur mahana qeematein');
  String get remindBefore => _('Remind me before billing date', 'بل کی تاریخ سے پہلے یاد دلائیں', 'Bill ki tareekh se pehle yaad dilayein');
  String get onlyOnDueDay => _('Only on the due day', 'صرف واجب الادا دن پر', 'Sirf due wale din');
  String daysBeforeAndDue(int d) =>
      _('$d day(s) before + on the due day', '$d دن پہلے + واجب الادا دن پر', '$d din pehle + due wale din');
  String get signedInAs => _('Signed in as', 'سائن اِن بطور', 'Sign in bator');
  String get signOut => _('Sign out', 'سائن آؤٹ', 'Sign out');
  String get companyName => _('Company name', 'کمپنی کا نام', 'Company ka naam');
  String get shownOnReceipts => _('Shown on receipts and reports.', 'رسیدوں اور رپورٹس پر دکھایا جاتا ہے۔', 'Raseedon aur reports par dikhaya jata hai.');

  // Calendar
  String get calendar => _('Calendar', 'کیلنڈر', 'Calendar');
  String get calOverdue => _('Overdue', 'بقایا', 'Baqaya');
  String get calDue => _('Due', 'واجب', 'Due');
  String get calUpcoming => _('Upcoming', 'آنے والے', 'Aane wale');
  String get calPaid => _('Collected', 'وصول شدہ', 'Wasool shuda');
  String get toCollect => _('To collect', 'وصول کرنا ہے', 'Wasool karna hai');
  String get collected => _('Collected', 'وصول شدہ', 'Wasool shuda');
  String get nothingThisDay => _('Nothing scheduled on this day', 'اس دن کچھ مقرر نہیں', 'Is din kuch nahi');

  // SMS templates
  String get smsTemplates => _('SMS templates', 'ایس ایم ایس ٹیمپلیٹس', 'SMS templates');
  String get smsTemplatesHint => _('Write the messages you send to customers', 'گاہکوں کو بھیجے جانے والے پیغامات لکھیں', 'Customers ko bhejne wale messages likhein');
  String get newTemplate => _('New template', 'نیا ٹیمپلیٹ', 'Naya template');
  String get editTemplate => _('Edit template', 'ٹیمپلیٹ میں ترمیم', 'Template edit karein');
  String get templateName => _('Template name', 'ٹیمپلیٹ کا نام', 'Template ka naam');
  String get templateNameHint => _('e.g. Bill reminder', 'مثلاً بل کی یاددہانی', 'Maslan Bill reminder');
  String get message => _('Message', 'پیغام', 'Message');
  String get insertDetails => _('Tap to insert customer details', 'گاہک کی تفصیل شامل کرنے کے لیے دبائیں', 'Customer ki detail daalne ke liye dabayein');
  String get preview => _('Preview', 'پیش نظارہ', 'Preview');
  String get previewNote => _('Example using a sample customer', 'ایک مثالی گاہک کے ساتھ نمونہ', 'Ek misaali customer ke sath namoona');
  String get noTemplates => _('No templates yet.\nThe default bill reminder will be used until you create one.',
      'ابھی کوئی ٹیمپلیٹ نہیں۔\nجب تک آپ نیا نہ بنائیں، پہلے سے موجود بل یاددہانی استعمال ہوگی۔',
      'Abhi koi template nahi.\nJab tak aap naya na banayein, default bill reminder istemal hoga.');
  String get deleteTemplateQ => _('Delete template?', 'ٹیمپلیٹ حذف کریں؟', 'Template delete karein?');
  String get chooseTemplate => _('Choose a message', 'پیغام منتخب کریں', 'Message chunein');
  String get defaultReminder => _('Default bill reminder', 'پہلے سے موجود بل یاددہانی', 'Default bill reminder');
  String get useDefaultText => _('Start from default reminder', 'پہلے سے موجود یاددہانی سے شروع کریں', 'Default reminder se shuru karein');
  String characters(int n, int parts) =>
      _('$n characters • $parts SMS', '$n حروف • $parts ایس ایم ایس', '$n huroof • $parts SMS');

  String placeholderLabel(String key) => switch (key) {
        'name' => _('Name', 'نام', 'Naam'),
        'amount' => _('Amount due', 'واجب رقم', 'Due raqam'),
        'date' => _('Bill date', 'بل کی تاریخ', 'Bill ki tareekh'),
        'fee' => _('Monthly fee', 'ماہانہ فیس', 'Mahana fees'),
        'balance' => _('Balance', 'بقایا', 'Baqaya'),
        'package' => _('Package', 'پیکج', 'Package'),
        'username' => _('Username', 'یوزرنیم', 'Username'),
        'phone' => _('Phone', 'فون', 'Phone'),
        'company' => _('Company', 'کمپنی', 'Company'),
        _ => key,
      };

  /// Default reminder written with placeholders, used to pre-fill a new template.
  String get defaultTemplateBody => _(
        'Assalam o Alaikum {name}, your internet bill of {amount} is due on {date}. Please pay on time to avoid disconnection. – {company}',
        'السلام علیکم {name}، آپ کا انٹرنیٹ بل {amount} مورخہ {date} کو واجب الادا ہے۔ کنکشن منقطع ہونے سے بچنے کے لیے بروقت ادائیگی کریں۔ – {company}',
        'Assalam o Alaikum {name}, aap ka internet bill {amount} {date} ko due hai. Connection band hone se bachne ke liye waqt par payment karein. – {company}',
      );

  // Packages
  String get newPackage => _('New package', 'نیا پیکج', 'Naya package');
  String get editPackage => _('Edit package', 'پیکج میں ترمیم', 'Package edit karein');
  String get noPackagesExample => _('No packages yet.\nExample: "Basic 10 Mbps – Rs 2,500"',
      'ابھی کوئی پیکج نہیں۔\nمثال: "Basic 10 Mbps – Rs 2,500"', 'Abhi koi package nahi.\nMisaal: "Basic 10 Mbps – Rs 2,500"');
  String get name => _('Name', 'نام', 'Naam');
  String get nameHint => _('e.g. Basic', 'مثلاً Basic', 'Maslan Basic');
  String get speed => _('Speed', 'رفتار', 'Speed');
  String get monthlyPrice => _('Monthly price', 'ماہانہ قیمت', 'Mahana qeemat');
  String get inactive => _('inactive', 'غیر فعال', 'band');

  // Notifications
  String notifSingle(String name, String amount, bool today, String date) => today
      ? _('$name: $amount due today', '$name: $amount آج واجب', '$name: $amount aaj due')
      : _('$name: $amount due on $date', '$name: $amount بتاریخ $date واجب', '$name: $amount $date ko due');
  String notifMany(int n, String total) => _('$n bills to collect – $total', '$n بل وصول کرنے ہیں – $total', '$n bill wasool karne hain – $total');
  String get notifDueToday => _('Due today:', 'آج واجب:', 'Aaj due:');
  String notifDueIn(int d) => _('Due in $d day${d == 1 ? '' : 's'}:', '$d دن میں واجب:', '$d din mein due:');
}
