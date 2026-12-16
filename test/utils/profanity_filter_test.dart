import 'package:flutter_test/flutter_test.dart';
import 'package:if_ride/utils/profanity_filter.dart';

void main() {
  test('censura palavrões, variações e plural', () {
    expect(ProfanityFilter.censor('que porra é essa'), 'que ***** é essa');
    expect(ProfanityFilter.censor('P0RR4AAA'), '********');
    expect(ProfanityFilter.censor('Caralho!'), '*******!');
    expect(ProfanityFilter.censor('vai tomar no cu'), 'vai tomar no **');
    expect(ProfanityFilter.censor('umas putas'), 'umas *****');
    expect(ProfanityFilter.censor('seu otário'), 'seu ******');
  });

  test('não mexe em palavras normais', () {
    const ok = 'Sou argentino, saio de Curitiba às 7h. Trouxe pipoca, '
        'o computador está no porta-malas. Custa R\$ 15.';
    expect(ProfanityFilter.hasProfanity(ok), isFalse);
    expect(ProfanityFilter.censor(ok), ok);
  });
}
