import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:genga/shared/widgets/genga_toast.dart';

void main() {
  final navigatorKey = GlobalKey<NavigatorState>();

  Future<void> pumpApp(WidgetTester tester) => tester.pumpWidget(
    CupertinoApp(
      navigatorKey: navigatorKey,
      home: const CupertinoPageScaffold(child: SizedBox.shrink()),
    ),
  );

  testWidgets('an undo toast shows from the navigator context', (
    tester,
  ) async {
    await pumpApp(tester);
    var undone = false;
    showGengaUndoToast(
      navigatorKey.currentContext!,
      'Transaction deleted',
      onUndo: () => undone = true,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Transaction deleted'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(undone, isTrue);
    expect(find.text('Transaction deleted'), findsNothing);
  });

  testWidgets('a new toast replaces the one showing', (tester) async {
    await pumpApp(tester);
    final context = navigatorKey.currentContext!;
    showGengaToast(context, 'First');
    await tester.pump();
    showGengaToast(context, 'Second', tone: ToastTone.error);
    await tester.pump();

    expect(find.text('First'), findsNothing);
    expect(find.text('Second'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Second'), findsNothing);
  });

  testWidgets('swiping up dismisses a toast', (tester) async {
    await pumpApp(tester);
    showGengaToast(navigatorKey.currentContext!, 'Copied');
    await tester.pump(const Duration(milliseconds: 400));

    await tester.drag(find.text('Copied'), const Offset(0, -40));
    await tester.pumpAndSettle();
    expect(find.text('Copied'), findsNothing);
  });
}
