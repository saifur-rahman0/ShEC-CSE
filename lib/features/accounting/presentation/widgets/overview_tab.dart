import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../../../backend/services/accounting_service.dart';
import '../../utils/financial_analytics.dart';
import '../bloc/accounting_bloc.dart';
import '../bloc/accounting_event.dart';
import '../bloc/accounting_state.dart';
import '../../../profile/models/profile_state.dart';
import 'payment_dialogs.dart';
import 'treasury_charts.dart';

const Color _emerald = Color(0xFF10B981);

class OverviewTab extends StatefulWidget {
  const OverviewTab({super.key});

  @override
  State<OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<OverviewTab> {
  bool get _isAdmin {
    final profile = currentProfile.value;
    return profile.role == UserRole.superUser ||
        profile.designation == 'Treasurer' ||
        profile.designation == 'President' ||
        profile.designation == 'Vice President';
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

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final state = context.watch<AccountingBloc>().state;
    final hasData = state is AccountingDataLoaded;
    final summary = hasData ? state.summary : null;
    final metrics = summary != null ? FinancialAnalytics.compute(summary) : null;

    final totalCol = summary?.totalCollection ?? 0.0;
    final totalExp = summary?.totalExpenses ?? 0.0;
    final balance = summary?.currentBalance ?? 0.0;

    return RefreshIndicator(
      onRefresh: () async {
        context.read<AccountingBloc>().add(FetchAccountingDataRequested());
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Hero Reserve & Balance Cards
            _buildSummaryCards(totalCol, totalExp, balance, metrics, colors),
            const SizedBox(height: 14),

            // 2. Economist Treasury Health Ratios Strip
            if (metrics != null) ...[
              _buildEconomistRatios(metrics, colors),
              const SizedBox(height: 14),
            ],

            // 3. Funds Composition Ratio Bar
            _buildRatioComposition(totalCol, totalExp, colors),
            const SizedBox(height: 14),

            // 4. Interactive 6-Month Cash Flow + Net Trend Chart
            if (metrics != null) ...[
              InteractiveCashFlowChart(flows: metrics.monthlyCashFlows),
              const SizedBox(height: 14),

              // 5. Interactive Expense Allocation & Revenue Source Mix Donuts
              CategoryDonutChart(
                title: 'Expense Allocation by Category',
                icon: Icons.pie_chart_outline_rounded,
                slices: metrics.expenseCategories,
                emptyLabel: 'No categorized expenses yet',
                palette: const [
                  Color(0xFFEF4444),
                  Color(0xFFF59E0B),
                  Color(0xFF6366F1),
                  Color(0xFF8B5CF6),
                ],
              ),
              const SizedBox(height: 14),
              CategoryDonutChart(
                title: 'Revenue Sources Mix',
                icon: Icons.donut_large_rounded,
                slices: metrics.incomeSources,
                emptyLabel: 'No revenue entries logged yet',
                palette: const [
                  Color(0xFF10B981),
                  Color(0xFF3B82F6),
                  Color(0xFF06B6D4),
                  Color(0xFFF59E0B),
                  Color(0xFF8B5CF6),
                ],
              ),
              const SizedBox(height: 14),

              // 6. Largest Outflow & Ticket Audit Strip
              if (metrics.largestExpense != null) ...[
                _buildAuditInsightCard(metrics, colors),
                const SizedBox(height: 18),
              ],
            ],

            // 7. Quick Actions (Admins only)
            if (_isAdmin) ...[
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _showAddPaymentDialog(context),
                      icon: const Icon(Icons.add),
                      label: const Text('Add Fee Payment'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        backgroundColor: colors.primaryContainer,
                        foregroundColor: colors.onPrimaryContainer,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _showAddExpenseDialog(context),
                      icon: const Icon(Icons.remove),
                      label: const Text('Log Expense'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        backgroundColor: colors.errorContainer,
                        foregroundColor: colors.onErrorContainer,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
            ],

            // 8. Recent Ledger Activity
            if (currentProfile.value.role == UserRole.committeeMember ||
                currentProfile.value.role == UserRole.superUser) ...[
              Text(
                'Recent Ledger Activity',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: colors.onSurface),
              ),
              const SizedBox(height: 10),
              _buildRecentActivityList(summary, colors),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCards(
    double collection,
    double expenses,
    double balance,
    TreasuryMetrics? metrics,
    ColorScheme colors,
  ) {
    final String runwayLabel;
    if (metrics == null) {
      runwayLabel = 'Loading metrics...';
    } else if (metrics.runwayMonths == null) {
      runwayLabel = 'Reserve Healthy (Low Burn)';
    } else if (metrics.runwayMonths! <= 0) {
      runwayLabel = 'Deficit Alert';
    } else {
      runwayLabel = '${metrics.runwayMonths!.toStringAsFixed(1)} mo runway';
    }

    final double monthNet = metrics?.currentMonthNet ?? 0.0;

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [colors.primary, colors.primary.withValues(alpha: 0.65)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: colors.primary.withValues(alpha: 0.28),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    const Text(
                      'Current Net Balance',
                      style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        runwayLabel,
                        style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  '৳ ${balance.toStringAsFixed(2)}',
                  style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.shield_outlined, color: Colors.white70, size: 15),
                      SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'Vault Protected Ledger',
                          style: TextStyle(color: Colors.white70, fontSize: 11),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  if (metrics != null)
                    Text(
                      'This Month Net: ${monthNet >= 0 ? '+' : ''}৳${monthNet.toStringAsFixed(0)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: colors.surfaceContainer,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _emerald.withValues(alpha: 0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.arrow_downward, color: _emerald, size: 15),
                        SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            'Total Collections',
                            style: TextStyle(fontSize: 11, color: Colors.grey),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '৳ ${collection.toStringAsFixed(0)}',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _emerald),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: colors.surfaceContainer,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.error.withValues(alpha: 0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.arrow_upward, color: colors.error, size: 15),
                        const SizedBox(width: 5),
                        const Expanded(
                          child: Text(
                            'Total Expenses',
                            style: TextStyle(fontSize: 11, color: Colors.grey),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '৳ ${expenses.toStringAsFixed(0)}',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: colors.error),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEconomistRatios(TreasuryMetrics metrics, ColorScheme colors) {
    final retentionColor = metrics.savingsRate >= 25
        ? _emerald
        : (metrics.savingsRate >= 0 ? const Color(0xFFF59E0B) : colors.error);

    return Row(
      children: [
        Expanded(
          child: _ratioCard(
            title: 'Retention Rate',
            value: '${metrics.savingsRate.toStringAsFixed(1)}%',
            sub: 'Reserves saved',
            color: retentionColor,
            colors: colors,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _ratioCard(
            title: 'Monthly Burn',
            value: '৳${metrics.avgMonthlyBurn.toStringAsFixed(0)}',
            sub: 'Avg active mo',
            color: colors.error,
            colors: colors,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _ratioCard(
            title: 'Burn Ratio',
            value: '${metrics.expenseToIncomeRatio.toStringAsFixed(0)}%',
            sub: 'Spent / Inflow',
            color: colors.primary,
            colors: colors,
          ),
        ),
      ],
    );
  }

  Widget _ratioCard({
    required String title,
    required String value,
    required String sub,
    required Color color,
    required ColorScheme colors,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.onSurface.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10, color: colors.onSurface.withValues(alpha: 0.65)),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: color),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 9.5, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildRatioComposition(double collection, double expenses, ColorScheme colors) {
    final total = collection + expenses;
    final colPercent = total > 0 ? (collection / total) : 0.5;
    final expPercent = total > 0 ? (expenses / total) : 0.5;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.onSurface.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Funds Composition',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: colors.onSurface),
                ),
              ),
              Text(
                '${(colPercent * 100).toStringAsFixed(0)}% vs ${(expPercent * 100).toStringAsFixed(0)}%',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: colors.primary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 14,
              child: Row(
                children: [
                  Expanded(
                    flex: (colPercent * 100).round().clamp(1, 99),
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF059669), _emerald],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: (expPercent * 100).round().clamp(1, 99),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [colors.error, colors.errorContainer],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(width: 10, height: 10, decoration: const BoxDecoration(color: _emerald, shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  const Text('Collections', style: TextStyle(fontSize: 11, color: Colors.grey)),
                ],
              ),
              Row(
                children: [
                  Container(width: 10, height: 10, decoration: BoxDecoration(color: colors.error, shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  const Text('Expenses', style: TextStyle(fontSize: 11, color: Colors.grey)),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAuditInsightCard(TreasuryMetrics metrics, ColorScheme colors) {
    final largest = metrics.largestExpense!;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.outline.withValues(alpha: 0.14)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: const Color(0xFFF59E0B).withValues(alpha: 0.15),
            child: const Icon(Icons.insights_rounded, color: Color(0xFFF59E0B), size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Largest Outflow: ${largest.description}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                ),
                const SizedBox(height: 2),
                Text(
                  'Avg Expense: ৳${metrics.avgExpenseTicket.toStringAsFixed(0)}  •  Avg Receipt: ৳${metrics.avgPaymentTicket.toStringAsFixed(0)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '৳${largest.amount.toStringAsFixed(0)}',
            style: TextStyle(fontWeight: FontWeight.bold, color: colors.error, fontSize: 13.5),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentActivityList(AccountingSummary? summary, ColorScheme colors) {
    if (summary == null) return const Center(child: CircularProgressIndicator());

    final List<dynamic> combined = [
      ...summary.recentPayments,
      ...summary.recentExpenses,
    ];

    combined.sort((a, b) {
      final DateTime dateA = a is FeePayment ? a.paymentDate : (a as ClubExpense).expenseDate;
      final DateTime dateB = b is FeePayment ? b.paymentDate : (b as ClubExpense).expenseDate;
      return dateB.compareTo(dateA);
    });

    final displayList = combined.take(15).toList();

    if (displayList.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Column(
            children: [
              Icon(Icons.receipt_long, size: 48, color: colors.onSurface.withValues(alpha: 0.2)),
              const SizedBox(height: 12),
              const Text('No recent activities logged.', style: TextStyle(color: Colors.grey)),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: displayList.length,
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final item = displayList[index];
        final isPayment = item is FeePayment;

        if (isPayment) {
          return ListTile(
            leading: CircleAvatar(
              backgroundColor: _emerald.withValues(alpha: 0.1),
              child: const Icon(Icons.arrow_downward, color: _emerald, size: 18),
            ),
            title: Text(
              item.memberName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            subtitle: Text(
              'Fee • ${item.month.isNotEmpty ? item.month : item.paymentType} • ${DateFormat('d MMM, h:mm a').format(item.paymentDate)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
            trailing: Text(
              '+ ৳ ${item.amount.toStringAsFixed(0)}',
              style: const TextStyle(fontWeight: FontWeight.bold, color: _emerald, fontSize: 14),
            ),
          );
        } else {
          final exp = item as ClubExpense;
          return ListTile(
            leading: CircleAvatar(
              backgroundColor: colors.error.withValues(alpha: 0.1),
              child: Icon(Icons.arrow_upward, color: colors.error, size: 18),
            ),
            title: Text(
              exp.description,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            subtitle: Text(
              'Expense • ${exp.category} • ${DateFormat('d MMM, h:mm a').format(exp.expenseDate)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
            trailing: Text(
              '- ৳ ${exp.amount.toStringAsFixed(0)}',
              style: TextStyle(fontWeight: FontWeight.bold, color: colors.error, fontSize: 14),
            ),
          );
        }
      },
    );
  }
}
