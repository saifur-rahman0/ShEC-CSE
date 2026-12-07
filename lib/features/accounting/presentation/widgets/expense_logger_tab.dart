import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../../../backend/services/accounting_service.dart';
import '../../utils/financial_analytics.dart';
import '../bloc/accounting_bloc.dart';
import '../bloc/accounting_state.dart';
import '../bloc/accounting_event.dart';
import '../../../profile/models/profile_state.dart';
import 'package:ShEC_CSE/features/permissions/services/permissions_service.dart';
import 'payment_dialogs.dart';

class ExpenseLoggerTab extends StatefulWidget {
  const ExpenseLoggerTab({super.key});

  @override
  State<ExpenseLoggerTab> createState() => _ExpenseLoggerTabState();
}

class _ExpenseLoggerTabState extends State<ExpenseLoggerTab> {
  String _expenseFilter = 'all';
  String _searchQuery = '';
  String _sortBy = 'newest'; // 'newest' | 'highest' | 'lowest'

  static const Map<String, Color> _categoryColors = {
    'monthly': Color(0xFF6366F1),
    'event': Color(0xFFF59E0B),
    'yearly': Color(0xFF06B6D4),
    'others': Color(0xFF8B5CF6),
  };

  bool get _isAdmin {
    final profile = currentProfile.value;
    return profile.role == UserRole.superUser ||
        (profile.role == UserRole.committeeMember &&
            (PermissionsService.currentPermissions.value?.canManageAccounting ?? false)) ||
        profile.designation == 'Treasurer' ||
        profile.designation == 'President' ||
        profile.designation == 'Vice President';
  }

  bool _isCreator(ClubExpense expense) {
    return currentProfile.value.id == expense.recordedBy || _isAdmin;
  }

  void _showAddExpenseDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return BlocProvider.value(
          value: context.read<AccountingBloc>(),
          child: const AddExpenseDialog(),
        );
      },
    );
  }

  void _showEditExpenseDialog(BuildContext context, ClubExpense expense) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return BlocProvider.value(
          value: context.read<AccountingBloc>(),
          child: EditExpenseDialog(expense: expense),
        );
      },
    );
  }

  void _showDeleteConfirmationDialog(BuildContext context, ClubExpense expense) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        final colors = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Delete Expense Log?'),
          content: Text(
              'Are you sure you want to delete the expense of ৳ ${expense.amount.toStringAsFixed(0)} logged for "${expense.description}"? This action cannot be undone.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                context.read<AccountingBloc>().add(DeleteExpenseSubmitted(expense.id));
                Navigator.pop(dialogContext);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.error,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
  }

  Widget _filterChip(String filterVal, String label, ColorScheme colors) {
    final isSelected = _expenseFilter == filterVal;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) {
          setState(() => _expenseFilter = filterVal);
        }
      },
      selectedColor: colors.primary.withValues(alpha: 0.15),
      labelStyle: TextStyle(
        color: isSelected ? colors.primary : colors.onSurface.withValues(alpha: 0.7),
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
    );
  }

  Widget _buildSummaryStrip(List<ClubExpense> filtered, ColorScheme colors) {
    final total = filtered.fold<double>(0.0, (s, e) => s + e.amount);
    final avg = filtered.isNotEmpty ? total / filtered.length : 0.0;
    final slices = FinancialAnalytics.buildExpenseSlices(filtered);
    final top = slices.isNotEmpty ? slices.first : null;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.error.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _kpiCell(
                  label: 'Filtered Outflow',
                  value: '৳ ${total.toStringAsFixed(0)}',
                  valueColor: colors.error,
                ),
              ),
              Expanded(
                child: _kpiCell(
                  label: 'Avg Ticket (${filtered.length})',
                  value: '৳ ${avg.toStringAsFixed(0)}',
                  valueColor: colors.onSurface,
                ),
              ),
              Expanded(
                child: _kpiCell(
                  label: 'Top Category',
                  value: top != null
                      ? '${top.label} (${top.percentage.toStringAsFixed(0)}%)'
                      : 'N/A',
                  valueColor: colors.primary,
                  alignEnd: true,
                ),
              ),
            ],
          ),
          if (slices.isNotEmpty && total > 0) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 8,
                child: Row(
                  children: slices.map((s) {
                    final flex = (s.percentage * 10).round().clamp(1, 1000);
                    final color = _categoryColors[s.key] ?? colors.error;
                    return Expanded(
                      flex: flex,
                      child: Container(color: color),
                    );
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: slices.map((s) {
                final color = _categoryColors[s.key] ?? colors.error;
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${s.label} ${s.percentage.toStringAsFixed(0)}%',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: colors.onSurface.withValues(alpha: 0.7),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _kpiCell({
    required String label,
    required String value,
    required Color valueColor,
    bool alignEnd = false,
  }) {
    return Column(
      crossAxisAlignment: alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 10, color: Colors.grey),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: alignEnd ? Alignment.centerRight : Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildExpenseCard(BuildContext context, ClubExpense exp, ColorScheme colors) {
    final catColor = _categoryColors[exp.category.toLowerCase()] ?? colors.error;
    final hasEvent = exp.eventName != null && exp.eventName!.trim().isNotEmpty;
    final hasNote = exp.remarks != null && exp.remarks!.trim().isNotEmpty;

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 0,
      color: colors.surfaceContainerLowest,
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title & Amount row (overflow-safe)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          exp.description,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '- ৳ ${exp.amount.toStringAsFixed(0)}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: colors.error,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  // Tags & Date (Wrap avoids horizontal overflow regardless of eventName length)
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: catColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          exp.category.toUpperCase(),
                          style: TextStyle(
                            fontSize: 9,
                            color: catColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (hasEvent)
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 180),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: colors.onSurface.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              exp.eventName!.trim(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 9.5,
                                color: Colors.grey,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      Text(
                        DateFormat('d MMM yyyy, h:mm a').format(exp.expenseDate),
                        style: const TextStyle(fontSize: 10, color: Colors.grey),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  // Recorder & Remarks (Flexible + Wrap/ellipsis avoids overflow completely)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Logged by: ${exp.recordedByName}',
                          style: const TextStyle(fontSize: 10.5, color: Colors.grey),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  if (hasNote) ...[
                    const SizedBox(height: 3),
                    Text(
                      'Note: ${exp.remarks!.trim()}',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontStyle: FontStyle.italic,
                        color: colors.onSurface.withValues(alpha: 0.7),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            if (_isCreator(exp))
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, size: 20),
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                onSelected: (value) {
                  if (value == 'edit') {
                    _showEditExpenseDialog(context, exp);
                  } else if (value == 'delete') {
                    _showDeleteConfirmationDialog(context, exp);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined, size: 18),
                        SizedBox(width: 8),
                        Text('Edit'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                        const SizedBox(width: 8),
                        Text('Delete', style: TextStyle(color: colors.error)),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final state = context.watch<AccountingBloc>().state;
    final hasData = state is AccountingDataLoaded;
    final expenses = hasData ? state.summary.recentExpenses : <ClubExpense>[];

    final term = _searchQuery.trim().toLowerCase();
    final filtered = expenses.where((e) {
      if (_expenseFilter != 'all' && e.category.toLowerCase() != _expenseFilter) {
        return false;
      }
      if (term.isNotEmpty) {
        final matchDesc = e.description.toLowerCase().contains(term);
        final matchEvent = (e.eventName ?? '').toLowerCase().contains(term);
        final matchRecorder = e.recordedByName.toLowerCase().contains(term);
        final matchNote = (e.remarks ?? '').toLowerCase().contains(term);
        if (!matchDesc && !matchEvent && !matchRecorder && !matchNote) {
          return false;
        }
      }
      return true;
    }).toList();

    if (_sortBy == 'highest') {
      filtered.sort((a, b) => b.amount.compareTo(a.amount));
    } else if (_sortBy == 'lowest') {
      filtered.sort((a, b) => a.amount.compareTo(b.amount));
    } else {
      filtered.sort((a, b) => b.expenseDate.compareTo(a.expenseDate));
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          _buildSummaryStrip(filtered, colors),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: 'Search expenses, events, notes...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                    ),
                    onChanged: (val) => setState(() => _searchQuery = val),
                  ),
                ),
                const SizedBox(width: 8),
                PopupMenuButton<String>(
                  tooltip: 'Sort expenses',
                  initialValue: _sortBy,
                  onSelected: (v) => setState(() => _sortBy = v),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                    decoration: BoxDecoration(
                      border: Border.all(color: colors.outline.withValues(alpha: 0.4)),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.sort_rounded, size: 18, color: colors.primary),
                        const SizedBox(width: 4),
                        Text(
                          _sortBy == 'highest'
                              ? 'High'
                              : (_sortBy == 'lowest' ? 'Low' : 'Recent'),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'newest', child: Text('Most Recent')),
                    PopupMenuItem(value: 'highest', child: Text('Highest Amount')),
                    PopupMenuItem(value: 'lowest', child: Text('Lowest Amount')),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _filterChip('all', 'All Expenses', colors),
                  const SizedBox(width: 8),
                  _filterChip('monthly', 'Monthly', colors),
                  const SizedBox(width: 8),
                  _filterChip('event', 'Events', colors),
                  const SizedBox(width: 8),
                  _filterChip('yearly', 'Yearly', colors),
                  const SizedBox(width: 8),
                  _filterChip('others', 'Others', colors),
                ],
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                context.read<AccountingBloc>().add(FetchAccountingDataRequested());
              },
              child: filtered.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SizedBox(
                          height: MediaQuery.of(context).size.height * 0.35,
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.receipt_long, size: 48, color: colors.onSurface.withValues(alpha: 0.2)),
                                const SizedBox(height: 12),
                                const Text('No matching expenses logged.', style: TextStyle(color: Colors.grey)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: filtered.length,
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 80),
                      itemBuilder: (context, index) => _buildExpenseCard(context, filtered[index], colors),
                    ),
            ),
          ),
        ],
      ),
      floatingActionButton: _isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => _showAddExpenseDialog(context),
              label: const Text('Log Expense'),
              icon: const Icon(Icons.remove),
              backgroundColor: colors.error,
              foregroundColor: Colors.white,
            )
          : null,
    );
  }
}
