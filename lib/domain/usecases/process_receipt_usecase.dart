import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/storage_manager_service.dart';
import '../../platform_bridge/platform_intelligence.dart';
import 'receipt_parser_service.dart';
import 'ai_refinement_service.dart';
import '../../data/db/database.dart';
import '../../data/repositories/draft_repository.dart';
import '../../data/db/database_provider.dart';

final processReceiptUseCaseProvider = Provider((ref) {
  return ProcessReceiptUseCase(
    ref.watch(storageManagerProvider),
    ref.watch(platformIntelligenceProvider),
    ref.watch(receiptParserProvider),
    ref.watch(aiRefinementProvider),
    ref.watch(draftRepositoryProvider),
    ref.watch(appDatabaseProvider),
  );
});

class ProcessReceiptUseCase {
  final StorageManagerService _storage;
  final PlatformIntelligence _intelligence;
  final ReceiptParserService _parser;
  final AiRefinementService _aiRefinement;
  final DraftRepository _draftRepository;
  final AppDatabase _db;

  ProcessReceiptUseCase(
    this._storage,
    this._intelligence,
    this._parser,
    this._aiRefinement,
    this._draftRepository,
    this._db,
  );

  Future<void> execute(String originalImagePath) async {
    final sw = Stopwatch()..start();
    debugPrint('══════════════════════════════════════');
    debugPrint('[OCR] START pipeline');
    debugPrint('[OCR] Step 0: Image path = $originalImagePath');

    final compressedPath = await _storage.compressAndSaveImage(originalImagePath);
    debugPrint('[OCR] Step 1: Compressed → $compressedPath (${sw.elapsedMilliseconds}ms)');

    final attachmentId = const Uuid().v4();
    await _db.into(_db.attachments).insert(AttachmentsCompanion.insert(
      id: attachmentId,
      localPath: compressedPath,
      mimeType: 'image/jpeg',
      createdAt: DateTime.now(),
    ));
    debugPrint('[OCR] Step 2: Attachment saved id=$attachmentId');

    final structuredOcr = await _intelligence.extractStructuredText(compressedPath);
    final rawText = structuredOcr.fullText;
    debugPrint('[OCR] Step 3: ML Kit OCR complete (${sw.elapsedMilliseconds}ms)');
    debugPrint('[OCR]   Blocks: ${structuredOcr.blocks.length}');
    debugPrint('[OCR]   Lines:  ${structuredOcr.allLines.length}');
    debugPrint('[OCR]   Raw text preview: "${rawText.length > 200 ? '${rawText.substring(0, 200)}...' : rawText}"');

    final parsedReceipt = _parser.parse(structuredOcr);
    debugPrint('[OCR] Step 4: Parser complete (${sw.elapsedMilliseconds}ms)');
    debugPrint('[OCR]   Merchant: ${parsedReceipt.merchant ?? "NOT FOUND"}');
    debugPrint('[OCR]   Date:     ${parsedReceipt.date?.toString() ?? "NOT FOUND"}');
    debugPrint('[OCR]   Totals:   ${parsedReceipt.totals}');
    debugPrint('[OCR]   Items:    ${parsedReceipt.items.length}');
    debugPrint('[OCR]   Payment:  ${parsedReceipt.payment?.method ?? "NOT FOUND"} ${parsedReceipt.payment?.last4 ?? ""}');
    debugPrint('[OCR]   Currency: ${parsedReceipt.currency ?? "NOT FOUND"}');
    debugPrint('[OCR]   Warnings: ${parsedReceipt.warnings}');

    String? detectedLang;
    try {
      detectedLang = await _intelligence.identifyLanguage(rawText);
    } catch (_) {
      detectedLang = RegExp(r'[\u0600-\u06FF]').allMatches(rawText).length > 5 ? 'ar' : 'en';
    }
    debugPrint('[OCR] Step 5: Language = $detectedLang');

    final parsedMap = _parser.parseRawText(rawText);
    final refinedMap = await _aiRefinement.refineDraftDataWithDb(
      rawText,
      parsedMap,
      _db,
    );
    debugPrint('[OCR] Step 6: Refinement complete (${sw.elapsedMilliseconds}ms)');

    final total = refinedMap['total'] as double?;
    final amountMinor = total != null ? (total * 100).toInt() : null;
    final actionType = (refinedMap['actionType'] as String?) ?? parsedReceipt.actionType;
    final confidence = (refinedMap['confidence'] as double?) ?? (parsedReceipt.warnings.isEmpty ? 0.8 : 0.5);
    final currency = (refinedMap['currency'] as String?) ??
        parsedReceipt.currency ??
        (detectedLang == 'ar' ? 'EGP' : 'USD');

    final warningsList = (refinedMap['warnings'] as List<String>?) ?? parsedReceipt.warnings;
    final warningsJson = warningsList.isNotEmpty ? jsonEncode(warningsList) : null;

    final lineItems = refinedMap['lineItems'] as List<Map<String, dynamic>>?;

    final paymentMethod = refinedMap['paymentMethod'] as String? ??
        parsedReceipt.payment?.method;

    final categoryHint = lineItems != null && lineItems.isNotEmpty
        ? _guessCategory(lineItems)
        : null;

    debugPrint('[OCR] Step 7: Building draft');
    debugPrint('[OCR]   Action:   $actionType');
    debugPrint('[OCR]   Amount:   $amountMinor minor ($currency)');
    debugPrint('[OCR]   Merchant: ${refinedMap['merchant'] ?? parsedReceipt.merchant ?? "NOT FOUND"}');
    debugPrint('[OCR]   Payment:  $paymentMethod');
    debugPrint('[OCR]   Category: ${categoryHint ?? "none"}');
    debugPrint('[OCR]   Confidence: ${(confidence * 100).round()}%');
    debugPrint('[OCR]   Line items: ${lineItems?.length ?? 0}');
    debugPrint('[OCR]   Warnings: ${warningsList.length}');

    final draft = DraftActionEntity(
      id: const Uuid().v4(),
      sourceType: 'ocr',
      rawText: rawText,
      normalizedText: lineItems != null ? jsonEncode(lineItems) : null,
      rawAttachmentPath: compressedPath,
      proposedActionType: actionType,
      amountMinor: amountMinor,
      currencyCode: currency,
      merchantOrPerson: refinedMap['merchant'] as String? ??
          parsedReceipt.merchant ??
          _appendPayment(paymentMethod),
      transactionDate: refinedMap['date'] as DateTime? ?? parsedReceipt.date,
      status: 'pending',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      confidence: confidence,
      warningsJson: warningsJson,
      categoryHint: categoryHint,
    );

    await _draftRepository.addDummyDraft(draft);
    debugPrint('[OCR] DONE — draft id=${draft.id} (total ${sw.elapsedMilliseconds}ms)');
    debugPrint('══════════════════════════════════════');
  }

  String? _appendPayment(String? method) {
    if (method == null) return 'Unknown Transaction';
    return 'Unknown Transaction ($method)';
  }

  String? _guessCategory(List<Map<String, dynamic>> items) {
    final allText = items.map((i) => (i['description'] as String?)?.toLowerCase() ?? '').join(' ');
    if (RegExp(r'(food|restaurant|cafe|coffee|pizza|burger|meal|dining|grill)', caseSensitive: false).hasMatch(allText)) return 'Food & Dining';
    if (RegExp(r'(grocer|supermarket|market|vegetable|fruit)', caseSensitive: false).hasMatch(allText)) return 'Groceries';
    if (RegExp(r'(gas|fuel|petrol|diesel)', caseSensitive: false).hasMatch(allText)) return 'Fuel';
    if (RegExp(r'(pharmacy|medicine|drug|health|hospital|clinic)', caseSensitive: false).hasMatch(allText)) return 'Health';
    if (RegExp(r'(transport|taxi|uber|careem|bus|metro|train)', caseSensitive: false).hasMatch(allText)) return 'Transport';
    if (RegExp(r'(cloth|shirt|shoes|fashion|wear)', caseSensitive: false).hasMatch(allText)) return 'Shopping';
    return null;
  }
}
