import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ShEC_CSE/backend/services/accounting_service.dart';
import 'package:ShEC_CSE/features/accounting/presentation/bloc/accounting_bloc.dart';
import 'package:ShEC_CSE/features/accounting/presentation/bloc/accounting_event.dart';
import 'package:ShEC_CSE/features/accounting/presentation/bloc/accounting_state.dart';
import 'package:ShEC_CSE/features/accounting/presentation/widgets/expense_logger_tab.dart';
import 'package:ShEC_CSE/features/accounting/presentation/widgets/fee_tracker_tab.dart';
import 'package:ShEC_CSE/features/accounting/presentation/widgets/overview_tab.dart';
import 'package:ShEC_CSE/features/accounting/presentation/widgets/treasury_charts.dart';
import 'package:ShEC_CSE/features/accounting/utils/financial_analytics.dart';

class _TestAccountingBloc extends AccountingBloc {
  final AccountingState _fixedState;
  _TestAccountingBloc(this._fixedState);

  @override
  AccountingState get state => _fixedState;

  @override
  Stream<AccountingState> get stream => const Stream.empty();

  @override
  void add(AccountingEvent event) {}
}

AccountingSummary _sampleSummary() {
  final now = DateTime(2026, 12, 8);
  return AccountingSummary(
    totalCollection: 25000,
    totalExpenses: 10000,
    currentBalance: 15000,
    recentPayments: [
      FeePayment(
        id: 'p1',
        memberId: 'm1',
        memberName: 'Md. Tariqul Islam Chowdhury',
        memberIdRoll: 'ASH2025001M | CSE-01',
        amount: 5000,
        month: '2026-12',
        paymentType: 'monthly',
        paymentDate: now,
        receivedBy: 'admin1',
        remarks: 'Paid semester club dues for Spring & Fall sessions on time',
      ),
      FeePayment(
        id: 'p2',
        memberId: 'm2',
        memberName: 'Alumni Tech Sponsor Group',
        amount: 20000,
        month: '2026-11',
        paymentType: 'sponsor',
        eventName: 'ShEC Intra-Dept Competitive Programming Contest 2026',
        paymentDate: DateTime(2026, 11, 15),
        receivedBy: 'admin1',
      ),
    ],
    recentExpenses: [
      ClubExpense(
        id: 'e1',
        amount: 6500,
        category: 'event',
        expenseDate: now,
        description: 'Trophies, T-Shirts, and Refreshments for Programming Contest',
        eventName: 'ShEC Intra-Dept Competitive Programming Contest & Hackathon 2026',
        recordedBy: 'admin1',
        recordedByName: 'Md. Saiful Islam (Treasurer)',
        remarks: 'Verified invoice #INV-2026-089 attached in physical register',
      ),
      ClubExpense(
        id: 'e2',
        amount: 3500,
        category: 'monthly',
        expenseDate: DateTime(2026, 11, 10),
        description: 'Club Room Internet & Lab Maintenance',
        recordedBy: 'admin1',
        recordedByName: 'Treasurer',
      ),
    ],
  );
}

void main() {
  group('FinancialAnalytics', () {
    test('computes economist ratios, cash flows, and category slices accurately', () {
      final summary = _sampleSummary();
      final metrics = FinancialAnalytics.compute(
        summary,
        now: DateTime(2026, 12, 8),
        monthWindow: 6,
      );

      expect(metrics.totalInflow, 25000);
      expect(metrics.totalOutflow, 10000);
      expect(metrics.netBalance, 15000);
      expect(metrics.expenseToIncomeRatio, closeTo(40.0, 0.01));
      expect(metrics.savingsRate, closeTo(60.0, 0.01));
      // Active expense months: Nov (3500), Dec (6500) => avg burn = 5000 => runway = 15000/5000 = 3.0 mo
      expect(metrics.avgMonthlyBurn, closeTo(5000.0, 0.01));
      expect(metrics.runwayMonths, closeTo(3.0, 0.01));
      expect(metrics.monthlyCashFlows.length, 6);
      expect(metrics.currentMonthInflow, 5000);
      expect(metrics.currentMonthOutflow, 6500);
      expect(metrics.currentMonthNet, -1500);
      expect(metrics.largestExpense?.id, 'e1');
      expect(metrics.expenseCategories.first.key, 'event');
      expect(metrics.expenseCategories.first.percentage, closeTo(65.0, 0.01));
      expect(metrics.incomeSources.first.key, 'sponsor');
    });
  });

  group('Club Accounts UI & Overflow Regression', () {
    testWidgets('ExpenseLoggerTab renders long event names & notes at 320px width with zero overflow',
        (tester) async {
      final bloc = _TestAccountingBloc(AccountingDataLoaded(_sampleSummary()));

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<AccountingBloc>.value(
            value: bloc,
            child: const Scaffold(
              body: SizedBox(
                width: 320,
                height: 640,
                child: ExpenseLoggerTab(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Filtered Outflow'), findsOneWidget);
      expect(find.textContaining('Verified invoice #INV-2026-089'), findsOneWidget);

      // Filter by Monthly
      await tester.tap(find.text('Monthly'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Club Room Internet & Lab Maintenance'), findsOneWidget);
      expect(find.text('Trophies, T-Shirts, and Refreshments for Programming Contest'), findsNothing);
    });

    testWidgets('OverviewTab, FeeTrackerTab, and InteractiveCashFlowChart render cleanly without overflow',
        (tester) async {
      final summary = _sampleSummary();
      final bloc = _TestAccountingBloc(AccountingDataLoaded(summary));

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<AccountingBloc>.value(
            value: bloc,
            child: const Scaffold(
              body: SizedBox(
                width: 320,
                height: 800,
                child: OverviewTab(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Retention Rate'), findsOneWidget);
      expect(find.text('Expense Allocation by Category'), findsOneWidget);
      expect(find.text('Revenue Sources Mix'), findsOneWidget);
      expect(find.byType(InteractiveCashFlowChart), findsOneWidget);
      expect(find.byType(CategoryDonutChart), findsNWidgets(2));

      // Also verify FeeTrackerTab at 320px width
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<AccountingBloc>.value(
            value: bloc,
            child: const Scaffold(
              body: SizedBox(
                width: 320,
                height: 640,
                child: FeeTrackerTab(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Filtered Inflow'), findsOneWidget);
    });
  });
}
