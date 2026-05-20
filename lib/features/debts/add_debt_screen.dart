import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';
import 'package:drift/drift.dart' hide Column;
import '../../core/money.dart';
import '../../core/notification_service.dart';
import '../../core/settings_service.dart';
import '../../data/db/database.dart';
import '../../data/repositories/debt_repository.dart';

class AddDebtScreen extends ConsumerStatefulWidget {
  const AddDebtScreen({super.key});

  @override
  ConsumerState<AddDebtScreen> createState() => _AddDebtScreenState();
}

class _AddDebtScreenState extends ConsumerState<AddDebtScreen> {
  final _formKey = GlobalKey<FormState>();
  final _personController = TextEditingController();
  final _amountController = TextEditingController();
  final _notesController = TextEditingController();
  String _direction = 'owed_to_me';
  DateTime? _dueDate;

  @override
  void dispose() {
    _personController.dispose();
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365 * 5)),
    );
    if (picked != null) {
      setState(() => _dueDate = picked);
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final currency = ref.read(defaultCurrencyProvider);
    final amountMinor = Money.toMinor(
      double.tryParse(_amountController.text) ?? 0,
      currency,
    );
    final debtId = const Uuid().v4();
    final person = _personController.text.trim();
    final debt = DebtsCompanion.insert(
      id: debtId,
      direction: _direction,
      personId: person,
      originalAmountMinor: amountMinor,
      remainingAmountMinor: amountMinor,
      currencyCode: currency,
      dueDate: Value(_dueDate),
      status: 'active',
      notes: Value(_notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim()),
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    ref.read(debtRepositoryProvider).insert(debt);

    if (_dueDate != null) {
      final isOwedToMe = _direction == 'owed_to_me';
      NotificationService().scheduleDebtReminder(
        debtId: debtId,
        personName: person,
        amountMinor: amountMinor,
        currencyCode: currency,
        dueDate: _dueDate!,
        isOwedToMe: isOwedToMe,
      );
      NotificationService().scheduleOverdueReminder(
        debtId: debtId,
        personName: person,
        amountMinor: amountMinor,
        currencyCode: currency,
        dueDate: _dueDate!,
        isOwedToMe: isOwedToMe,
      );
    }

    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('New Debt'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'owed_to_me', label: Text('Lent money'), icon: Icon(Icons.call_received)),
                  ButtonSegment(value: 'owed_by_me', label: Text('Borrowed'), icon: Icon(Icons.call_made)),
                ],
                selected: {_direction},
                onSelectionChanged: (val) => setState(() => _direction = val.first),
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: _direction == 'owed_to_me'
                      ? Colors.green.withValues(alpha: 0.15)
                      : Colors.orange.withValues(alpha: 0.15),
                ),
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _personController,
                decoration: const InputDecoration(
                  labelText: 'Person / Company',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person),
                ),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Amount (${ref.watch(defaultCurrencyProvider)})',
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.attach_money),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Required';
                  if (double.tryParse(v) == null || double.parse(v) <= 0) return 'Enter a valid amount';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Due Date (optional)',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.calendar_today),
                  ),
                  child: Text(
                    _dueDate != null
                        ? '${_dueDate!.day}/${_dueDate!.month}/${_dueDate!.year}'
                        : 'Tap to select',
                    style: TextStyle(
                      color: _dueDate != null ? null : colorScheme.onSurface.withValues(alpha: 0.5),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _notesController,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.note),
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: colorScheme.primary,
                  foregroundColor: colorScheme.onPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Save Debt', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
