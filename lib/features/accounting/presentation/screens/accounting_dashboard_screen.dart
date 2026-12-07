import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:ShEC_CSE/core/utils/csv_export_utils.dart';
import 'package:ShEC_CSE/core/utils/snackbar_utils.dart';
import '../bloc/accounting_bloc.dart';
import '../bloc/accounting_event.dart';
import '../bloc/accounting_state.dart';
import '../widgets/overview_tab.dart';
import '../widgets/fee_tracker_tab.dart';
import '../widgets/expense_logger_tab.dart';
import '../widgets/dues_tracker_tab.dart';
import 'package:ShEC_CSE/features/dashboard/presentation/widgets/ambient_background.dart';
import 'package:ShEC_CSE/core/services/tour_service.dart';
import 'package:ShEC_CSE/features/dashboard/presentation/widgets/guided_tour_overlay.dart';
import 'package:ShEC_CSE/features/profile/models/profile_state.dart';

class AccountingDashboardScreen extends StatefulWidget {
  const AccountingDashboardScreen({super.key});

  @override
  State<AccountingDashboardScreen> createState() => _AccountingDashboardScreenState();
}

class _AccountingDashboardScreenState extends State<AccountingDashboardScreen> {
  final GlobalKey _tabBarKey = GlobalKey();
  bool _showTour = false;

  @override
  void initState() {
    super.initState();
    _loadData();
    TourService.instance.hasCompletedScreenTour('accounting').then((completed) {
      if (!completed) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          Future.delayed(const Duration(milliseconds: 1000), () {
            if (mounted) {
              setState(() {
                _showTour = true;
              });
            }
          });
        });
      }
    });
  }

  void _loadData() {
    context.read<AccountingBloc>().add(FetchAccountingDataRequested());
  }

  Future<void> _exportAccountingPdf(BuildContext context) async {
    final state = context.read<AccountingBloc>().state;
    if (state is! AccountingDataLoaded) {
      SnackBarUtils.showInfo(context, 'Wait for accounting data to load first.');
      return;
    }
    final summary = state.summary;
    final df = DateFormat('dd MMM yyyy');
    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (_) => [
          pw.Text('ShEC CPC — Financial Ledger Report',
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          pw.Text('Generated on ${df.format(DateTime.now())}',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
          pw.SizedBox(height: 16),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Total Collection: BDT ${summary.totalCollection.toStringAsFixed(2)}',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
              pw.Text('Total Expenses: BDT ${summary.totalExpenses.toStringAsFixed(2)}',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
              pw.Text('Balance: BDT ${summary.currentBalance.toStringAsFixed(2)}',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            ],
          ),
          pw.SizedBox(height: 18),
          pw.Text('Recent Fee Collections', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: ['Date', 'Member / Source', 'Type', 'Amount'],
            data: summary.recentPayments
                .map((p) => [
                      df.format(p.paymentDate),
                      p.memberName,
                      '${p.paymentType}${p.month.isNotEmpty ? ' (${p.month})' : ''}',
                      p.amount.toStringAsFixed(2),
                    ])
                .toList(),
          ),
          pw.SizedBox(height: 18),
          pw.Text('Recent Expenses', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: ['Date', 'Description', 'Category', 'Amount'],
            data: summary.recentExpenses
                .map((e) => [
                      df.format(e.expenseDate),
                      e.description,
                      e.category,
                      e.amount.toStringAsFixed(2),
                    ])
                .toList(),
          ),
        ],
      ),
    );

    final bytes = await pdf.save();
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'ShEC_CPC_Accounts_${DateFormat('yyyyMMdd').format(DateTime.now())}.pdf',
    );
  }

  Future<void> _exportAccountingCsv(BuildContext context) async {
    final state = context.read<AccountingBloc>().state;
    if (state is! AccountingDataLoaded) {
      SnackBarUtils.showInfo(context, 'Wait for accounting data to load first.');
      return;
    }
    final csv = CsvExportUtils.buildAccountingCsv(state.summary);
    await CsvExportUtils.saveAndCopyCsv(
      context,
      filename: 'ShEC_CPC_Accounts_${DateFormat('yyyyMMdd').format(DateTime.now())}.csv',
      csvContent: csv,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tabLabelColor = colors.primary;
    final tabUnselectedColor = colors.onSurface.withValues(alpha: 0.6);
    final tabIndicatorColor = colors.primary;

    return Stack(
      children: [
        BlocListener<AccountingBloc, AccountingState>(
          listener: (context, state) {
            if (state is AccountingActionSuccess) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Row(
                    children: [
                      const Icon(Icons.check_circle, color: Colors.white),
                      const SizedBox(width: 12),
                      Expanded(child: Text(state.message)),
                    ],
                  ),
                  backgroundColor: Colors.green,
                  behavior: SnackBarBehavior.floating,
                ),
              );
              _loadData(); // Auto reload statistics and dues
            } else if (state is AccountingError) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Row(
                    children: [
                      const Icon(Icons.error, color: Colors.white),
                      const SizedBox(width: 12),
                      Expanded(child: Text(state.errorMessage)),
                    ],
                  ),
                  backgroundColor: colors.error,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          },
          child: Builder(
            builder: (context) {
              final profile = currentProfile.value;
              final isCommittee = profile.role == UserRole.committeeMember || profile.role == UserRole.superUser;

              return DefaultTabController(
                length: isCommittee ? 4 : 3,
                child: AmbientTimeBackground(
                  child: Scaffold(
                    backgroundColor: Colors.transparent,
                    appBar: AppBar(
                      elevation: 0,
                      title: const Text('Club Accounts'),
                      actions: [
                        PopupMenuButton<String>(
                          icon: const Icon(Icons.download_rounded),
                          tooltip: 'Export Financial Report',
                          onSelected: (val) {
                            if (val == 'pdf') {
                              _exportAccountingPdf(context);
                            } else if (val == 'csv') {
                              _exportAccountingCsv(context);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'pdf',
                              child: Row(
                                children: [
                                  Icon(Icons.picture_as_pdf_rounded, size: 18, color: Colors.redAccent),
                                  SizedBox(width: 8),
                                  Text('Export Ledger PDF'),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'csv',
                              child: Row(
                                children: [
                                  Icon(Icons.table_chart_outlined, size: 18, color: Colors.teal),
                                  SizedBox(width: 8),
                                  Text('Export Ledger CSV'),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                      bottom: TabBar(
                        key: _tabBarKey,
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
                        labelColor: tabLabelColor,
                        unselectedLabelColor: tabUnselectedColor,
                        indicatorColor: tabIndicatorColor,
                        indicatorWeight: 3,
                        physics: const BouncingScrollPhysics(),
                        tabs: [
                          const Tab(icon: Icon(Icons.dashboard_outlined), text: 'Overview'),
                          const Tab(icon: Icon(Icons.payments_outlined), text: 'Fee Tracker'),
                          const Tab(icon: Icon(Icons.receipt_long_outlined), text: 'Expense Logger'),
                          if (isCommittee)
                            const Tab(icon: Icon(Icons.assignment_ind_outlined), text: 'Dues Tracker'),
                        ],
                      ),
                    ),
                    body: BlocBuilder<AccountingBloc, AccountingState>(
                      buildWhen: (previous, current) {
                        if (current is AccountingLoading) {
                          return previous is AccountingInitial;
                        }
                        return current is AccountingDataLoaded || current is AccountingError;
                      },
                      builder: (context, state) {
                        if (state is AccountingLoading || state is AccountingInitial) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        
                        return TabBarView(
                          physics: const BouncingScrollPhysics(),
                          children: [
                            const OverviewTab(),
                            const FeeTrackerTab(),
                            const ExpenseLoggerTab(),
                            if (isCommittee)
                              const DuesTrackerTab(),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              );
            }
          ),
        ),
        if (_showTour)
          GuidedTourOverlay(
            steps: [
              TourStep(
                targetKey: _tabBarKey,
                title: 'Club Treasury & Accounts',
                description: 'Manage and review club financial records. Tapping different tabs switches between the general Dashboard Overview, Student Fee Tracking, Expense Logging, and Outstanding Dues tracking.',
              ),
            ],
            onComplete: () {
              setState(() => _showTour = false);
              TourService.instance.completeScreenTour('accounting');
            },
            onSkip: () {
              setState(() => _showTour = false);
              TourService.instance.completeScreenTour('accounting');
            },
          ),
      ],
    );
  }
}
