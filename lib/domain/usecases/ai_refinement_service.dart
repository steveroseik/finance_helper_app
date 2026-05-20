import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/db/database.dart';
import 'receipt_parser_service.dart';

final aiRefinementProvider = Provider((ref) => AiRefinementService());

final aiRefinementWithDbProvider = Provider.family<Future<Map<String, dynamic>>, ({
  String rawText,
  Map<String, dynamic> parsedMap,
  AppDatabase db,
})>((ref, params) async {
  final service = AiRefinementService();
  return service.refineDraftDataWithDb(
    params.rawText,
    params.parsedMap,
    params.db,
  );
});

class AiRefinementService {
  static final _merchantNoisePatterns = [
    RegExp(r'(receipt|invoice|bill|order|payment|confirmation)', caseSensitive: false),
    RegExp(r'(store|shop|market|mall|supermarket)', caseSensitive: false),
    RegExp(r'^(thank you|welcome|visit us|see you)', caseSensitive: false),
    RegExp(r'\b(tel|phone|fax|www\.|http|@)\b', caseSensitive: false),
    RegExp(r'^\d{1,5}\s', caseSensitive: false),
    RegExp(r'^[A-Z]{2,4}\s*$'),
    RegExp(r'^\d+$'),
  ];

  static final _paymentNormalize = {
    'visa': 'Visa',
    'mastercard': 'Mastercard',
    'master card': 'Mastercard',
    'amex': 'Amex',
    'american express': 'Amex',
    'discover': 'Discover',
    'cash': 'Cash',
    'نقدا': 'Cash',
    'نقداً': 'Cash',
    'كاش': 'Cash',
    'card': 'Card',
    'credit': 'Credit Card',
    'debit': 'Debit Card',
  };

  Future<Map<String, dynamic>> refineDraftDataWithDb(
    String rawText,
    Map<String, dynamic> rawParsedData,
    AppDatabase db,
  ) async {
    final refined = Map<String, dynamic>.from(rawParsedData);

    debugPrint('[REFINE] Starting refinement');

    refined['merchant'] = await _cleanMerchantWithDb(
      refined['merchant'] as String?,
      rawText,
      db,
    );
    debugPrint('[REFINE]   merchant → "${refined['merchant']}"');

    refined['actionType'] = _detectActionType(rawText);
    debugPrint('[REFINE]   actionType → ${refined['actionType']}');

    final payment = refined['payment'] as ParsedPayment?;
    if (payment != null) {
      refined['paymentMethod'] = _normalizePaymentMethod(payment.method);
      refined['paymentLast4'] = payment.last4;
      debugPrint('[REFINE]   payment → ${refined['paymentMethod']} last4=${payment.last4}');
    } else {
      debugPrint('[REFINE]   payment → none found');
    }

    refined['currency'] = _detectCurrency(rawText, refined['language'] as String?);
    debugPrint('[REFINE]   currency → ${refined['currency']}');

    final items = refined['items'] as List<ParsedItem>?;
    if (items != null && items.isNotEmpty) {
      refined['lineItems'] = items
          .map((i) => {
                'description': i.description,
                'quantity': i.quantity,
                'unitPrice': i.unitPrice,
                'subtotal': i.subtotal,
              })
          .toList();
      debugPrint('[REFINE]   lineItems → ${items.length} items');
    }

    refined['confidence'] = _computeConfidence(refined);
    debugPrint('[REFINE]   confidence → ${((refined['confidence'] as double) * 100).round()}%');

    final warnings = (refined['warnings'] as List<String>?) ?? <String>[];
    _addRefinementWarnings(refined, warnings);
    refined['warnings'] = warnings;

    return refined;
  }

  Future<Map<String, dynamic>> refineDraftData(
    String rawText,
    Map<String, dynamic> rawParsedData,
  ) async {
    final refined = Map<String, dynamic>.from(rawParsedData);
    refined['merchant'] = _cleanMerchantName(refined['merchant'] as String?, rawText);
    refined['actionType'] = _detectActionType(rawText);
    refined['currency'] = _detectCurrency(rawText, refined['language'] as String?);
    refined['confidence'] = _computeConfidence(refined);
    return refined;
  }

  Future<String?> _cleanMerchantWithDb(
    String? rawMerchant,
    String rawText,
    AppDatabase db,
  ) async {
    String? merchant = _cleanMerchantName(rawMerchant, rawText);
    if (merchant == null || merchant == 'Unknown Store') return merchant;

    final lower = merchant.toLowerCase();
    try {
      final alias = await (db.select(db.merchantAliases)
            ..where((t) => t.posName.equals(lower)))
          .getSingleOrNull();
      if (alias != null) {
        final knownMerchant = await (db.select(db.merchants)
              ..where((t) => t.id.equals(alias.merchantId)))
            .getSingleOrNull();
        if (knownMerchant != null) return knownMerchant.name;
      }
    } catch (_) {}

    return merchant;
  }

  String? _cleanMerchantName(String? rawMerchant, String rawText) {
    if (rawMerchant == null) {
      final lines = rawText.split('\n').where((l) => l.trim().isNotEmpty).toList();
      for (final line in lines) {
        final trimmed = line.trim();
        if (trimmed.length > 2 && trimmed.length < 50) {
          bool isNoise = false;
          for (final pattern in _merchantNoisePatterns) {
            if (pattern.hasMatch(trimmed)) {
              isNoise = true;
              break;
            }
          }
          if (!isNoise) return trimmed;
        }
      }
      return 'Unknown Store';
    }

    var cleaned = rawMerchant.trim();
    for (final pattern in _merchantNoisePatterns) {
      cleaned = cleaned.replaceAll(pattern, '').trim();
    }
    cleaned = cleaned.replaceAll(RegExp(r'[#*_~]'), '').trim();
    cleaned = cleaned.replaceAll(RegExp(r'\s+'), ' ');

    return cleaned.isNotEmpty ? cleaned : 'Unknown Store';
  }

  String _detectActionType(String rawText) {
    for (final pattern in AiRefinementService._actionTypePatterns['debt_payment']!) {
      if (pattern.hasMatch(rawText)) return 'debt_payment';
    }
    for (final pattern in AiRefinementService._actionTypePatterns['income']!) {
      if (pattern.hasMatch(rawText)) return 'income';
    }
    return 'expense';
  }

  static final _actionTypePatterns = {
    'debt_payment': [
      RegExp(r'(paid back|money returned|debt.*paid|settled?\s*debt|repayment)', caseSensitive: false),
      RegExp(r'(تم\s*سداد|تسديد.*دين|إرجاع.*مال|دفعة.*دين)', caseSensitive: false),
    ],
    'income': [
      RegExp(r'(salary|wage|commission|bonus|dividend|interest\s*income|refund|rebate|cashback)', caseSensitive: false),
      RegExp(r'(راتب|أجر|عمولة|مكافأة|أرباح|استرداد)', caseSensitive: false),
    ],
    'expense': [
      RegExp(r'(purchase|payment|charge|fee|subscription|bill)', caseSensitive: false),
    ],
  };

  String _normalizePaymentMethod(String raw) {
    final lower = raw.toLowerCase().trim();
    for (final entry in _paymentNormalize.entries) {
      if (lower.contains(entry.key)) return entry.value;
    }
    return raw.isNotEmpty ? '${raw[0].toUpperCase()}${raw.substring(1)}' : raw;
  }

  double _computeConfidence(Map<String, dynamic> refined) {
    double score = 0.0;
    if (refined['merchant'] != null && refined['merchant'] != 'Unknown Store') score += 0.25;
    if (refined['total'] != null) score += 0.25;
    if (refined['date'] != null) score += 0.15;
    final items = refined['items'] as List?;
    if (items != null && items.isNotEmpty) score += 0.15;
    final payment = refined['payment'] as ParsedPayment?;
    if (payment != null) score += 0.1;
    if (refined['currency'] != null && refined['currency'] != 'USD') score += 0.05;
    final warnings = refined['warnings'] as List<String>? ?? [];
    score -= warnings.length * 0.05;
    return score.clamp(0.0, 1.0);
  }

  void _addRefinementWarnings(Map<String, dynamic> refined, List<String> warnings) {
    final confidence = refined['confidence'] as double? ?? 1.0;
    if (confidence < 0.4) {
      warnings.add('Very low confidence — please review carefully');
    } else if (confidence < 0.7) {
      warnings.add('Low confidence — verify details before confirming');
    }
  }

  String? _detectCurrency(String rawText, String? language) {
    if (rawText.contains('\u00A3') || rawText.contains('GBP')) return 'GBP';
    if (rawText.contains('\u20AC') || rawText.contains('EUR')) return 'EUR';
    if (rawText.contains('\u00A5') || rawText.contains('JPY')) return 'JPY';
    if (rawText.contains('جنيه') || rawText.contains('EGP') || rawText.contains('LE')) return 'EGP';
    if (rawText.contains('درهم') || rawText.contains('AED')) return 'AED';
    if (rawText.contains('ريال') || rawText.contains('SAR')) return 'SAR';
    if (rawText.contains('\$') || rawText.contains('USD')) return 'USD';
    if (language == 'ar') return 'EGP';
    return 'USD';
  }
}
