import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/money.dart';
import '../../core/settings_service.dart';
import '../../data/db/database.dart';
import '../../domain/usecases/process_receipt_usecase.dart';
import 'dashboard_provider.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  final _picker = ImagePicker();
  bool _isProcessing = false;

  Future<void> _pickAndProcess(ImageSource source) async {
    final image = await _picker.pickImage(source: source);
    if (image == null) return;
    setState(() => _isProcessing = true);
    try {
      await ref.read(processReceiptUseCaseProvider).execute(image.path);
      if (mounted) context.go('/inbox');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to parse receipt: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _showScanOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Take Photo'),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndProcess(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from Gallery'),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndProcess(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final now = DateTime.now();

    final monthlyAsync = ref.watch(currentMonthTransactionsProvider);
    final recentAsync = ref.watch(recentTransactionsProvider);
    final debtAsync = ref.watch(debtSummaryProvider);

    final defaultCurrency = ref.watch(defaultCurrencyProvider);
    final monthTxs = monthlyAsync.value ?? [];
    final income = monthTxs
        .where((t) => t.type == 'income')
        .fold(0, (sum, t) => sum + t.amountMinor);
    final expense = monthTxs
        .where((t) => t.type == 'expense')
        .fold(0, (sum, t) => sum + t.amountMinor);
    final net = income - expense;

    final recentTxs = recentAsync.value ?? [];
    final debt = debtAsync.value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Finance Helper'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings',
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(currentMonthTransactionsProvider);
              ref.invalidate(recentTransactionsProvider);
              ref.invalidate(debtSummaryProvider);
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Month heading
                Text(
                  '${_monthName(now.month)} ${now.year}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colorScheme.onSurface.withValues(alpha: 0.6),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),

                // Monthly summary card
                Card(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 2,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                    child: monthlyAsync.isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : IntrinsicHeight(
                            child: Row(
                              children: [
                                _StatColumn(
                                  label: 'Income',
                                  amountMinor: income,
                                  currency: defaultCurrency,
                                  color: Colors.green.shade600,
                                  prefix: '+',
                                ),
                                const VerticalDivider(width: 32),
                                _StatColumn(
                                  label: 'Expenses',
                                  amountMinor: expense,
                                  currency: defaultCurrency,
                                  color: colorScheme.error,
                                  prefix: '-',
                                ),
                                const VerticalDivider(width: 32),
                                _StatColumn(
                                  label: 'Net',
                                  amountMinor: net.abs(),
                                  currency: defaultCurrency,
                                  color: net >= 0 ? Colors.green.shade600 : colorScheme.error,
                                  prefix: net >= 0 ? '+' : '-',
                                ),
                              ],
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 16),

                // Quick actions
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _isProcessing ? null : _showScanOptions,
                        icon: const Icon(Icons.document_scanner_outlined, size: 20),
                        label: const Text('Scan Receipt'),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => context.push('/add-transaction'),
                        icon: const Icon(Icons.edit_outlined, size: 20),
                        label: const Text('Add Manually'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Debts overview (only when there are active debts)
                if (debt != null && (debt.owedToMeMinor > 0 || debt.owedByMeMinor > 0)) ...[
                  _SectionHeader(
                    title: 'Debts',
                    onTap: () => context.go('/debts'),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 1,
                    child: Column(
                      children: [
                        if (debt.owedToMeMinor > 0)
                          ListTile(
                            leading: Icon(Icons.call_received,
                                color: Colors.green.shade600, size: 20),
                            title: const Text('Owed to me'),
                            trailing: Text(
                              '+${Money.format(debt.owedToMeMinor, defaultCurrency)} $defaultCurrency',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green.shade600),
                            ),
                          ),
                        if (debt.owedToMeMinor > 0 && debt.owedByMeMinor > 0)
                          const Divider(height: 0),
                        if (debt.owedByMeMinor > 0)
                          ListTile(
                            leading: Icon(Icons.call_made,
                                color: Colors.orange.shade700, size: 20),
                            title: const Text('I owe'),
                            trailing: Text(
                              '-${Money.format(debt.owedByMeMinor, defaultCurrency)} $defaultCurrency',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.orange.shade700),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],

                // Recent activity
                _SectionHeader(
                  title: 'Recent Activity',
                  onTap: () => context.go('/ledger'),
                ),
                const SizedBox(height: 8),
                if (recentAsync.isLoading)
                  const Center(child: CircularProgressIndicator())
                else if (recentTxs.isEmpty)
                  Card(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Icon(
                            Icons.receipt_long_outlined,
                            size: 40,
                            color: colorScheme.onSurface.withValues(alpha: 0.3),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No transactions yet',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurface.withValues(alpha: 0.5),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Scan a receipt or add one manually to get started.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurface.withValues(alpha: 0.4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...recentTxs.map((tx) => _MiniTransactionTile(tx: tx)),

                const SizedBox(height: 24),
              ],
            ),
          ),
          if (_isProcessing)
            Container(
              color: Colors.black45,
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Colors.white),
                    SizedBox(height: 16),
                    Text(
                      'Analyzing Receipt...',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  // _fmt retained as no-op; use Money.format directly at callsites

  String _monthName(int month) {
    const names = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    return names[month - 1];
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback onTap;

  const _SectionHeader({required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        TextButton(
          onPressed: onTap,
          child: const Text('See all →'),
        ),
      ],
    );
  }
}

class _StatColumn extends StatelessWidget {
  final String label;
  final int amountMinor;
  final String currency;
  final Color color;
  final String prefix;

  const _StatColumn({
    required this.label,
    required this.amountMinor,
    required this.currency,
    required this.color,
    required this.prefix,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$prefix${Money.format(amountMinor, currency)}',
              style: theme.textTheme.titleMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniTransactionTile extends StatelessWidget {
  final LedgerTransactionEntity tx;

  const _MiniTransactionTile({required this.tx});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final (icon, color) = switch (tx.type) {
      'income' => (Icons.arrow_downward, Colors.green.shade600),
      'expense' => (Icons.arrow_upward, colorScheme.error),
      'transfer' => (Icons.swap_horiz, colorScheme.primary),
      'debt_payment' => (Icons.payments, Colors.orange.shade700),
      _ => (Icons.help_outline, colorScheme.onSurface),
    };

    final prefix = tx.type == 'income' ? '+' : (tx.type == 'expense' ? '-' : '');

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 1,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: CircleAvatar(
          radius: 18,
          backgroundColor: color.withValues(alpha: 0.1),
          child: Icon(icon, color: color, size: 18),
        ),
        title: Text(
          tx.counterpartyId ?? tx.type.capitalize(),
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        subtitle: Text(
          _formatDate(tx.createdAt),
          style: TextStyle(fontSize: 12, color: colorScheme.onSurface.withValues(alpha: 0.5)),
        ),
        trailing: Text(
          '$prefix${Money.format(tx.amountMinor, tx.currencyCode)} ${tx.currencyCode}',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: color),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    if (date.year == now.year && date.month == now.month && date.day == now.day) {
      return 'Today';
    }
    if (date.year == now.year && date.month == now.month && date.day == now.day - 1) {
      return 'Yesterday';
    }
    return '${date.day}/${date.month}/${date.year}';
  }
}

extension _StringExt on String {
  String capitalize() => isEmpty ? this : '${this[0].toUpperCase()}${substring(1)}';
}
