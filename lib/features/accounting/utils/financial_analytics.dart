import 'package:intl/intl.dart';
import 'package:ShEC_CSE/backend/services/accounting_service.dart';

class MonthlyCashFlow {
  final DateTime month;
  final String label;
  final double inflow;
  final double outflow;
  final double net;
  final double cumulativeNet;

  const MonthlyCashFlow({
    required this.month,
    required this.label,
    required this.inflow,
    required this.outflow,
    required this.net,
    required this.cumulativeNet,
  });

  double get savingsRatePct =>
      inflow > 0 ? ((inflow - outflow) / inflow * 100.0) : 0.0;
}

class CategorySlice {
  final String key;
  final String label;
  final double amount;
  final double percentage;
  final int count;

  const CategorySlice({
    required this.key,
    required this.label,
    required this.amount,
    required this.percentage,
    required this.count,
  });
}

class TreasuryMetrics {
  final double totalInflow;
  final double totalOutflow;
  final double netBalance;
  final double expenseToIncomeRatio;
  final double savingsRate;
  final double avgMonthlyBurn;
  final double? runwayMonths;
  final double currentMonthInflow;
  final double currentMonthOutflow;
  final double currentMonthNet;
  final List<MonthlyCashFlow> monthlyCashFlows;
  final List<CategorySlice> expenseCategories;
  final List<CategorySlice> incomeSources;
  final ClubExpense? largestExpense;
  final double avgExpenseTicket;
  final double avgPaymentTicket;

  const TreasuryMetrics({
    required this.totalInflow,
    required this.totalOutflow,
    required this.netBalance,
    required this.expenseToIncomeRatio,
    required this.savingsRate,
    required this.avgMonthlyBurn,
    required this.runwayMonths,
    required this.currentMonthInflow,
    required this.currentMonthOutflow,
    required this.currentMonthNet,
    required this.monthlyCashFlows,
    required this.expenseCategories,
    required this.incomeSources,
    required this.largestExpense,
    required this.avgExpenseTicket,
    required this.avgPaymentTicket,
  });
}

class FinancialAnalytics {
  FinancialAnalytics._();

  static String formatCategoryLabel(String raw) {
    final normalized = raw.trim().toLowerCase();
    switch (normalized) {
      case 'monthly':
        return 'Monthly';
      case 'event':
        return 'Events';
      case 'yearly':
        return 'Yearly';
      case 'sponsor':
        return 'Sponsor';
      case 'external':
        return 'External';
      case 'others':
      case '':
        return 'Others';
      default:
        return normalized[0].toUpperCase() + normalized.substring(1);
    }
  }

  /// Computes economist & treasurer KPIs, category allocations, and cash-flow series.
  static TreasuryMetrics compute(
    AccountingSummary summary, {
    DateTime? now,
    int monthWindow = 6,
  }) {
    final refNow = now ?? DateTime.now();
    final totalInflow = summary.totalCollection;
    final totalOutflow = summary.totalExpenses;
    final netBalance = summary.currentBalance;

    final double expenseToIncomeRatio =
        totalInflow > 0 ? (totalOutflow / totalInflow) * 100.0 : 0.0;
    final double savingsRate =
        totalInflow > 0 ? ((totalInflow - totalOutflow) / totalInflow) * 100.0 : 0.0;

    // Monthly cash flow window (default last 6 months ending at refNow)
    final months = List<DateTime>.generate(
      monthWindow,
      (i) => DateTime(refNow.year, refNow.month - (monthWindow - 1 - i), 1),
    );

    final List<MonthlyCashFlow> monthlyFlows = [];
    double runningCum = 0.0;
    double sumActiveBurn = 0.0;
    int activeBurnMonths = 0;

    for (final m in months) {
      double mInflow = 0.0;
      for (final p in summary.recentPayments) {
        if (p.paymentDate.year == m.year && p.paymentDate.month == m.month) {
          mInflow += p.amount;
        }
      }

      double mOutflow = 0.0;
      for (final e in summary.recentExpenses) {
        if (e.expenseDate.year == m.year && e.expenseDate.month == m.month) {
          mOutflow += e.amount;
        }
      }

      final net = mInflow - mOutflow;
      runningCum += net;
      if (mOutflow > 0) {
        sumActiveBurn += mOutflow;
        activeBurnMonths++;
      }

      monthlyFlows.add(MonthlyCashFlow(
        month: m,
        label: DateFormat('MMM').format(m),
        inflow: mInflow,
        outflow: mOutflow,
        net: net,
        cumulativeNet: runningCum,
      ));
    }

    final double avgMonthlyBurn =
        activeBurnMonths > 0 ? (sumActiveBurn / activeBurnMonths) : 0.0;
    final double? runwayMonths = (avgMonthlyBurn > 0 && netBalance > 0)
        ? (netBalance / avgMonthlyBurn)
        : (netBalance <= 0 && avgMonthlyBurn > 0 ? 0.0 : null);

    final currentFlow = monthlyFlows.isNotEmpty
        ? monthlyFlows.last
        : MonthlyCashFlow(
            month: DateTime(refNow.year, refNow.month, 1),
            label: DateFormat('MMM').format(refNow),
            inflow: 0,
            outflow: 0,
            net: 0,
            cumulativeNet: 0,
          );

    // Expense breakdown by category
    final expenseCategories = buildExpenseSlices(summary.recentExpenses);

    // Income breakdown by payment type
    final incomeSources = buildIncomeSlices(summary.recentPayments);

    ClubExpense? largestExpense;
    double expSum = 0.0;
    for (final e in summary.recentExpenses) {
      expSum += e.amount;
      if (largestExpense == null || e.amount > largestExpense.amount) {
        largestExpense = e;
      }
    }
    final double avgExpenseTicket = summary.recentExpenses.isNotEmpty
        ? expSum / summary.recentExpenses.length
        : 0.0;

    double paySum = 0.0;
    for (final p in summary.recentPayments) {
      paySum += p.amount;
    }
    final double avgPaymentTicket = summary.recentPayments.isNotEmpty
        ? paySum / summary.recentPayments.length
        : 0.0;

    return TreasuryMetrics(
      totalInflow: totalInflow,
      totalOutflow: totalOutflow,
      netBalance: netBalance,
      expenseToIncomeRatio: expenseToIncomeRatio,
      savingsRate: savingsRate,
      avgMonthlyBurn: avgMonthlyBurn,
      runwayMonths: runwayMonths,
      currentMonthInflow: currentFlow.inflow,
      currentMonthOutflow: currentFlow.outflow,
      currentMonthNet: currentFlow.net,
      monthlyCashFlows: monthlyFlows,
      expenseCategories: expenseCategories,
      incomeSources: incomeSources,
      largestExpense: largestExpense,
      avgExpenseTicket: avgExpenseTicket,
      avgPaymentTicket: avgPaymentTicket,
    );
  }

  static List<CategorySlice> buildExpenseSlices(List<ClubExpense> expenses) {
    final Map<String, ({double sum, int count})> grouped = {};
    double grandTotal = 0.0;
    for (final e in expenses) {
      final key = e.category.trim().toLowerCase().isEmpty
          ? 'others'
          : e.category.trim().toLowerCase();
      grandTotal += e.amount;
      final prev = grouped[key] ?? (sum: 0.0, count: 0);
      grouped[key] = (sum: prev.sum + e.amount, count: prev.count + 1);
    }

    final slices = grouped.entries.map((entry) {
      final pct = grandTotal > 0 ? (entry.value.sum / grandTotal) * 100.0 : 0.0;
      return CategorySlice(
        key: entry.key,
        label: formatCategoryLabel(entry.key),
        amount: entry.value.sum,
        percentage: pct,
        count: entry.value.count,
      );
    }).toList()
      ..sort((a, b) => b.amount.compareTo(a.amount));
    return slices;
  }

  static List<CategorySlice> buildIncomeSlices(List<FeePayment> payments) {
    final Map<String, ({double sum, int count})> grouped = {};
    double grandTotal = 0.0;
    for (final p in payments) {
      final key = p.paymentType.trim().toLowerCase().isEmpty
          ? 'monthly'
          : p.paymentType.trim().toLowerCase();
      grandTotal += p.amount;
      final prev = grouped[key] ?? (sum: 0.0, count: 0);
      grouped[key] = (sum: prev.sum + p.amount, count: prev.count + 1);
    }

    final slices = grouped.entries.map((entry) {
      final pct = grandTotal > 0 ? (entry.value.sum / grandTotal) * 100.0 : 0.0;
      return CategorySlice(
        key: entry.key,
        label: formatCategoryLabel(entry.key),
        amount: entry.value.sum,
        percentage: pct,
        count: entry.value.count,
      );
    }).toList()
      ..sort((a, b) => b.amount.compareTo(a.amount));
    return slices;
  }
}
