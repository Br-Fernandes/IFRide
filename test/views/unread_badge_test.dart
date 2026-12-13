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
      const BoxDecoration(
        color: Colors.red,
        borderRadius: BorderRadius.all(Radius.circular(9)),
      ),
    );
    // A largura exata depende da fonte (no teste cada caractere tem a largura
    // do tamanho da fonte); o que importa é o badge ficar compacto e não
    // ocupar o espaço todo que o pai oferece.
    final size = tester.getSize(
      find.descendant(
        of: find.byType(UnreadBadge),
        matching: find.byType(Container),
      ),
    );
    expect(size.height, 18);
    expect(size.width, inInclusiveRange(18, 24));
  });

  testWidgets('fits in a ListTile trailing without taking the whole row',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ListTile(
            title: Text('Conversa'),
            trailing: UnreadBadge(count: 120),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('99+'), findsOneWidget);
    expect(tester.getSize(find.byType(UnreadBadge)).width, lessThan(60));
  });
}
