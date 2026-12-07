import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ShEC_CSE/core/utils/validation_rules.dart';
import 'package:ShEC_CSE/core/widgets/empty_state_widget.dart';

void main() {
  testWidgets('EmptyStateWidget renders message, subMessage, and action button',
      (WidgetTester tester) async {
    bool tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EmptyStateWidget(
            message: 'No notices found',
            subMessage: 'Check back later for club updates.',
            icon: Icons.notifications_none,
            actionButton: ElevatedButton(
              onPressed: () => tapped = true,
              child: const Text('Refresh'),
            ),
          ),
        ),
      ),
    );

    expect(find.text('No notices found'), findsOneWidget);
    expect(find.text('Check back later for club updates.'), findsOneWidget);
    expect(find.byIcon(Icons.notifications_none), findsOneWidget);

    await tester.tap(find.text('Refresh'));
    await tester.pump();
    expect(tapped, isTrue);
  });

  testWidgets('Form with ValidationRules displays inline error and passes on valid input',
      (WidgetTester tester) async {
    final formKey = GlobalKey<FormState>();
    final emailController = TextEditingController();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Form(
            key: formKey,
            child: Column(
              children: [
                TextFormField(
                  controller: emailController,
                  validator: ValidationRules.validateEmail,
                ),
                ElevatedButton(
                  onPressed: () => formKey.currentState!.validate(),
                  child: const Text('Submit'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    // Invalid empty submit
    await tester.tap(find.text('Submit'));
    await tester.pump();
    expect(find.text('Email is required'), findsOneWidget);

    // Invalid format
    await tester.enterText(find.byType(TextFormField), 'invalid-email');
    await tester.tap(find.text('Submit'));
    await tester.pump();
    expect(find.text('Enter a valid email address'), findsOneWidget);

    // Valid format
    await tester.enterText(find.byType(TextFormField), 'member@shec.ac.bd');
    await tester.tap(find.text('Submit'));
    await tester.pump();
    expect(find.text('Enter a valid email address'), findsNothing);
    expect(formKey.currentState!.validate(), isTrue);
  });
}
