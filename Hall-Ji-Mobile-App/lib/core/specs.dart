import 'package:flutter/material.dart';

import 'app_state.dart';
import 'db.dart';
import 'perms.dart';
import 'store.dart';
import 'util.dart';
import '../widgets.dart';

// ====================================================================== record types
const tUnit = 'unit'; // branch / department: the scope a person is assigned to
const tHall = 'hall';
const tEnquiry = 'enquiry';
const tBooking = 'booking';
const tService = 'service';
const tPayment = 'payment';
const tAudit = 'audit';
const tSettings = 'settings';
const entityTypes = {tUnit, tHall, tEnquiry, tBooking, tService, tPayment, tAudit, tSettings};
/// Types where the newest write simply wins (no conflict dialog).
const lastWriterWinsTypes = {tAudit, tSettings};
/// Types that must reach a new device before the records that refer to them.
const syncFirstTypes = {tUnit, tHall, tBooking};

// ====================================================================== field model
enum FT { text, multiline, number, money, date, time, choice, ref, multiref, flag, phone, email }

class Fld {
  final String key, label;
  final FT t;
  final List<String> opts;
  final String? ref; // record type this field points to
  final bool req;
  final String? hint;
  final String? def;
  const Fld(this.key, this.label, this.t, {this.opts = const [], this.ref, this.req = false, this.hint, this.def});
}

/// A one-tap workflow button on a record (Approve, Resolve, Check out ...): sets fields and saves.
class RecAction {
  final String label;
  final IconData icon;
  final Set<String>? roles; // null = anyone who may edit the record
  final bool Function(Rec) visible;
  final Map<String, dynamic> Function(Rec) apply;
  final String? confirm;
  const RecAction(this.label, this.icon, this.visible, this.apply, {this.roles, this.confirm});
}

/// Records of another type that point to this one (replies of a ticket, movements of an item ...), shown on the detail screen.
class ChildDef {
  final String type, refKey, label;
  const ChildDef(this.type, this.refKey, this.label);
}

typedef SpecBefore = Future<Map<String, dynamic>?> Function(Map<String, dynamic> data, Rec? existing);
typedef SpecAfter = Future<void> Function(Rec rec);

/// 0 = none, 1 = fine (green), 2 = soon (orange), 3 = overdue / expired (light red).
Color? alertTint(int level) => switch (level) { 3 => const Color(0xFFFFDADA), 2 => const Color(0xFFFFE8CC), 1 => const Color(0xFFDDF3E1), _ => null };
Color alertColor(int level) => switch (level) { 3 => const Color(0xFFE5484D), 2 => const Color(0xFFF08A24), _ => const Color(0xFF2EA66B) };

class Spec {
  final String type, title, plural;
  final IconData icon;
  final Color color;
  final List<Fld> fields;
  final String Function(Rec) titleOf;
  final String Function(Rec) subtitleOf;
  final String? statusKey; // field shown as a coloured chip
  final String? numberPrefix; // e.g. 'TKT' -> TKT-2026-001 in field `no`
  final String? dateKey; // used to sort
  final bool descending;
  final int Function(Rec)? alert; // colour coding of a row (see alertTint)
  final List<RecAction> actions;
  final List<ChildDef> children;
  final SpecBefore? beforeSave;
  final SpecAfter? afterSave;
  final int? alertRecent; // the Alerts screen only lists records of the last N days (history types)
  final String? privType; // (not used by the generated apps)
  final List<Fld> privFields;
  const Spec({
    required this.type, required this.title, required this.plural, required this.icon, required this.color, required this.fields,
    required this.titleOf, required this.subtitleOf, this.statusKey, this.numberPrefix, this.dateKey, this.descending = false,
    this.alert, this.actions = const [], this.children = const [], this.beforeSave, this.afterSave, this.alertRecent, this.privType, this.privFields = const [],
  });

  Fld? field(String k) {
    for (final f in [...fields, ...privFields]) {
      if (f.key == k) return f;
    }
    return null;
  }
}

String _s(Rec r, String k) => r.s(k);

/// 1234567.5 -> "12,34,567.50" (Indian digit grouping).
String money(num v) {
  final neg = v < 0;
  final parts = v.abs().toStringAsFixed(2).split('.');
  var i = parts[0];
  if (i.length > 3) {
    final last3 = i.substring(i.length - 3);
    var rest = i.substring(0, i.length - 3);
    final g = <String>[];
    while (rest.length > 2) {
      g.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) g.insert(0, rest);
    i = '${g.join(',')},$last3';
  }
  return '${neg ? '-' : ''}$i.${parts[1]}';
}

/// Colour of a status chip.
Color statusColor(String s) {
  const green = {'Active', 'Approved', 'Completed', 'Resolved', 'Closed', 'Done', 'Present', 'Received', 'Valid', 'Delivered', 'Paid', 'Available', 'Verified', 'Passed', 'Fixed'};
  const orange = {'Pending', 'Planned', 'Requested', 'Submitted', 'New', 'Open', 'In progress', 'In Progress', 'On hold', 'On Hold', 'Assigned', 'Waiting', 'Late', 'Half day', 'Draft', 'Scheduled', 'Due soon', 'Low stock'};
  const red = {'Rejected', 'Cancelled', 'Inactive', 'Absent', 'Overdue', 'Expired', 'Breached', 'Urgent', 'Failed', 'Out of stock', 'Suspended'};
  if (green.contains(s)) return const Color(0xFF2E9E5B);
  if (orange.contains(s)) return const Color(0xFFE08A00);
  if (red.contains(s)) return const Color(0xFFD64545);
  return const Color(0xFF3F7FEA);
}

double num_(Rec r, String k) => double.tryParse(r.s(k)) ?? 0;
String _joinNonEmpty(Iterable<String> a, [String sep = ' · ']) => a.where((x) => x.trim().isNotEmpty).join(sep);
int daysTo(String? date) {
  final d = parseDate(date);
  return d == null ? 99999 : d.difference(today()).inDays;
}
/// Light red when the date has passed, orange when it is within [soon] days, green otherwise (0 when there is no date).
int dateAlert(String? date, [int soon = 10]) {
  if (date == null || date.isEmpty) return 0;
  final n = daysTo(date);
  return n < 0 ? 3 : (n <= soon ? 2 : 1);
}

// ====================================================================== choices
const acTypes = ['AC', 'Non-AC'];
const hallStatuses = ['Active', 'Closed'];
const sessions = ['Morning', 'Evening', 'Full day'];
const functions = ['Wedding', 'Reception', 'Engagement', 'Birthday', 'Corporate', 'Other'];
const packages = ['Hall only', 'Basic', 'Standard', 'Premium'];
const enqStatuses = ['New', 'Quoted', 'Converted', 'Lost'];
const bookStatuses = ['Tentative', 'Confirmed', 'Completed', 'Cancelled'];
const serviceKinds = ['Catering', 'Decoration', 'Sound', 'Generator', 'Extra rooms', 'Other'];
const payKinds = ['Advance', 'Instalment', 'Balance', 'Deposit', 'Refund'];
const modes = ['Cash', 'UPI', 'Cheque', 'Bank transfer', 'Card'];

final specUnit = Spec(
  type: tUnit, title: 'Branch', plural: 'Branches', icon: Icons.apartment_rounded, color: const Color(0xFF8B6CF0),
  fields: const [
    Fld('name', 'Name', FT.text, req: true),
    Fld('code', 'Code', FT.text),
    Fld('address', 'Address / location', FT.multiline),
    Fld('head', 'Head / in-charge', FT.text),
  ],
  titleOf: (r) => _s(r, 'name'), subtitleOf: (r) => _joinNonEmpty([_s(r, 'code'), _s(r, 'head')]),
);

final specHall = Spec(
  type: tHall, title: 'Hall', plural: 'Halls and rates', icon: Icons.celebration_rounded, color: const Color(0xFF8B6CF0),
  fields: [
    Fld('name', 'Hall name', FT.text, req: true),
    Fld('capacity', 'Capacity (guests)', FT.number, req: true),
    Fld('acType', 'AC type', FT.choice, opts: acTypes, def: 'AC'),
    Fld('rooms', 'Rooms available', FT.number),
    Fld('morningRate', 'Morning rent', FT.money),
    Fld('eveningRate', 'Evening rent', FT.money),
    Fld('fullRate', 'Full day rent', FT.money, req: true),
    Fld('status', 'Status', FT.choice, opts: hallStatuses, def: 'Active'),
    Fld('unitId', 'Branch', FT.ref, ref: tUnit),
  ],
  titleOf: (r) => r.s('name'),
  subtitleOf: (r) => _joinNonEmpty([r.s('acType'), r.s('capacity') + ' guests', 'full day ' + money(num_(r, 'fullRate')), r.s('status')]),
  statusKey: 'status',
  alert: (r) => r.s('status') == 'Closed' ? 3 : 0,
  children: [ChildDef(tBooking, 'hallId', 'Bookings')],
);

final specEnquiry = Spec(
  type: tEnquiry, title: 'Enquiry', plural: 'Enquiries', icon: Icons.help_outline_rounded, color: const Color(0xFFF08A24),
  fields: [
    Fld('customer', 'Customer', FT.text, req: true),
    Fld('mobile', 'Mobile', FT.phone, req: true),
    Fld('function', 'Function', FT.choice, opts: functions, def: 'Wedding'),
    Fld('dateWanted', 'Date wanted', FT.date, req: true),
    Fld('session', 'Session', FT.choice, opts: sessions, def: 'Full day'),
    Fld('hallId', 'Hall', FT.ref, ref: tHall),
    Fld('guests', 'Guests expected', FT.number),
    Fld('quote', 'Quote given', FT.money),
    Fld('followUp', 'Follow-up date', FT.date),
    Fld('status', 'Status', FT.choice, opts: enqStatuses, def: 'New'),
    Fld('notes', 'Notes', FT.multiline),
    Fld('unitId', 'Branch', FT.ref, ref: tUnit),
  ],
  titleOf: (r) => r.s('customer'),
  subtitleOf: (r) => _joinNonEmpty([r.s('function'), fmtDate(r.s('dateWanted')), r.s('session'), r.s('status')]),
  statusKey: 'status',
  dateKey: 'dateWanted',
  alert: (r) => enquiryAlert(r),
  beforeSave: enquiryBefore,
  actions: [
      RecAction('Quoted', Icons.request_quote_rounded, (r) => r.s('status') == 'New', (r) => {'status': 'Quoted'}, roles: {'org_admin', 'manager', 'clerk'}, ),
      RecAction('Lost', Icons.thumb_down_alt_outlined, (r) => r.s('status') == 'New' || r.s('status') == 'Quoted', (r) => {'status': 'Lost'}, roles: {'org_admin', 'manager', 'clerk'}, confirm: 'Mark this enquiry as lost?', ),
    ],
);

final specBooking = Spec(
  type: tBooking, title: 'Booking', plural: 'Bookings', icon: Icons.event_available_rounded, color: const Color(0xFF2EA66B),
  fields: [
    Fld('customer', 'Customer', FT.text, req: true),
    Fld('mobile', 'Customer mobile (logs in with this)', FT.phone, req: true),
    Fld('function', 'Function', FT.choice, opts: functions, def: 'Wedding'),
    Fld('date', 'Function date', FT.date, req: true),
    Fld('session', 'Session', FT.choice, opts: sessions, def: 'Full day'),
    Fld('hallId', 'Hall', FT.ref, ref: tHall, req: true),
    Fld('guests', 'Guests expected', FT.number),
    Fld('package', 'Package', FT.choice, opts: packages, def: 'Hall only'),
    Fld('hallRent', 'Hall rent', FT.money, hint: 'Leave empty to use the hall rate'),
    Fld('services', 'Services total', FT.money, hint: 'Worked out for you'),
    Fld('discount', 'Discount', FT.money),
    Fld('total', 'Total', FT.money, hint: 'Worked out for you'),
    Fld('paid', 'Paid so far', FT.money, hint: 'Worked out for you'),
    Fld('balance', 'Balance', FT.money, hint: 'Worked out for you'),
    Fld('status', 'Status', FT.choice, opts: bookStatuses, def: 'Tentative'),
    Fld('holdUntil', 'Hold until (tentative)', FT.date),
    Fld('notes', 'Notes', FT.multiline),
    Fld('unitId', 'Branch', FT.ref, ref: tUnit),
  ],
  titleOf: (r) => _joinNonEmpty([r.s('no'), r.s('customer')], ' - '),
  subtitleOf: (r) => _joinNonEmpty([r.s('function'), fmtDate(r.s('date')), r.s('session'), r.s('hallName'), r.s('status'), num_(r, 'balance') > 0.5 ? 'due ' + money(num_(r, 'balance')) : '']),
  statusKey: 'status',
  numberPrefix: 'HAL',
  dateKey: 'date',
  descending: true,
  alert: (r) => bookingAlert(r),
  beforeSave: bookingBefore,
  actions: [
      RecAction('Confirm', Icons.check_circle_outline, (r) => r.s('status') == 'Tentative', (r) => {'status': 'Confirmed'}, roles: {'org_admin', 'manager', 'clerk'}, confirm: 'Confirm this booking? The hold ends.', ),
      RecAction('Completed', Icons.task_alt, (r) => r.s('status') == 'Confirmed', (r) => {'status': 'Completed'}, roles: {'org_admin', 'manager', 'clerk'}, confirm: 'Function done?', ),
      RecAction('Cancel', Icons.cancel_outlined, (r) => r.s('status') == 'Tentative' || r.s('status') == 'Confirmed', (r) => {'status': 'Cancelled'}, roles: {'org_admin', 'manager', 'clerk'}, confirm: 'Cancel this booking? The date becomes free.', ),
    ],
  children: [ChildDef(tService, 'bookingId', 'Services'), ChildDef(tPayment, 'bookingId', 'Payments')],
);

final specService = Spec(
  type: tService, title: 'Service', plural: 'Catering and services', icon: Icons.restaurant_menu_rounded, color: const Color(0xFFF08A24),
  fields: [
    Fld('bookingId', 'Booking', FT.ref, ref: tBooking, req: true),
    Fld('kind', 'Type', FT.choice, opts: serviceKinds, def: 'Catering'),
    Fld('vendor', 'Caterer / vendor', FT.text),
    Fld('description', 'Menu / details', FT.multiline),
    Fld('amount', 'Amount', FT.money, req: true),
    Fld('unitId', 'Branch', FT.ref, ref: tUnit),
  ],
  titleOf: (r) => _joinNonEmpty([r.s('bookingName'), r.s('kind')], ' - '),
  subtitleOf: (r) => _joinNonEmpty([r.s('vendor'), money(num_(r, 'amount'))]),
  alert: (r) => 1,
  beforeSave: serviceBefore,
  afterSave: bookingTotalsAfter,
);

final specPayment = Spec(
  type: tPayment, title: 'Payment', plural: 'Payments and receipts', icon: Icons.payments_rounded, color: const Color(0xFFE5484D),
  fields: [
    Fld('bookingId', 'Booking', FT.ref, ref: tBooking, req: true),
    Fld('kind', 'Type', FT.choice, opts: payKinds, def: 'Advance'),
    Fld('amount', 'Amount', FT.money, req: true),
    Fld('mode', 'Payment mode', FT.choice, opts: modes, def: 'Cash'),
    Fld('date', 'Date', FT.date),
    Fld('notes', 'Notes', FT.text),
    Fld('unitId', 'Branch', FT.ref, ref: tUnit),
  ],
  titleOf: (r) => _joinNonEmpty([r.s('no'), r.s('bookingName')], ' - '),
  subtitleOf: (r) => _joinNonEmpty([r.s('kind'), money(num_(r, 'amount')), r.s('mode'), fmtDate(r.s('date'))]),
  numberPrefix: 'RCT',
  dateKey: 'date',
  descending: true,
  alert: (r) => r.s('kind') == 'Refund' ? 2 : 1,
  beforeSave: payBefore,
  afterSave: bookingTotalsAfter,
);

final Map<String, Spec> specs = {
  tUnit: specUnit,
  tHall: specHall,
  tEnquiry: specEnquiry,
  tBooking: specBooking,
  tService: specService,
  tPayment: specPayment,
};

/// Choices a person may pick (approvals can only be given by the right roles; the spreadsheet script refuses them from anyone else).
List<String> domainOptions(Spec spec, Fld f, Map<String, dynamic> v) {
  if (spec.type == tPayment && f.key == 'kind' && !Perms.hasAny({'org_admin', 'manager'})) return [for (final o in f.opts) if (o != 'Refund') o];
  return f.opts;
}

/// Called when a field changes in a form (dependent choices).
void domainOnChange(Spec spec, String key, Map<String, dynamic> v) {
}


// ====================================================================== hall rules
void _say(String m) {
  final c = navKey.currentContext;
  if (c != null) toast(c, m);
}

double _n(dynamic v) => double.tryParse('${v ?? ''}') ?? 0;
bool _live(Rec b) {
  final s = b.s('status');
  if (s == 'Confirmed') return true;
  if (s != 'Tentative') return false;
  return b.s('holdUntil').isEmpty || daysTo(b.s('holdUntil')) >= 0;
}

bool _sessionsClash(String a, String b) => a == 'Full day' || b == 'Full day' || a == b;

int enquiryAlert(Rec r) {
  final s = r.s('status');
  if (s == 'Converted' || s == 'Lost') return 0;
  if (r.s('followUp').isEmpty) return 1;
  return dateAlert(r.s('followUp'), 3);
}

/// Tentative: light red when the hold has expired, orange 3 days before. Confirmed: unpaid balance close to the date.
int bookingAlert(Rec r) {
  final s = r.s('status');
  final bal = num_(r, 'balance');
  if (s == 'Cancelled') return 0;
  if (s == 'Completed') return bal > 0.5 ? 3 : 1;
  if (s == 'Tentative') return r.s('holdUntil').isEmpty ? 2 : dateAlert(r.s('holdUntil'), 3);
  if (r.s('date').isEmpty) return 1;
  final d = daysTo(r.s('date'));
  if (bal > 0.5 && d < 0) return 3;
  if (bal > 0.5 && d <= 7) return 2;
  return d <= 7 ? 2 : 1;
}

Future<Map<String, dynamic>> _totals(Map<String, dynamic> d, String? id) async {
  var services = 0.0, paid = 0.0;
  if (id != null) {
    for (final s in await Store.list(tService)) {
      if (s.s('bookingId') == id) services += num_(s, 'amount');
    }
    for (final p in await Store.list(tPayment)) {
      if (p.s('bookingId') != id) continue;
      paid += p.s('kind') == 'Refund' ? -num_(p, 'amount') : num_(p, 'amount');
    }
  }
  final total = double.parse((_n(d['hallRent']) + services - _n(d['discount'])).toStringAsFixed(2));
  return {'services': services, 'paid': paid, 'total': total, 'balance': double.parse((total - paid).toStringAsFixed(2))};
}

Future<Map<String, dynamic>?> enquiryBefore(Map<String, dynamic> data, Rec? existing) async {
  data['mobile'] = normMobile('${data['mobile'] ?? ''}');
  final h = await Store.get('${data['hallId'] ?? ''}');
  if ('${data['unitId'] ?? ''}'.isEmpty) data['unitId'] = h?.s('unitId') ?? '';
  return data;
}

Future<Map<String, dynamic>?> bookingBefore(Map<String, dynamic> data, Rec? existing) async {
  data['mobile'] = normMobile('${data['mobile'] ?? ''}');
  final hall = await Store.get('${data['hallId'] ?? ''}');
  if (hall == null) {
    _say('Choose the hall.');
    return null;
  }
  if ('${data['unitId'] ?? ''}'.isEmpty) data['unitId'] = hall.s('unitId');
  final date = '${data['date'] ?? ''}', session = '${data['session'] ?? 'Full day'}', status = '${data['status']}';
  if (status == 'Tentative' || status == 'Confirmed') {
    if (hall.s('status') == 'Closed') {
      _say('${hall.s('name')} is closed.');
      return null;
    }
    final cap = int.tryParse(hall.s('capacity')) ?? 0;
    final g = int.tryParse('${data['guests'] ?? ''}') ?? 0;
    if (cap > 0 && g > cap) {
      _say('${hall.s('name')} holds $cap guests only.');
      return null;
    }
    for (final o in await Store.list(tBooking)) {
      if (o.id == existing?.id || o.s('hallId') != hall.id || o.s('date') != date || !_live(o)) continue;
      if (_sessionsClash(o.s('session'), session)) {
        _say('${hall.s('name')} is already ${o.s('status') == 'Confirmed' ? 'booked' : 'on hold'} on ${fmtDate(date)} (${o.s('session')}).');
        return null;
      }
    }
  }
  if (status == 'Tentative' && '${data['holdUntil'] ?? ''}'.isEmpty) {
    _say('Enter the date until which the hold lasts.');
    return null;
  }
  if (_n(data['hallRent']) <= 0) {
    data['hallRent'] = session == 'Morning' ? _n(hall.s('morningRate')) : (session == 'Evening' ? _n(hall.s('eveningRate')) : _n(hall.s('fullRate')));
  }
  if (_n(data['discount']) > _n(data['hallRent'])) {
    _say('Discount is more than the hall rent.');
    return null;
  }
  data.addAll(await _totals(data, existing?.id));
  return data;
}

Future<void> _refresh(String id) async {
  final b = await Store.get(id);
  if (b == null) return;
  final f = await _totals(b.data, b.id);
  if (f['services'] != _n(b.s('services')) || f['paid'] != _n(b.s('paid')) || f['balance'] != _n(b.s('balance'))) await Store.save(tBooking, id: b.id, data: {...b.data, ...f}, audit: false);
}

Future<void> bookingTotalsAfter(Rec r) async => _refresh(r.s('bookingId'));

Future<Map<String, dynamic>?> _bookingOf(Map<String, dynamic> data) async {
  final b = await Store.get('${data['bookingId'] ?? ''}');
  if (b == null) {
    _say('Choose the booking.');
    return null;
  }
  if (b.s('status') == 'Cancelled') {
    _say('This booking is cancelled.');
    return null;
  }
  data['mobile'] = b.s('mobile');
  data['customer'] = b.s('customer');
  if ('${data['unitId'] ?? ''}'.isEmpty) data['unitId'] = b.s('unitId');
  return data;
}

Future<Map<String, dynamic>?> serviceBefore(Map<String, dynamic> data, Rec? existing) async {
  if (await _bookingOf(data) == null) return null;
  if (_n(data['amount']) <= 0) {
    _say('Enter the amount.');
    return null;
  }
  return data;
}

Future<Map<String, dynamic>?> payBefore(Map<String, dynamic> data, Rec? existing) async {
  if (await _bookingOf(data) == null) return null;
  if (_n(data['amount']) <= 0) {
    _say('Enter the amount.');
    return null;
  }
  if ('${data['date'] ?? ''}'.isEmpty) data['date'] = dateStr(today());
  return data;
}
