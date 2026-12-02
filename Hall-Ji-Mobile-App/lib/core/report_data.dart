import 'db.dart';
import 'store.dart';
import 'util.dart';

class ReportTable {
  final String title;
  final List<String> headers;
  final List<List<String>> rows;
  final List<String> notes;
  ReportTable(this.title, this.headers, this.rows, {this.notes = const []});
}

class DateRange {
  final DateTime from, to; // inclusive
  const DateRange(this.from, this.to);
  bool has(String? s) {
    final d = parseDate(s);
    return d != null && !d.isBefore(from) && !d.isAfter(to);
  }

  String get label => '${fmtDate(dateStr(from))} to ${fmtDate(dateStr(to))}';
}

String _n(num v) => v % 1 == 0 ? '${v.toInt()}' : v.toStringAsFixed(1);
String d(Rec x, String k) => x.s(k).isEmpty ? '' : fmtDate(x.s(k));

/// The reports of the requirements document. Every figure is calculated from the recorded data, not typed in.
const reportNames = ['Availability calendar', 'Bookings', 'Balance dues', 'Payments and receipts', 'Catering and services', 'Enquiries'];

Future<ReportTable> buildReport(String name, DateRange r) async {
  switch (name) {
    case 'Availability calendar':
      final rows = <List<String>>[];
      final today0 = dateStr(today());
      final bookings = (await Store.list(tBooking)).where((b) => (b.s('status') == 'Confirmed' || b.s('status') == 'Tentative') && b.s('date').compareTo(today0) >= 0).toList()..sort((a, b) => a.s('date').compareTo(b.s('date')));
      for (final b in bookings) {
        rows.add([fmtDate(b.s('date')), b.s('hallName'), b.s('session'), b.s('customer'), b.s('function'), b.s('status') == 'Confirmed' ? 'Booked' : 'Tentative until ${fmtDate(b.s('holdUntil'))}']);
      }
      return ReportTable(name, ['Date', 'Hall', 'Session', 'Customer', 'Function', 'Status'], rows, notes: [r.label, 'Dates not listed are free.']);
    case 'Bookings':
      final rows = [for (final x in await Store.sorted(tBooking)) if (r.has(x.s('date'))) [x.s('no'), d(x, 'date'), x.s('hallName'), x.s('session'), x.s('customer'), x.s('total'), x.s('status')]];
      return ReportTable(name, ['Booking', 'Date', 'Hall', 'Session', 'Customer', 'Total', 'Status'], rows, notes: []);
    case 'Balance dues':
      final rows = [for (final x in await Store.sorted(tBooking)) if (r.has(x.s('date')) && (x.s('status') != 'Cancelled' && num_(x, 'balance') > 0.5)) [x.s('no'), x.s('customer'), x.s('mobile'), d(x, 'date'), x.s('total'), x.s('paid'), x.s('balance')]];
      return ReportTable(name, ['Booking', 'Customer', 'Mobile', 'Date', 'Total', 'Paid', 'Balance'], rows, notes: []);
    case 'Payments and receipts':
      final rows = [for (final x in await Store.sorted(tPayment)) if (r.has(x.s('date'))) [x.s('no'), d(x, 'date'), x.s('customer'), x.s('kind'), x.s('mode'), x.s('amount')]];
      return ReportTable(name, ['Receipt', 'Date', 'Customer', 'Type', 'Mode', 'Amount'], rows, notes: []);
    case 'Catering and services':
      final rows = [for (final x in await Store.sorted(tService)) if (true) [x.s('bookingName'), x.s('kind'), x.s('vendor'), x.s('amount')]];
      return ReportTable(name, ['Booking', 'Type', 'Vendor', 'Amount'], rows, notes: []);
    case 'Enquiries':
      final rows = [for (final x in await Store.sorted(tEnquiry)) if (r.has(x.s('dateWanted'))) [x.s('customer'), x.s('mobile'), x.s('function'), d(x, 'dateWanted'), x.s('quote'), d(x, 'followUp'), x.s('status')]];
      return ReportTable(name, ['Customer', 'Mobile', 'Function', 'Date wanted', 'Quote', 'Follow-up', 'Status'], rows, notes: []);
  }
  return ReportTable(name, ['Report'], const [], notes: ['Unknown report']);
}
