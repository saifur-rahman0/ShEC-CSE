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

const Color _emerald = Color(0xFF10B981);

class FeeTrackerTab extends StatefulWidget {
  const FeeTrackerTab({super.key});

  @override
  State<FeeTrackerTab> createState() => _FeeTrackerTabState();
}

class _FeeTrackerTabState extends State<FeeTrackerTab> {
  String _searchQuery = '';
  String _typeFilter = 'all';
  String _sortBy = 'newest'; // 'newest' | 'highest'

  static const Map<String, Color> _sourceColors = {
    'monthly': Color(0xFF10B981),
    'event': Color(0xFF6366F1),
    'yearly': Color(0xFF06B6D4),
    'sponsor': Color(0xFFF59E0B),
    'external': Color(0xFF8B5CF6),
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

  bool _isCreator(FeePayment payment) {
    return currentProfile.value.id == payment.receivedBy || _isAdmin;
  }

  void _showAddPaymentDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return BlocProvider.value(
          value: context.read<AccountingBloc>(),
          child: const AddPaymentDialog(),
        );
      },
    );
  }

  void _showEditPaymentDialog(BuildContext context, FeePayment payment) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return BlocProvider.value(
          value: context.read<AccountingBloc>(),
          child: EditPaymentDialog(payment: payment),
        );
      },
    );
  }

  void _showDeleteConfirmationDialog(BuildContext context, FeePayment payment) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        final colors = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Delete Fee Payment?'),
          content: Text(
              'Are you sure you want to remove this fee payment of ৳ ${payment.amount.toStringAsFixed(0)} recorded for ${payment.memberName}? This action cannot be undone.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                context.read<AccountingBloc>().add(DeleteFeePaymentSubmitted(payment.id));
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

  Widget _filterChip(String val, String label, ColorScheme colors) {
    final isSelected = _typeFilter == val;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) setState(() => _typeFilter = val);
      },
      selectedColor: _emerald.withValues(alpha: 0.16),
      labelStyle: TextStyle(
        color: isSelected ? _emerald : colors.onSurface.withValues(alpha: 0.7),
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
    );
  }

  Widget _buildRevenueStrip(List<FeePayment> filtered, ColorScheme colors) {
    final total = filtered.fold<double>(0.0, (s, p) => s + p.amount);
    final avg = filtered.isNotEmpty ? total / filtered.length : 0.0;
    final slices = FinancialAnalytics.buildIncomeSlices(filtered);
    final top = slices.isNotEmpty ? slices.first : null;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _emerald.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _kpiCell(
                  label: 'Filtered Inflow',
                  value: '৳ ${total.toStringAsFixed(0)}',
                  color: _emerald,
                ),
              ),
              Expanded(
                child: _kpiCell(
                  label: 'Avg Receipt (${filtered.length})',
                  value: '৳ ${avg.toStringAsFixed(0)}',
                  color: colors.onSurface,
                ),
              ),
              Expanded(
                child: _kpiCell(
                  label: 'Primary Source',
                  value: top != null
                      ? '${top.label} (${top.percentage.toStringAsFixed(0)}%)'
                      : 'N/A',
                  color: colors.primary,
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
                    final color = _sourceColors[s.key] ?? _emerald;
                    return Expanded(flex: flex, child: Container(color: color));
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: slices.map((s) {
                final color = _sourceColors[s.key] ?? _emerald;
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
    required Color color,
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
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color),
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentCard(BuildContext context, FeePayment payment, ColorScheme colors) {
    final typeColor = _sourceColors[payment.paymentType.toLowerCase()] ?? colors.primary;
    final hasEvent = payment.eventName != null && payment.eventName!.trim().isNotEmpty;
    final hasRemarks = payment.remarks != null && payment.remarks!.trim().isNotEmpty;

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 0,
      color: colors.surfaceContainerLowest,
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          payment.memberName,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '+ ৳ ${payment.amount.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: _emerald,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                  if (payment.memberIdRoll != null && payment.memberIdRoll!.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      payment.memberIdRoll!,
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: typeColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          payment.paymentType.toUpperCase(),
                          style: TextStyle(fontSize: 9, color: typeColor, fontWeight: FontWeight.bold),
                        ),
                      ),
                      if (payment.month.trim().isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: colors.onSurface.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            payment.month,
                            style: const TextStyle(fontSize: 9.5, color: Colors.grey, fontWeight: FontWeight.bold),
                          ),
                        ),
                      if (hasEvent)
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 160),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: colors.primary.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              payment.eventName!.trim(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 9.5, color: colors.primary, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      Text(
                        DateFormat('d MMM yyyy, h:mm a').format(payment.paymentDate),
                        style: const TextStyle(fontSize: 10, color: Colors.grey),
                      ),
                    ],
                  ),
                  if (hasRemarks) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Remarks: ${payment.remarks!.trim()}',
                      style: TextStyle(
                        fontSize: 11,
                        fontStyle: FontStyle.italic,
                        color: colors.onSurface.withValues(alpha: 0.72),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            if (_isCreator(payment))
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, size: 20),
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                onSelected: (value) {
                  if (value == 'edit') {
                    _showEditPaymentDialog(context, payment);
                  } else if (value == 'delete') {
                    _showDeleteConfirmationDialog(context, payment);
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
    final payments = hasData ? state.summary.recentPayments : <FeePayment>[];

    final profile = currentProfile.value;
    final isCommittee = profile.role == UserRole.committeeMember || profile.role == UserRole.superUser;

    final visiblePayments = isCommittee
        ? payments
        : payments.where((p) => p.memberId == profile.id).toList();

    final term = _searchQuery.trim().toLowerCase();
    final filtered = visiblePayments.where((p) {
      if (_typeFilter != 'all' && p.paymentType.toLowerCase() != _typeFilter) {
        return false;
      }
      if (term.isNotEmpty) {
        return p.memberName.toLowerCase().contains(term) ||
            (p.memberIdRoll != null && p.memberIdRoll!.toLowerCase().contains(term)) ||
            p.month.toLowerCase().contains(term) ||
            (p.eventName != null && p.eventName!.toLowerCase().contains(term)) ||
            (p.remarks != null && p.remarks!.toLowerCase().contains(term));
      }
      return true;
    }).toList();

    if (_sortBy == 'highest') {
      filtered.sort((a, b) => b.amount.compareTo(a.amount));
    } else {
      filtered.sort((a, b) => b.paymentDate.compareTo(a.paymentDate));
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          _buildRevenueStrip(filtered, colors),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: 'Search by name, roll, month, sponsor...',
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
                  tooltip: 'Sort receipts',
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
                        Icon(Icons.sort_rounded, size: 18, color: _emerald),
                        const SizedBox(width: 4),
                        Text(
                          _sortBy == 'highest' ? 'High' : 'Recent',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'newest', child: Text('Most Recent')),
                    PopupMenuItem(value: 'highest', child: Text('Highest Amount')),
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
                  _filterChip('all', 'All Receipts', colors),
                  const SizedBox(width: 8),
                  _filterChip('monthly', 'Monthly', colors),
                  const SizedBox(width: 8),
                  _filterChip('event', 'Events', colors),
                  const SizedBox(width: 8),
                  _filterChip('yearly', 'Yearly', colors),
                  const SizedBox(width: 8),
                  _filterChip('sponsor', 'Sponsor', colors),
                  const SizedBox(width: 8),
                  _filterChip('external', 'External', colors),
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
                                Icon(Icons.payment, size: 48, color: colors.onSurface.withValues(alpha: 0.2)),
                                const SizedBox(height: 12),
                                const Text('No payment transactions found.', style: TextStyle(color: Colors.grey)),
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
                      itemBuilder: (context, index) => _buildPaymentCard(context, filtered[index], colors),
                    ),
            ),
          ),
        ],
      ),
      floatingActionButton: _isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => _showAddPaymentDialog(context),
              label: const Text('Add Payment'),
              icon: const Icon(Icons.add),
              backgroundColor: colors.primary,
              foregroundColor: Colors.white,
            )
          : null,
    );
  }
}
