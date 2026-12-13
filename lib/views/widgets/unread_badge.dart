import 'package:flutter/material.dart';

class UnreadBadge extends StatelessWidget {
  const UnreadBadge({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();

    final label = count == 1
        ? '1 mensagem não lida'
        : '$count mensagens não lidas';
    return Semantics(
      label: label,
      child: Align(
        widthFactor: 1,
        heightFactor: 1,
        // Sem `alignment` no Container: com ele o Container se expande até o
        // máximo permitido e, no trailing do ListTile, ocupa a linha inteira.
        child: Container(
          constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          // Pílula em vez de círculo: com 1 dígito fica redonda (18x18) e
          // com "12" ou "99+" alarga sem o número vazar do fundo vermelho.
          decoration: const BoxDecoration(
            color: Colors.red,
            borderRadius: BorderRadius.all(Radius.circular(9)),
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              count > 99 ? '99+' : '$count',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
