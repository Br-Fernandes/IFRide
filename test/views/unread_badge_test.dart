import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:if_ride/views/widgets/unread_badge.dart';

void main() {
  testWidgets('shows a compact accessible count badge', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: UnreadBadge(count: 3),
        ),
      ),
    );

    expect(find.text('3'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label == '3 mensagens não lidas',
      ),
      findsOneWidget,
    );

    final badge = tester.widget<Container>(
      find.descendant(
        of: find.byType(UnreadBadge),
        matching: find.byType(Container),
      ),
    );
    expect(
      badge.decoration,
      const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
    );
    expect(
      tester.getSize(
        find.descendant(
          of: find.byType(UnreadBadge),
          matching: find.byType(Container),
        ),
      ),
      const Size(18, 18),
    );
  });
}
