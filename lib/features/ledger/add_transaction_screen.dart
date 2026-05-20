import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/money.dart';
import '../../core/settings_service.dart';
import '../../data/db/database.dart';
import '../../data/repositories/account_repository.dart';
import '../../data/repositories/ledger_repository.dart';

class AddTransactionScreen extends ConsumerStatefulWidget {
  const AddTransactionScreen({super.key});

  @override
  ConsumerState<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends ConsumerState<AddTransactionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _merchantController = TextEditingController();
  final _notesController = TextEditingController();
  late final TextEditingController _currencyController;

  String _selectedType = 'expense';
  DateTime _selectedDate = DateTime.now();
  String? _selectedAccountId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final defaultCurrency = ref.read(defaultCurrencyProvider);
    _currencyController = TextEditingController(text: defaultCurrency);
    _loadDefaultAccount();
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
    _currencyController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedAccountId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No account found. Please try again.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final currency = _currencyController.text.trim().toUpperCase();
      final amountMinor = Money.toMinor(double.parse(_amountController.text), currency);
      final merchant = _merchantController.text.trim();
      final notes = _notesController.text.trim();

      await ref.read(ledgerRepositoryProvider).insertLedgerTransaction(
        LedgerTransactionsCompanion.insert(
          id: const Uuid().v4(),
          type: _selectedType,
          amountMinor: amountMinor,
          currencyCode: currency.isEmpty ? 'USD' : currency,
          accountId: _selectedAccountId!,
          counterpartyId: Value(merchant.isEmpty ? null : merchant),
          notes: Value(notes.isEmpty ? null : notes),
          sourceDraftId: const Value(null),
          createdAt: _selectedDate,
          updatedAt: DateTime.now(),
        ),
      );

      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final scaffoldBg = theme.scaffoldBackgroundColor;
    final accountsAsync = ref.watch(accountsStreamProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Add Transaction')),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Type selector
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 1,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _label('Transaction Type'),
                      const SizedBox(height: 8),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'expense', label: Text('Expense'), icon: Icon(Icons.arrow_upward, size: 16)),
                          ButtonSegment(value: 'income', label: Text('Income'), icon: Icon(Icons.arrow_downward, size: 16)),
                          ButtonSegment(value: 'transfer', label: Text('Transfer'), icon: Icon(Icons.swap_horiz, size: 16)),
                        ],
                        selected: {_selectedType},
                        onSelectionChanged: (set) => setState(() => _selectedType = set.first),
                        style: ButtonStyle(
                          shape: WidgetStateProperty.all(
                            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Amount
                      _label('Amount'),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextFormField(
                              controller: _currencyController,
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: scaffoldBg,
                                hintText: 'USD',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              textCapitalization: TextCapitalization.characters,
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) return 'Required';
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 5,
                            child: TextFormField(
                              controller: _amountController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: scaffoldBg,
                                hintText: '0.00',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) return 'Required';
                                final amt = double.tryParse(v);
                                if (amt == null || amt <= 0) return 'Enter a valid amount';
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Merchant
                      _label('Merchant / Person'),
                      const SizedBox(height: 8),
                      TextFormField(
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
                      _label('Date'),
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
                              Text(
                                _formatDate(_selectedDate),
                                style: theme.textTheme.bodyMedium,
                              ),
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
                            return const Text('No accounts — tap Save to create default.');
                          }
                          if (_selectedAccountId == null && accounts.isNotEmpty) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (mounted) setState(() => _selectedAccountId = accounts.first.id);
                            });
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
                            items: accounts.map((a) => DropdownMenuItem(
                              value: a.id,
                              child: Text('${a.name} (${a.currencyCode})'),
                            )).toList(),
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
                      TextFormField(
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
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 28),
              ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: colorScheme.primary,
                  foregroundColor: colorScheme.onPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: _saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Save Transaction', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String text) {
    return Text(
      text,
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey),
    );
  }

  String _formatDate(DateTime date) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }
}
