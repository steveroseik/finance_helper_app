import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../platform_bridge/platform_intelligence.dart';

final receiptParserProvider = Provider((ref) => ReceiptParserService());

class ParsedReceipt {
  String? merchant;
  String? phone;
  DateTime? date;
  final Map<String, double> totals;
  final List<ParsedItem> items;
  ParsedPayment? payment;
  String? currency;
  String actionType;
  final List<String> warnings;

  ParsedReceipt({
    this.merchant,
    this.phone,
    this.date,
    Map<String, double>? totals,
    List<ParsedItem>? items,
    this.payment,
    this.currency,
    this.actionType = 'expense',
    List<String>? warnings,
  })  : totals = totals ?? {},
        items = items ?? [],
        warnings = warnings ?? [];
}

class ParsedItem {
  String description;
  double? quantity;
  double? unitPrice;
  double? subtotal;

  ParsedItem({
    required this.description,
    this.quantity,
    this.unitPrice,
    this.subtotal,
  });
}

class ParsedPayment {
  String method;
  String? last4;
  ParsedPayment({required this.method, this.last4});
}

class _ReceiptRow {
  final List<String> leftTexts;
  final List<String> rightTexts;
  final List<double> rightAmounts;
  final double y;

  _ReceiptRow({
    required this.y,
    List<String>? leftTexts,
    List<String>? rightTexts,
    List<double>? rightAmounts,
  })  : leftTexts = leftTexts ?? [],
        rightTexts = rightTexts ?? [],
        rightAmounts = rightAmounts ?? [];

  String get leftJoined => leftTexts.join(' ');
  String get rightJoined => rightTexts.join(' ');
  double? get rightAmount => rightAmounts.isNotEmpty ? rightAmounts.last : null;
  bool get hasPrice => rightAmount != null;
  bool get hasLeft => leftTexts.isNotEmpty;
  bool get hasRight => rightTexts.isNotEmpty || rightAmounts.isNotEmpty;
  bool get isEmpty => !hasLeft && !hasRight;
}

class ReceiptParserService {
  static const _rowTolerance = 35.0;
  static const _minColumnGap = 80.0;

  static final _totalLabels = [
    'total', 'grand total', 'balance due', 'amount due', 'to pay', 'total due',
    'المجموع', 'الاجمالي', 'الإجمالي', 'المبلغ', 'للدفع',
  ];

  static final _subtotalLabels = [
    'subtotal', 'sub total', 'net', 'net amount', 'before tax',
    'المجموع الفرعي', 'صافي', 'food',
  ];

  static final _taxLabels = [
    'tax', 'vat', 'gst', 'hst', 'service', 'service charge',
    'ضريبة', 'القيمة المضافة', 'خدمة',
  ];

  static final _paymentBrands = [
    RegExp(r'(visa|mastercard|master card|amex|american express|discover|diners)', caseSensitive: false),
    RegExp(r'(فيزا|ماستركارد|ماستر كارد|أمريكان)', caseSensitive: false),
    RegExp(r'\b(cash|نقدا|نقداً|كاش)\b', caseSensitive: false),
    RegExp(r'(card|credit|debit)', caseSensitive: false),
  ];

  static final _last4Patterns = [
    RegExp(r'[*xX#]{0,4}\s*(\d{4})\s*[*xX#]{0,4}'),
    RegExp(r'ending\s+.*?(\d{4})', caseSensitive: false),
    RegExp(r'account.*?[*xX#]*(\d{4})', caseSensitive: false),
  ];

  static final _dateRegexes = [
    RegExp(r'(\d{1,2})/(\d{1,2})/(\d{4})'),
    RegExp(r'(\d{4})-(\d{2})-(\d{2})'),
    RegExp(r'(\d{1,2})-(\d{1,2})-(\d{4})'),
    RegExp(r'(\d{1,2})/(\d{1,2})/(\d{2})'),
  ];

  static final _currencyMap = {
    '\u00A3': 'GBP', 'GBP': 'GBP', 'gbp': 'GBP',
    '\u20AC': 'EUR', 'EUR': 'EUR', 'eur': 'EUR',
    '\u00A5': 'JPY', 'JPY': 'JPY', 'jpy': 'JPY',
    'جنيه': 'EGP', 'EGP': 'EGP', 'egp': 'EGP', 'LE': 'EGP', 'le': 'EGP', 'L.E': 'EGP',
    'درهم': 'AED', 'AED': 'AED', 'aed': 'AED',
    'ريال': 'SAR', 'SAR': 'SAR', 'sar': 'SAR',
    '\$': 'USD', 'USD': 'USD', 'usd': 'USD',
  };

  static final _debtPaymentPatterns = [
    RegExp(r'(paid back|money returned|debt.*paid|repayment|repaid|lent\s*back)', caseSensitive: false),
    RegExp(r'(تم\s*سداد|تسديد.*دين|إرجاع.*مال|دفعة.*دين|سدد|أعاد\s*المال)', caseSensitive: false),
  ];

  static final _incomePatterns = [
    RegExp(r'(salary|wage|commission|bonus|dividend|interest\s*income|refund|rebate|cashback|deposit|transfer\s*in)', caseSensitive: false),
    RegExp(r'(راتب|أجر|عمولة|مكافأة|أرباح|استرداد|إيداع|تحويل\s*وارد)', caseSensitive: false),
  ];

  // ──── PUBLIC ────

  ParsedReceipt parse(StructuredOcrResult ocr) {
    final receipt = ParsedReceipt();
    if (ocr.fullText.trim().isEmpty) {
      receipt.warnings.add('No text recognized');
      return receipt;
    }

    final allLines = ocr.allLines;
    if (allLines.isEmpty) {
      receipt.warnings.add('No structured lines');
      return receipt;
    }

    final sorted = _sortLines(allLines);
    final columns = _detectColumns(sorted);
    final rows = _buildRows(sorted, columns);

    debugPrint('[PARSER] ${sorted.length} lines → ${rows.length} rows, gap=(${columns.gapStart.toStringAsFixed(0)}–${columns.gapEnd.toStringAsFixed(0)})');

    if (rows.isEmpty) {
      receipt.warnings.add('No rows extracted');
      return receipt;
    }

    final zones = _classifyZones(rows);
    debugPrint('[PARSER] header=${zones.headerEnd} items=${zones.itemsEnd} totals=${zones.totalsStart}');

    _extractCurrency(receipt, sorted);
    _extractMerchant(receipt, rows, zones);
    _extractDate(receipt, rows, zones);
    _extractItems(receipt, rows, zones);
    _extractTotals(receipt, rows, zones);
    _extractPayment(receipt, rows, zones);
    _extractActionType(receipt, ocr.fullText);
    _validate(receipt, zones);

    debugPrint('[PARSER] merchant=${receipt.merchant}');
    debugPrint('[PARSER] date=${receipt.date}');
    debugPrint('[PARSER] totals=${receipt.totals}');
    debugPrint('[PARSER] items=${receipt.items.length}');
    debugPrint('[PARSER] currency=${receipt.currency}');
    debugPrint('[PARSER] warnings=${receipt.warnings}');

    return receipt;
  }

  Map<String, dynamic> parseRawText(String rawText) {
    final ocr = StructuredOcrResult(fullText: rawText, blocks: []);
    final receipt = parse(ocr);
    return {
      'merchant': receipt.merchant,
      'total': receipt.totals['grand_total'] ?? receipt.totals['total'],
      'date': receipt.date,
      'actionType': receipt.actionType,
      'hasArabic': RegExp(r'[\u0600-\u06FF]').allMatches(rawText).length > 5,
      'items': receipt.items,
      'payment': receipt.payment,
      'warnings': receipt.warnings,
    };
  }

  // ──── SORT + COLUMNS ────

  List<OcrLine> _sortLines(List<OcrLine> lines) {
    final s = List<OcrLine>.from(lines);
    s.sort((a, b) {
      final dy = (a.centerY - b.centerY).round();
      if (dy != 0) return dy;
      return a.boundingBox.left.compareTo(b.boundingBox.left);
    });
    return s;
  }

  ({double gapStart, double gapEnd, bool hasColumns}) _detectColumns(List<OcrLine> sorted) {
    final xs = <double>[];
    for (final line in sorted) {
      xs.add(line.centerX);
    }
    xs.sort();

    double maxGap = 0;
    double gapStart = 0;
    double gapEnd = 0;

    for (var i = 1; i < xs.length; i++) {
      final gap = xs[i] - xs[i - 1];
      if (gap > maxGap) {
        maxGap = gap;
        gapStart = xs[i - 1];
        gapEnd = xs[i];
      }
    }

    if (maxGap > _minColumnGap) {
      debugPrint('[PARSER] columns: gap ${maxGap.toInt()}px at x=${gapStart.toInt()}–${gapEnd.toInt()}');
      return (gapStart: gapStart + 25, gapEnd: gapEnd - 25, hasColumns: true);
    }

    debugPrint('[PARSER] columns: single-column (max gap ${maxGap.toInt()}px)');
    return (gapStart: double.infinity, gapEnd: double.infinity, hasColumns: false);
  }

  bool _isLeft(double x, double gapStart) => x <= gapStart;
  bool _isRight(double x, double gapEnd) => x >= gapEnd;

  // ──── ROW BUILDING ────

  List<_ReceiptRow> _buildRows(
    List<OcrLine> sorted,
    ({double gapStart, double gapEnd, bool hasColumns}) cols,
  ) {
    final rows = <_ReceiptRow>[];
    _ReceiptRow? current;
    double? currentY;

    for (final line in sorted) {
      final y = line.centerY;
      final text = line.text.trim();
      final x = line.centerX;

      if (text.isEmpty) continue;

      if (current == null || (y - currentY!).abs() > _rowTolerance) {
        if (current != null && !current.isEmpty) {
          rows.add(current);
        }
        current = _ReceiptRow(y: y);
        currentY = y;
      } else {
        if (y > currentY) currentY = y;
      }

      if (cols.hasColumns) {
        if (_isLeft(x, cols.gapStart)) {
          current.leftTexts.add(text);
        } else if (_isRight(x, cols.gapEnd)) {
          final amt = _parseAmount(text);
          if (amt != null) {
            current.rightAmounts.add(amt);
            current.rightTexts.add(text);
          } else {
            current.rightTexts.add(text);
          }
        }
      } else {
        final amt = _parseAmount(text);
        if (amt != null) {
          current.rightAmounts.add(amt);
          current.rightTexts.add(text);
        } else {
          current.leftTexts.add(text);
        }
      }
    }

    if (current != null && !current.isEmpty) {
      rows.add(current);
    }

    return rows;
  }

  // ──── ZONES ────

  ({int headerEnd, int itemsEnd, int totalsStart}) _classifyZones(List<_ReceiptRow> rows) {
    var headerEnd = 0;
    var itemsStart = -1;
    var itemsEnd = rows.length;
    var totalsStart = rows.length;

    for (var i = 0; i < rows.length; i++) {
      if (rows[i].hasPrice) {
        itemsStart = i;
        break;
      }
      headerEnd = i + 1;
    }

    if (itemsStart < 0) {
      headerEnd = rows.length;
      itemsEnd = rows.length;
      return (headerEnd: headerEnd, itemsEnd: itemsEnd, totalsStart: totalsStart);
    }

    totalsStart = rows.length;
    for (var i = rows.length - 1; i > itemsStart; i--) {
      final row = rows[i];
      final joined = '${row.leftJoined} ${row.rightJoined}'.toLowerCase();
      if (_matchesLabels(joined, _totalLabels) ||
          _matchesLabels(joined, _taxLabels) ||
          _matchesLabels(joined, _subtotalLabels)) {
        totalsStart = i;
        itemsEnd = i;
      } else if (totalsStart < rows.length && !row.hasPrice && !row.hasLeft) {
        continue;
      } else if (totalsStart == rows.length) {
        continue;
      }
    }

    if (totalsStart == rows.length) {
      for (var i = rows.length - 1; i > itemsStart; i--) {
        if (rows[i].hasPrice) {
          totalsStart = i;
          itemsEnd = i;
          break;
        }
      }
    }

    if (itemsEnd < itemsStart) itemsEnd = itemsStart;

    return (headerEnd: headerEnd, itemsEnd: itemsEnd, totalsStart: totalsStart);
  }

  // ──── MERCHANT ────

  void _extractMerchant(
    ParsedReceipt receipt,
    List<_ReceiptRow> rows,
    dynamic zones,
  ) {
    final candidates = <String>[];

    for (var i = 0; i < zones.headerEnd && i < rows.length; i++) {
      final row = rows[i];
      if (row.leftTexts.isEmpty) continue;

      for (final text in row.leftTexts) {
        if (text.length < 2 || text.length > 60) continue;
        if (_looksLikeDate(text)) continue;
        if (_looksLikePhone(text)) continue;
        if (RegExp(r'^[*#\-\s]+$').hasMatch(text)) continue;
        if (RegExp(r'^\d+$').hasMatch(text)) continue;
        if (RegExp(r'(check|chk|tbl|table|order|receipt|invoice)', caseSensitive: false).hasMatch(text)) continue;

        if (RegExp(r'[A-Za-z\u0600-\u06FF]{2,}').hasMatch(text)) {
          candidates.add(text);
        }
      }
    }

    if (candidates.isNotEmpty) {
      receipt.merchant = candidates.join(' ');
      debugPrint('[PARSER] merchant candidates: $candidates');
    }

    for (var i = zones.headerEnd; i < rows.length && i < zones.headerEnd + 2; i++) {
      // catch merchant in first row with left text even if after header zone
      if (receipt.merchant == null && rows[i].hasLeft && !rows[i].hasPrice) {
        final t = rows[i].leftJoined;
        if (RegExp(r'[A-Za-z\u0600-\u06FF]{2,}').hasMatch(t) &&
            !_looksLikeDate(t) &&
            !_looksLikePhone(t) &&
            t.length < 60) {
          receipt.merchant = t;
        }
      }
    }
  }

  // ──── ITEMS ────

  void _extractItems(
    ParsedReceipt receipt,
    List<_ReceiptRow> rows,
    dynamic zones,
  ) {
    String? pendingDesc;

    for (var i = zones.headerEnd; i < zones.itemsEnd && i < rows.length; i++) {
      final row = rows[i];
      if (!row.hasLeft && !row.hasPrice) continue;

      final joined = '${row.leftJoined} ${row.rightJoined}'.toLowerCase();
      if (_matchesLabels(joined, _totalLabels) ||
          _matchesLabels(joined, _subtotalLabels) ||
          _matchesLabels(joined, _taxLabels)) {
        continue;
      }

      final desc = row.leftJoined;
      final amt = row.rightAmount;

      if (amt == null) {
        if (desc.isNotEmpty && RegExp(r'[A-Za-z\u0600-\u06FF]').hasMatch(desc)) {
          pendingDesc = pendingDesc != null ? '$pendingDesc $desc' : desc;
        }
        continue;
      }

      final fullDesc = pendingDesc != null ? '$pendingDesc $desc' : desc;
      pendingDesc = null;
      final qty = _extractQty(fullDesc);
      final cleanDesc = _cleanItemDesc(fullDesc);

      if (cleanDesc.isEmpty && qty == null) continue;

      receipt.items.add(ParsedItem(
        description: cleanDesc,
        quantity: qty,
        subtotal: amt,
      ));

      debugPrint('[PARSER] item: qty=$qty "$cleanDesc" = $amt');
    }
  }

  // ──── TOTALS ────

  void _extractTotals(
    ParsedReceipt receipt,
    List<_ReceiptRow> rows,
    dynamic zones,
  ) {
    double? grandTotal;
    double? subtotal;
    double? vat;
    double? fallback;

    for (var i = zones.totalsStart; i < rows.length; i++) {
      final row = rows[i];
      final joined = '${row.leftJoined} ${row.rightJoined}'.toLowerCase();
      final amt = row.rightAmount;

      if (_matchesLabels(joined, _totalLabels) && amt != null) {
        grandTotal ??= amt;
        debugPrint('[PARSER] grand_total=$amt from row $i "$joined"');
        continue;
      }

      if (_matchesLabels(joined, _subtotalLabels) && amt != null) {
        subtotal ??= amt;
        debugPrint('[PARSER] subtotal=$amt from row $i "$joined"');
        continue;
      }

      if (_matchesLabels(joined, _taxLabels) && amt != null) {
        vat ??= amt;
        debugPrint('[PARSER] tax=$amt from row $i "$joined"');
        continue;
      }

      if (amt != null) {
        fallback = amt;
      }

      if (grandTotal == null && i + 1 < rows.length) {
        final nextAmt = rows[i + 1].rightAmount;
        final nextJoined = '${rows[i + 1].leftJoined} ${rows[i + 1].rightJoined}'.toLowerCase();
        if (_matchesLabels(joined, _subtotalLabels) && nextAmt != null &&
            !_matchesLabels(nextJoined, _subtotalLabels)) {
          grandTotal = nextAmt;
          debugPrint('[PARSER] grand_total=$nextAmt from next row after subtotal');
        }
      }
    }

    if (grandTotal == null && fallback != null && zones.totalsStart < rows.length) {
      grandTotal = fallback;
      debugPrint('[PARSER] grand_total=$fallback (last amount, fallback)');
    }

    if (grandTotal != null) {
      receipt.totals['grand_total'] = grandTotal;
      receipt.totals['total'] = grandTotal;
    }
    if (subtotal != null) receipt.totals['subtotal'] = subtotal;
    if (vat != null) receipt.totals['tax'] = vat;

    if (subtotal != null && grandTotal != null && vat == null) {
      final diff = (grandTotal - subtotal).abs();
      if (diff > 0.01 && diff < grandTotal * 0.5) {
        receipt.totals['tax'] = double.parse(diff.toStringAsFixed(2));
        debugPrint('[PARSER] inferred tax = $diff');
      }
    }

    debugPrint('[PARSER] final totals: ${receipt.totals}');
  }

  // ──── PAYMENT ────

  void _extractPayment(
    ParsedReceipt receipt,
    List<_ReceiptRow> rows,
    dynamic zones,
  ) {
    final start = (rows.length * 0.6).round();
    for (var i = start; i < rows.length; i++) {
      final text = '${rows[i].leftJoined} ${rows[i].rightJoined}';
      for (final pattern in _paymentBrands) {
        final match = pattern.firstMatch(text);
        if (match != null) {
          final method = match.group(0)!.toLowerCase();
          String? last4;
          for (final lp in _last4Patterns) {
            final m = lp.firstMatch(text);
            if (m != null) { last4 = m.group(1); break; }
          }
          receipt.payment = ParsedPayment(method: method, last4: last4);
          debugPrint('[PARSER] payment: $method last4=$last4');
          return;
        }
      }
    }
  }

  // ──── DATE ────

  void _extractDate(
    ParsedReceipt receipt,
    List<_ReceiptRow> rows,
    dynamic zones,
  ) {
    DateTime? candidate;

    for (var i = 0; i < zones.headerEnd + 3 && i < rows.length; i++) {
      final text = '${rows[i].leftJoined} ${rows[i].rightJoined}';
      for (final regex in _dateRegexes) {
        final match = regex.firstMatch(text);
        if (match != null) {
          final d = _parseDateMatch(match);
          if (d != null) {
            if (d.isBefore(DateTime.now()) || d.difference(DateTime.now()).inDays < 1) {
              receipt.date = d;
              debugPrint('[PARSER] date=$d from row $i');
              return;
            }
            candidate ??= d;
          }
        }
      }
    }

    if (candidate != null) {
      receipt.date = candidate;
      debugPrint('[PARSER] date=$candidate (fallback)');
    }
  }

  DateTime? _parseDateMatch(RegExpMatch match) {
    try {
      final p1 = match.group(1)!;
      final p2 = match.group(2)!;
      final p3 = match.group(3)!;
      final n1 = int.parse(p1), n2 = int.parse(p2), n3 = int.parse(p3);
      if (p1.length == 4) return _safeDate(n1, n2, n3);
      final year = p3.length == 2 ? (n3 < 50 ? 2000 + n3 : 1900 + n3) : n3;
      if (n1 > 12 && n2 <= 12) return _safeDate(year, n2, n1);
      if (n2 > 12 && n1 <= 12) return _safeDate(year, n1, n2);
      if (n1 <= 12 && n2 <= 12) {
        final ddmm = _safeDate(year, n2, n1);
        final mmdd = _safeDate(year, n1, n2);
        if (ddmm != null && ddmm.isBefore(DateTime.now())) return ddmm;
        if (mmdd != null && mmdd.isBefore(DateTime.now())) return mmdd;
        return ddmm ?? mmdd;
      }
      return _safeDate(year, n2, n1);
    } catch (_) {
      return null;
    }
  }

  DateTime? _safeDate(int y, int m, int d) {
    if (m < 1 || m > 12 || d < 1 || d > 31) return null;
    try { return DateTime(y, m, d); } catch (_) { return null; }
  }

  // ──── CURRENCY ────

  void _extractCurrency(ParsedReceipt receipt, List<OcrLine> allLines) {
    for (final line in allLines) {
      for (final entry in _currencyMap.entries) {
        if (line.text.contains(entry.key)) {
          receipt.currency = entry.value;
          return;
        }
      }
    }
  }

  // ──── ACTION TYPE ────

  void _extractActionType(ParsedReceipt receipt, String fullText) {
    for (final p in _debtPaymentPatterns) { if (p.hasMatch(fullText)) { receipt.actionType = 'debt_payment'; return; } }
    for (final p in _incomePatterns) { if (p.hasMatch(fullText)) { receipt.actionType = 'income'; return; } }
    receipt.actionType = 'expense';
  }

  // ──── VALIDATE ────

  void _validate(ParsedReceipt receipt, dynamic zones) {
    if (receipt.merchant == null) receipt.warnings.add('Could not identify merchant');
    if (receipt.totals.isEmpty) receipt.warnings.add('No total amount found');
    if (receipt.date == null) receipt.warnings.add('No date found');
    if (receipt.currency == null) receipt.warnings.add('Could not identify currency');

    double itemSum = 0;
    for (final item in receipt.items) { itemSum += item.subtotal ?? 0; }
    final subtotal = receipt.totals['subtotal'] ?? receipt.totals['grand_total'];
    if (subtotal != null && itemSum > 0 && (itemSum - subtotal).abs() > subtotal * 0.15) {
      receipt.warnings.add('Item totals do not match receipt subtotal');
    }

    if (receipt.totals['grand_total'] != null &&
        receipt.totals['subtotal'] != null &&
        receipt.totals['grand_total']! < receipt.totals['subtotal']!) {
      receipt.warnings.add('Grand total is less than subtotal');
    }
  }

  // ──── PARSING HELPERS ────

  double? _parseAmount(String text) {
    var cleaned = text.trim();

    cleaned = cleaned.replaceAll(
      RegExp(r'^(LE\.?\s*|L\.E\.?\s*|EGP\.?\s*|USD\.?\s*|AED\.?\s*|SAR\.?\s*|\$\.?\s*|£\.?\s*|€\.?\s*|¥\.?\s*)',
          caseSensitive: false),
      '',
    );

    final match = RegExp(r'(\d{1,3}(?:,\d{3})*(?:\.\d{1,2})?)').firstMatch(cleaned);
    if (match == null) return null;

    var numStr = match.group(0)!;
    if (numStr.startsWith('0') && numStr.length > 1 && !numStr.startsWith('0.')) {
      numStr = numStr.substring(1);
    }
    numStr = numStr.replaceAll(',', '');
    return double.tryParse(numStr);
  }

  double? _extractQty(String desc) {
    final m = RegExp(r'^(\d+)\s*[xX]?\s+', caseSensitive: false).firstMatch(desc.trim());
    return m != null ? double.tryParse(m.group(1)!) : null;
  }

  String _cleanItemDesc(String desc) {
    var c = desc.trim();
    c = c.replaceAll(RegExp(r'^\d+\s*[xX]?\s*'), '').trim();
    c = c.replaceAll(RegExp(r'\s{2,}'), ' ');
    return c.isEmpty ? desc : c;
  }

  bool _matchesLabels(String text, List<String> labels) {
    for (final l in labels) {
      if (text.contains(l)) return true;
    }
    return false;
  }

  bool _looksLikeDate(String text) {
    for (final r in _dateRegexes) { if (r.hasMatch(text)) return true; }
    return false;
  }

  bool _looksLikePhone(String text) {
    return RegExp(r'[\d\s\-+()]{7,}').hasMatch(text.replaceAll(RegExp(r'[^\d\s\-+()]'), ''));
  }
}
