import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/money.dart';
import '../../data/db/database.dart';
import '../../data/repositories/ledger_repository.dart';
import 'ledger_list_provider.dart';

class LedgerScreen extends ConsumerWidget {
  const LedgerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactionsAsync = ref.watch(ledgerTransactionsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ledger'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'ledger_fab',
        onPressed: () => context.push('/add-transaction'),
        icon: const Icon(Icons.add),
        label: const Text('Add'),
      ),
      body: transactionsAsync.when(
        data: (transactions) {
          if (transactions.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.receipt_long_outlined, size: 64,
                      color: colorScheme.onSurface.withValues(alpha: 0.25)),
                  const SizedBox(height: 16),
                  Text('No transactions yet',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colorScheme.onSurface.withValues(alpha: 0.5),
                      )),
                  const SizedBox(height: 8),
                  Text(
                    'Confirm drafts from the Inbox,\nor add a transaction manually.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurface.withValues(alpha: 0.4),
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () => context.push('/add-transaction'),
                    icon: const Icon(Icons.add),
                    label: const Text('Add Manually'),
                  ),
                ],
              ),
            );
          }

          final grouped = _groupByDate(transactions);

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(ledgerTransactionsProvider),
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: grouped.length,
              itemBuilder: (context, index) {
                final item = grouped[index];
                if (item is _DateGroup) {
                  return _DateHeader(group: item);
                }
                final tx = item as LedgerTransactionEntity;
                return _SwipeToDeleteTile(
                  tx: tx,
                  onDelete: () async {
                    await ref.read(ledgerRepositoryProvider).deleteTransaction(tx.id);
                  },
                );
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Error: $err')),
      ),
    );
  }

  List<Object> _groupByDate(List<LedgerTransactionEntity> transactions) {
    final result = <Object>[];
    DateTime? lastDate;
    _DateGroup? currentGroup;

    for (final tx in transactions) {
      final txDay = DateTime(tx.createdAt.year, tx.createdAt.month, tx.createdAt.day);
      if (lastDate == null || txDay != lastDate) {
        currentGroup = _DateGroup(date: txDay, transactions: []);
        result.add(currentGroup);
        lastDate = txDay;
      }
      currentGroup!.transactions.add(tx);
      result.add(tx);
    }
    return result;
  }
}

class _DateGroup {
  final DateTime date;
  final List<LedgerTransactionEntity> transactions;

  _DateGroup({required this.date, required this.transactions});

  int get netMinor => transactions.fold(0, (sum, tx) {
        if (tx.type == 'income') return sum + tx.amountMinor;
        if (tx.type == 'expense') return sum - tx.amountMinor;
        return sum;
      });
}

class _DateHeader extends StatelessWidget {
  final _DateGroup group;

  const _DateHeader({required this.group});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final net = group.netMinor;
    final netColor = net >= 0 ? Colors.green.shade600 : colorScheme.error;
    final currency = group.transactions.isNotEmpty
        ? group.transactions.first.currencyCode
        : 'USD';
    final netStr = '${net >= 0 ? '+' : '-'}${Money.format(net.abs(), currency)}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
      child: Row(
        children: [
          Text(
            _formatDate(group.date),
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Divider(
              color: colorScheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            netStr,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: netColor,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    if (date == today) return 'Today';
    if (date == yesterday) return 'Yesterday';

    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
                    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final sameYear = date.year == now.year;
    return sameYear
        ? '${date.day} ${months[date.month - 1]}'
        : '${date.day} ${months[date.month - 1]} ${date.year}';
  }
}

class _SwipeToDeleteTile extends ConsumerWidget {
  final LedgerTransactionEntity tx;
  final Future<void> Function() onDelete;

  const _SwipeToDeleteTile({required this.tx, required this.onDelete});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;

    return Dismissible(
      key: Key(tx.id),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: colorScheme.error,
          borderRadius: BorderRadius.circular(14),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete_outline, color: Colors.white, size: 24),
      ),
      confirmDismiss: (_) => showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Delete Transaction'),
          content: const Text('This will permanently remove this transaction from your ledger.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(foregroundColor: colorScheme.error),
              child: const Text('Delete'),
            ),
          ],
        ),
      ),
      onDismissed: (_) => onDelete(),
      child: _TransactionCard(transaction: tx),
    );
  }
}

class _TransactionCard extends StatelessWidget {
  final LedgerTransactionEntity transaction;

  const _TransactionCard({required this.transaction});

  IconData _typeIcon() {
    return switch (transaction.type) {
      'income' => Icons.arrow_downward,
      'expense' => Icons.arrow_upward,
      'transfer' => Icons.swap_horiz,
      'debt_payment' => Icons.payments,
      _ => Icons.help_outline,
    };
  }

  Color _typeColor(ColorScheme cs) {
    return switch (transaction.type) {
      'income' => Colors.green.shade600,
      'expense' => cs.error,
      'transfer' => cs.primary,
      'debt_payment' => Colors.orange.shade700,
      _ => cs.onSurface,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final iconColor = _typeColor(colorScheme);
    final amount = Money.format(transaction.amountMinor, transaction.currencyCode);
    final prefix = switch (transaction.type) {
      'income' => '+',
      'expense' => '-',
      _ => '',
    };
    final title = transaction.counterpartyId?.isNotEmpty == true
        ? transaction.counterpartyId!
        : transaction.type.capitalize();

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      elevation: 1,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: iconColor.withValues(alpha: 0.1),
          child: Icon(_typeIcon(), color: iconColor, size: 22),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Row(
          children: [
            if (transaction.notes?.isNotEmpty == true) ...[
              Expanded(
                child: Text(
                  transaction.notes!,
                  style: TextStyle(
                    fontSize: 12,
                    color: colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ] else if (transaction.categoryId?.isNotEmpty == true) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  transaction.categoryId!,
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ],
          ],
        ),
        trailing: Text(
          '$prefix$amount ${transaction.currencyCode}',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 15,
            color: iconColor,
          ),
        ),
      ),
    );
  }
}

extension _StringCapitalize on String {
  String capitalize() {
    if (isEmpty) return this;
    return '${this[0].toUpperCase()}${substring(1)}';
  }
}
