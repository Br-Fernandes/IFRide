/// Filtro de palavrões em português para o chat.
///
/// Compara palavra por palavra (nunca por substring), então "computador" ou
/// "Curitiba" passam. Antes de comparar, cada palavra é normalizada: caixa
/// baixa, sem acento, leetspeak comum desfeito (p0rr4 -> porra) e letras
/// repetidas 3+ vezes reduzidas a uma (porraaa -> porra).
class ProfanityFilter {
  ProfanityFilter._();

  /// Lista curada a partir de palavroes.txt: só palavrões e ofensas,
  /// sem palavras comuns, nacionalidades, times ou nomes de pessoas.
  static const Set<String> _words = {
    'arrombado', 'arrombada', 'babaca', 'baitola', 'bicha', 'boqueteiro',
    'boqueteira', 'bosta', 'buceta', 'cacete', 'cadelona', 'caralho', 'cu',
    'cuzao', 'cuzona', 'debilmental', 'desgracado', 'desgracada',
    'engolerola', 'enfianocu', 'escroto', 'escrota', 'esporrado', 'fdp',
    'filhodaputa', 'fiofo', 'foda', 'fodase', 'foder', 'fodido', 'fodida',
    'fuder', 'fudido', 'fudida', 'idiota', 'imbecil', 'kct', 'merda',
    'miolodecu', 'montedemerda', 'olhodocu', 'otario', 'otaria', 'paunocu',
    'piranha', 'piroca', 'porra', 'pqp', 'puta', 'putaquepariu', 'punheta',
    'punheteiro', 'quenga', 'rapariga', 'retardado', 'retardada', 'tnc',
    'vadia', 'vagabundo', 'vagabunda', 'vaisefuder', 'vaisefoder',
    'vaitomarnocu', 'viado', 'vsf', 'vtnc', 'xavasca', 'xereca', 'xoxota',
    'zebuceta',
  };

  static final RegExp _token = RegExp(r'[\p{L}\p{N}@$]+', unicode: true);
  static final RegExp _repeats = RegExp(r'(.)\1{2,}');

  static const Map<String, String> _accents = {
    'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a',
    'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
    'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
    'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
    'ç': 'c', 'ñ': 'n',
  };

  static const Map<String, String> _leet = {
    '0': 'o', '1': 'i', '3': 'e', '4': 'a', '5': 's', '7': 't',
    '@': 'a', r'$': 's',
  };

  static String _normalize(String word) {
    final buf = StringBuffer();
    for (final ch in word.toLowerCase().split('')) {
      buf.write(_accents[ch] ?? _leet[ch] ?? ch);
    }
    return buf.toString().replaceAllMapped(_repeats, (m) => m[1]!);
  }

  static bool _isBad(String word) {
    final w = _normalize(word);
    if (_words.contains(w)) return true;
    // plural simples: "putas", "merdas"
    return w.length > 3 && w.endsWith('s') && _words.contains(w.substring(0, w.length - 1));
  }

  /// true se o texto tiver ao menos um palavrão.
  static bool hasProfanity(String text) =>
      _token.allMatches(text).any((m) => _isBad(m[0]!));

  /// Troca cada palavrão por asteriscos do mesmo tamanho.
  static String censor(String text) => text.replaceAllMapped(
        _token,
        (m) => _isBad(m[0]!) ? '*' * m[0]!.length : m[0]!,
      );
}
