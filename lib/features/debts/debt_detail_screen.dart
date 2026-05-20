import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/money.dart';
import '../../data/db/database.dart';
import '../../data/repositories/debt_repository.dart';
import '../../domain/usecases/record_debt_payment_usecase.dart';

final _debtWatchProvider =
    StreamProvider.autoDispose.family<DebtEntity?, String>((ref, id) {
  return ref.watch(debtRepositoryProvider).watchById(id);
});

class DebtDetailScreen extends ConsumerWidget {
  final String debtId;

  const DebtDetailScreen({super.key, required this.debtId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final debtAsync = ref.watch(_debtWatchProvider(debtId));

    return debtAsync.when(
      data: (debt) {
        if (debt == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Debt')),
            body: const Center(child: Text('Debt not found.')),
          );
        }
        return _DebtDetailBody(debt: debt);
      },
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Debt')),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: const Text('Debt')),
        body: Center(child: Text('Error: $e')),
      ),
    );
  }
}

class _DebtDetailBody extends ConsumerWidget {
  final DebtEntity debt;
  const _DebtDetailBody({required this.debt});

  void _showPaymentDialog(BuildContext context, WidgetRef ref) {
    final amountController = TextEditingController();
    final colorScheme = Theme.of(context).colorScheme;
    final remaining = Money.format(debt.remainingAmountMinor, debt.currencyCode);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Record Payment'),
        content: TextField(
          controller: amountController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Amount (${debt.currencyCode})',
            border: const OutlineInputBorder(),
            hintText: '$remaining remaining',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final amount = double.tryParse(amountController.text);
              if (amount == null || amount <= 0) return;
              ref.read(recordDebtPaymentUseCaseProvider).execute(
                debtId: debt.id,
                amountMinor: Money.toMinor(amount, debt.currencyCode),
                currencyCode: debt.currencyCode,
                personId: debt.personId,
                direction: debt.direction,
              );
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: colorScheme.primary,
              foregroundColor: colorScheme.onPrimary,
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isOwedToMe = debt.direction == 'owed_to_me';
    final isSettled = debt.status == 'settled';

    final paymentsAsync = ref.watch(
      StreamProvider.autoDispose((ref) =>
          ref.watch(debtRepositoryProvider).watchPaymentsForDebt(debt.id)),
    );

    return Scaffold(
      appBar: AppBar(title: Text(debt.personId)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Summary card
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
                  // Status badges
                  Row(
                    children: [
                      _Badge(
                        label: isOwedToMe ? 'Owed to me' : 'Owed by me',
                        color: isOwedToMe ? Colors.green.shade600 : Colors.orange.shade700,
                      ),
                      const SizedBox(width: 8),
                      if (isSettled)
                        _Badge(label: 'Settled', color: Colors.grey)
                      else if (debt.dueDate != null &&
                          debt.dueDate!.isBefore(DateTime.now()))
                        _Badge(label: 'Overdue', color: Colors.red.shade600)
                      else if (debt.dueDate != null &&
                          debt.dueDate!.difference(DateTime.now()).inDays <= 3)
                        _Badge(label: 'Due soon', color: Colors.orange.shade700),
                    ],
                  ),
                  const SizedBox(height: 24),

                  _buildLabel('Remaining'),
                  Text(
                    '${Money.format(debt.remainingAmountMinor, debt.currencyCode)} ${debt.currencyCode}',
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  _buildLabel('Original Amount'),
                  Text(
                    '${Money.format(debt.originalAmountMinor, debt.currencyCode)} ${debt.currencyCode}',
                    style: TextStyle(
                        fontSize: 16,
                        color: colorScheme.onSurface.withValues(alpha: 0.7)),
                  ),

                  // Progress bar
                  if (!isSettled && debt.originalAmountMinor > 0) ...[
                    const SizedBox(height: 16),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: 1.0 -
                            (debt.remainingAmountMinor /
                                debt.originalAmountMinor),
                        backgroundColor: colorScheme.surfaceContainerHighest,
                        color: isOwedToMe
                            ? Colors.green.shade600
                            : Colors.orange.shade700,
                        minHeight: 6,
                      ),
                    ),
                  ],

                  if (debt.dueDate != null) ...[
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        _buildLabel('Due Date'),
                        if (debt.status == 'active' &&
                            debt.dueDate!.isBefore(DateTime.now())) ...[
                          const SizedBox(width: 8),
                          Text(
                            '(${DateTime.now().difference(debt.dueDate!).inDays}d overdue)',
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.red),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _formatDate(debt.dueDate!),
                      style: TextStyle(
                        fontSize: 16,
                        color: debt.status == 'active' &&
                                debt.dueDate!.isBefore(DateTime.now())
                            ? Colors.red
                            : colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                  if (debt.notes != null) ...[
                    const SizedBox(height: 16),
                    _buildLabel('Notes'),
                    Text(debt.notes!, style: const TextStyle(fontSize: 14)),
                  ],
                ],
              ),
            ),

            if (!isSettled) ...[
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () => _showPaymentDialog(context, ref),
                icon: const Icon(Icons.payments),
                label: const Text('Record Payment'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: colorScheme.primary,
                  foregroundColor: colorScheme.onPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],

            const SizedBox(height: 32),
            Text(
              'Payment History',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            paymentsAsync.when(
              data: (payments) {
                if (payments.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'No payments recorded yet.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: colorScheme.onSurface.withValues(alpha: 0.5)),
                    ),
                  );
                }
                return Column(
                  children: payments.map((p) {
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      elevation: 1,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 4),
                        leading: Icon(Icons.payment,
                            color: colorScheme.primary),
                        title: Text(
                          '${Money.format(p.amountMinor, p.currencyCode)} ${p.currencyCode}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          _formatDate(p.createdAt),
                          style: TextStyle(
                              color: colorScheme.onSurface
                                  .withValues(alpha: 0.6)),
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Text('Error: $err'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: const TextStyle(
            fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey),
      ),
    );
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;
  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(fontWeight: FontWeight.w600, color: color, fontSize: 13),
      ),
    );
  }
}
