import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/money.dart';
import '../../data/db/database.dart';
import 'debts_list_provider.dart';

int _sortByUrgency(DebtEntity a, DebtEntity b, DateTime now) {
  if (a.status == 'settled' && b.status != 'settled') return 1;
  if (b.status == 'settled' && a.status != 'settled') return -1;

  final aOverdue = a.dueDate != null && a.dueDate!.isBefore(now) && a.status == 'active';
  final bOverdue = b.dueDate != null && b.dueDate!.isBefore(now) && b.status == 'active';
  if (aOverdue && !bOverdue) return -1;
  if (bOverdue && !aOverdue) return 1;

  if (a.dueDate != null && b.dueDate != null) {
    return a.dueDate!.compareTo(b.dueDate!);
  }
  if (a.dueDate != null) return -1;
  if (b.dueDate != null) return 1;
  return 0;
}

class DebtsScreen extends ConsumerWidget {
  const DebtsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final debtsAsync = ref.watch(debtsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Debts'),
      ),
      body: debtsAsync.when(
        data: (debts) {
          if (debts.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.handshake_outlined, size: 64, color: colorScheme.onSurface.withValues(alpha: 0.3)),
                  const SizedBox(height: 16),
                  Text(
                    'No debts yet',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colorScheme.onSurface.withValues(alpha: 0.5),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Track money you lent or borrowed.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurface.withValues(alpha: 0.4),
                    ),
                  ),
                ],
              ),
            );
          }

          final now = DateTime.now();
          final owedToMe =
              debts.where((d) => d.direction == 'owed_to_me').toList()
                ..sort((a, b) => _sortByUrgency(a, b, now));
          final owedByMe =
              debts.where((d) => d.direction == 'owed_by_me').toList()
                ..sort((a, b) => _sortByUrgency(a, b, now));

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (owedToMe.isNotEmpty) ...[
                _SectionHeader(title: 'Owed to me', color: Colors.green),
                ...owedToMe.map((d) => _DebtCard(debt: d)),
              ],
              if (owedByMe.isNotEmpty) ...[
                const SizedBox(height: 16),
                _SectionHeader(title: 'Owed by me', color: Colors.orange),
                ...owedByMe.map((d) => _DebtCard(debt: d)),
              ],
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Error: $err')),
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'debts_fab',
        onPressed: () => context.go('/debts/add'),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final Color color;

  const _SectionHeader({required this.title, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 18,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: color,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

class _DebtCard extends StatelessWidget {
  final DebtEntity debt;

  const _DebtCard({required this.debt});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isOwedToMe = debt.direction == 'owed_to_me';
    final isSettled = debt.status == 'settled';
    final remaining = Money.format(debt.remainingAmountMinor, debt.currencyCode);
    final progress = debt.originalAmountMinor > 0
        ? 1.0 - (debt.remainingAmountMinor / debt.originalAmountMinor)
        : 0.0;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      elevation: 1,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => context.go('/debts/${debt.id}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    isOwedToMe ? Icons.call_received : Icons.call_made,
                    color: isOwedToMe ? Colors.green : Colors.orange,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      debt.personId,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                    ),
                  ),
                  Text(
                    '$remaining ${debt.currencyCode}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: isSettled
                          ? colorScheme.onSurface.withValues(alpha: 0.5)
                          : isOwedToMe
                              ? Colors.green
                              : Colors.orange,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (!isSettled) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    backgroundColor: colorScheme.surfaceContainerHighest,
                    color: isOwedToMe ? Colors.green : Colors.orange,
                    minHeight: 4,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                children: [
                  if (debt.dueDate != null) ...[
                    Icon(
                      Icons.calendar_today,
                      size: 14,
                      color: _dueColor(debt, colorScheme),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _formatDate(debt.dueDate!),
                      style: TextStyle(
                        fontSize: 13,
                        color: _dueColor(debt, colorScheme),
                        fontWeight: _isOverdue(debt) ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                    if (_isOverdue(debt)) ...[
                      const SizedBox(width: 4),
                      Text(
                        '(${_daysDifference(debt)}d)',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                    const SizedBox(width: 12),
                  ],
                  _StatusBadge(debt: debt),
                  const Spacer(),
                  Text(
                    'Original: ${Money.format(debt.originalAmountMinor, debt.currencyCode)} ${debt.currencyCode}',
                    style: TextStyle(fontSize: 12, color: colorScheme.onSurface.withValues(alpha: 0.45)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _isOverdue(DebtEntity debt) {
    return debt.status == 'active' &&
        debt.dueDate != null &&
        debt.dueDate!.isBefore(DateTime.now());
  }

  bool _isDueSoon(DebtEntity debt) {
    if (debt.status != 'active' || debt.dueDate == null) return false;
    final diff = debt.dueDate!.difference(DateTime.now()).inDays;
    return diff >= 0 && diff <= 3;
  }

  int _daysDifference(DebtEntity debt) {
    if (debt.dueDate == null) return 0;
    return DateTime.now().difference(debt.dueDate!).inDays;
  }

  Color _dueColor(DebtEntity debt, ColorScheme colorScheme) {
    if (_isOverdue(debt)) return Colors.red;
    if (_isDueSoon(debt)) return Colors.orange;
    return colorScheme.onSurface.withValues(alpha: 0.6);
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}

class _StatusBadge extends StatelessWidget {
  final DebtEntity debt;

  const _StatusBadge({required this.debt});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final isOverdue = debt.status == 'active' &&
        debt.dueDate != null &&
        debt.dueDate!.isBefore(now);
    final isDueSoon = debt.status == 'active' &&
        debt.dueDate != null &&
        !debt.dueDate!.isBefore(now) &&
        debt.dueDate!.difference(now).inDays <= 3;
    final isSettled = debt.status == 'settled';

    String label;
    Color color;
    Color bgColor;

    if (isSettled) {
      label = 'Settled';
      color = Colors.grey;
      bgColor = Colors.grey.withValues(alpha: 0.15);
    } else if (isOverdue) {
      label = 'Overdue';
      color = Colors.red;
      bgColor = Colors.red.withValues(alpha: 0.1);
    } else if (isDueSoon) {
      label = 'Due soon';
      color = Colors.orange;
      bgColor = Colors.orange.withValues(alpha: 0.1);
    } else {
      label = 'Active';
      color = debt.direction == 'owed_to_me' ? Colors.green : Colors.orange;
      bgColor = color.withValues(alpha: 0.1);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
