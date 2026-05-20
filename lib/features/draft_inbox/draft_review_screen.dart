import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/money.dart';
import '../../data/db/database.dart';
import '../../data/repositories/account_repository.dart';
import '../../data/repositories/draft_repository.dart';
import '../../domain/usecases/confirm_draft_usecase.dart';

class DraftReviewScreen extends ConsumerStatefulWidget {
  final String draftId;

  const DraftReviewScreen({super.key, required this.draftId});

  @override
  ConsumerState<DraftReviewScreen> createState() => _DraftReviewScreenState();
}

class _DraftReviewScreenState extends ConsumerState<DraftReviewScreen> {
  DraftActionEntity? _draft;
  bool _loading = true;

  late TextEditingController _amountController;
  late TextEditingController _merchantController;
  late TextEditingController _notesController;
  String _selectedType = 'expense';
  DateTime _selectedDate = DateTime.now();
  String? _selectedAccountId;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController();
    _merchantController = TextEditingController();
    _notesController = TextEditingController();
    _loadDraft();
    _loadDefaultAccount();
  }

  Future<void> _loadDraft() async {
    final draft = await ref.read(draftRepositoryProvider).getById(widget.draftId);
    if (!mounted) return;
    if (draft == null) {
      context.pop();
      return;
    }
    setState(() {
      _draft = draft;
      _loading = false;
      _amountController.text = draft.amountMinor != null
          ? Money.format(draft.amountMinor!, draft.currencyCode ?? 'USD')
          : '';
      _merchantController.text = draft.merchantOrPerson ?? '';
      _selectedType = draft.proposedActionType;
      _selectedDate = draft.transactionDate ?? DateTime.now();
    });
  }

  Future<void> _loadDefaultAccount() async {
    final account = await ref.read(accountRepositoryProvider).getOrCreateDefault();
    if (mounted) setState(() => _selectedAccountId = account.id);
  }

  @override
  void dispose() {
    _amountController.dispose();
    _merchantController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final draft = _draft;
    if (draft == null) return;

    final currency = draft.currencyCode ?? 'USD';
    final rawAmt = double.tryParse(_amountController.text) ?? 0;
    if (rawAmt <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid amount greater than zero.')),
      );
      return;
    }
    if (_selectedAccountId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No account selected.')),
      );
      return;
    }

    final merchant = _merchantController.text.trim();
    final notes = _notesController.text.trim();

    await ref.read(confirmDraftUseCaseProvider).execute(
      draftId: draft.id,
      amountMinor: Money.toMinor(rawAmt, currency),
      currencyCode: currency,
      type: _selectedType,
      accountId: _selectedAccountId!,
      merchantOrPerson: merchant.isEmpty ? null : merchant,
      notes: notes.isEmpty ? null : notes,
      transactionDate: _selectedDate,
    );

    if (mounted) context.pop();
  }

  Future<void> _reject() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard Draft'),
        content: const Text('This draft will be permanently discarded. Are you sure?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(ctx).colorScheme.error,
            ),
            child: const Text('Discard'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await ref.read(draftRepositoryProvider).updateDraftStatus(widget.draftId, 'rejected');
      if (mounted) context.pop();
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  List<String> _parseWarnings() {
    final json = _draft?.warningsJson;
    if (json == null || json.isEmpty) return [];
    try {
      final decoded = jsonDecode(json);
      if (decoded is List) return decoded.cast<String>();
    } catch (_) {}
    return [];
  }

  List<Map<String, dynamic>> _parseLineItems() {
    final json = _draft?.normalizedText;
    if (json == null || json.isEmpty) return [];
    try {
      final decoded = jsonDecode(json);
      if (decoded is List) return decoded.cast<Map<String, dynamic>>();
    } catch (_) {}
    return [];
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final draft = _draft!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final scaffoldBg = theme.scaffoldBackgroundColor;
    final accountsAsync = ref.watch(accountsStreamProvider);
    final warnings = _parseWarnings();
    final lineItems = _parseLineItems();
    final paymentMethod = draft.merchantOrPerson?.contains('(') == true
        ? draft.merchantOrPerson!.split('(').last.replaceAll(')', '')
        : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Review Draft'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: _ConfidenceChip(confidence: draft.confidence),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Warnings banner
            if (warnings.isNotEmpty) ...[
              Card(
                color: colorScheme.errorContainer.withValues(alpha: 0.5),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.warning_amber, size: 16, color: colorScheme.error),
                          const SizedBox(width: 6),
                          Text(
                            'Parsing warnings',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: colorScheme.error,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ...warnings.map((w) => Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              '• $w',
                              style: TextStyle(fontSize: 12, color: colorScheme.onErrorContainer),
                            ),
                          )),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Line Items section
            if (lineItems.isNotEmpty) ...[
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Line Items (${lineItems.length})',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...lineItems.take(5).map((item) {
                        final desc = item['description'] as String? ?? '';
                        final qty = item['quantity'] as double?;
                        final subtotal = item['subtotal'] as double?;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              if (qty != null) ...[
                                Text('${qty.toStringAsFixed(qty == qty.roundToDouble() ? 0 : 1)}x ',
                                    style: TextStyle(fontSize: 13, color: colorScheme.onSurface.withValues(alpha: 0.6))),
                              ],
                              Expanded(
                                child: Text(desc,
                                    style: const TextStyle(fontSize: 13),
                                    overflow: TextOverflow.ellipsis),
                              ),
                              if (subtotal != null)
                                Text(
                                  subtotal.toStringAsFixed(2),
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                                ),
                            ],
                          ),
                        );
                      }),
                      if (lineItems.length > 5)
                        Text(
                          '+ ${lineItems.length - 5} more items',
                          style: TextStyle(fontSize: 12, color: colorScheme.onSurface.withValues(alpha: 0.4)),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Payment Method badge
            if (paymentMethod != null && paymentMethod.length > 2) ...[
              Row(
                children: [
                  Icon(_paymentIcon(paymentMethod), size: 16, color: colorScheme.primary),
                  const SizedBox(width: 6),
                  Text(
                    paymentMethod,
                    style: TextStyle(fontSize: 13, color: colorScheme.primary, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],

            // Edit card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: colorScheme.shadow.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Extracted Details',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Action Type
                  _label('Action Type'),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedType,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: scaffoldBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'expense', child: Text('Expense')),
                      DropdownMenuItem(value: 'income', child: Text('Income')),
                      DropdownMenuItem(value: 'transfer', child: Text('Transfer')),
                      DropdownMenuItem(value: 'debt_payment', child: Text('Debt Payment')),
                      DropdownMenuItem(value: 'unknown', child: Text('Unknown')),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedType = val);
                    },
                  ),
                  const SizedBox(height: 20),

                  // Amount
                  _label('Amount'),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _amountController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: scaffoldBg,
                      prefixText: '${draft.currencyCode ?? 'USD'} ',
                      hintText: '0.00',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Merchant
                  _label('Merchant / Person'),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _merchantController,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: scaffoldBg,
                      hintText: 'e.g. Starbucks, John',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Date
                  _label('Transaction Date'),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: _pickDate,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                        color: scaffoldBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.calendar_today, size: 18, color: colorScheme.primary),
                          const SizedBox(width: 12),
                          Text(_formatDate(_selectedDate)),
                          const Spacer(),
                          Icon(Icons.edit, size: 16,
                              color: colorScheme.onSurface.withValues(alpha: 0.4)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Account
                  _label('Account'),
                  const SizedBox(height: 8),
                  accountsAsync.when(
                    data: (accounts) {
                      if (accounts.isEmpty) {
                        return Text(
                          'No accounts available.',
                          style: TextStyle(
                              color: colorScheme.onSurface.withValues(alpha: 0.5)),
                        );
                      }
                      return DropdownButtonFormField<String>(
                        initialValue: _selectedAccountId,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: scaffoldBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        items: accounts
                            .map((a) => DropdownMenuItem(
                                  value: a.id,
                                  child: Text('${a.name} (${a.currencyCode})'),
                                ))
                            .toList(),
                        onChanged: (v) => setState(() => _selectedAccountId = v),
                      );
                    },
                    loading: () => const LinearProgressIndicator(),
                    error: (_, _) => const Text('Failed to load accounts'),
                  ),
                  const SizedBox(height: 20),

                  // Notes
                  _label('Notes (optional)'),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _notesController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: scaffoldBg,
                      hintText: 'Add a note...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),

                  // Raw OCR text expander
                  if (draft.rawText?.isNotEmpty == true) ...[
                    const SizedBox(height: 16),
                    _RawTextExpander(rawText: draft.rawText!),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: _confirm,
              style: ElevatedButton.styleFrom(
                backgroundColor: colorScheme.primary,
                foregroundColor: colorScheme.onPrimary,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text(
                'Confirm into Ledger',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _reject,
              style: TextButton.styleFrom(foregroundColor: colorScheme.error),
              child: const Text('Reject & Discard'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String text) => Text(
        text,
        style: const TextStyle(
            fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey),
      );

  String _formatDate(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  IconData _paymentIcon(String method) {
    final lower = method.toLowerCase();
    if (lower.contains('visa')) return Icons.credit_card;
    if (lower.contains('mastercard') || lower.contains('master')) return Icons.credit_card;
    if (lower.contains('amex') || lower.contains('american')) return Icons.credit_card;
    if (lower.contains('cash')) return Icons.money;
    if (lower.contains('card') || lower.contains('credit') || lower.contains('debit')) return Icons.credit_card;
    return Icons.payment;
  }
}

class _ConfidenceChip extends StatelessWidget {
  final double confidence;
  const _ConfidenceChip({required this.confidence});

  @override
  Widget build(BuildContext context) {
    final pct = (confidence * 100).round();
    final Color color;
    if (confidence >= 0.8) {
      color = Colors.green.shade600;
    } else if (confidence >= 0.6) {
      color = Colors.orange.shade700;
    } else {
      color = Theme.of(context).colorScheme.error;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        '$pct% confident',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }
}

class _RawTextExpander extends StatefulWidget {
  final String rawText;
  const _RawTextExpander({required this.rawText});

  @override
  State<_RawTextExpander> createState() => _RawTextExpanderState();
}

class _RawTextExpanderState extends State<_RawTextExpander> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          child: Row(
            children: [
              Icon(
                _expanded ? Icons.expand_less : Icons.expand_more,
                size: 16,
                color: colorScheme.onSurface.withValues(alpha: 0.5),
              ),
              const SizedBox(width: 4),
              Text(
                'Raw OCR text',
                style: TextStyle(
                  fontSize: 12,
                  color: colorScheme.onSurface.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
        ),
        if (_expanded) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              widget.rawText,
              style: TextStyle(
                fontSize: 11,
                fontFamily: 'monospace',
                color: colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
