import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:if_ride/controllers/new_ride_controller.dart';
import 'package:if_ride/controllers/passenger_selector_controller.dart';
import 'package:if_ride/controllers/time_selector_controller.dart';
import 'package:if_ride/controllers/value_selector_controller.dart';
import 'ride_card_widgets/value_display.dart';

/// Segundo passo da carona avulsa: data, horário, vagas e valor.
///
/// Usa os mesmos controllers de antes (TimeSelectorController,
/// PassengerSelectorController e ValueController), que o NewRideController
/// lê ao enviar a carona.
class SteptwoRide extends StatelessWidget {
  SteptwoRide({super.key});

  final controller = Get.find<NewRideController>();

  @override
  Widget build(BuildContext context) {
    // Distribui o espaço quando cabe; rola quando não cabe
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Header(onBack: controller.previousStep),
                  const SizedBox(height: 16),
                  const _WhenSection(),
                  const SizedBox(height: 16),
                  const _SeatsSection(),
                  const SizedBox(height: 16),
                  const _PriceSection(),
                  const SizedBox(height: 24),
                  _SubmitButton(controller: controller),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Voltar',
        ),
        const SizedBox(width: 4),
        const Expanded(
          child: Text(
            'Detalhes da carona',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}

/// Card branco com borda suave, usado em cada seção do passo.
class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, this.subtitle, required this.child});

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
            ),
          ],
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

// ── Data e horário ──────────────────────────────────────────────────────────

class _WhenSection extends StatelessWidget {
  const _WhenSection();

  static const _months = [
    'Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun',
    'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez',
  ];
  static const _weekDays = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];

  /// Ex.: "Hoje, 13 Dez", "Amanhã, 14 Dez", "Seg, 15 Dez".
  static String _formatDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final diff = day.difference(today).inDays;

    final prefix = switch (diff) {
      0 => 'Hoje',
      1 => 'Amanhã',
      _ => _weekDays[date.weekday - 1],
    };
    final yearSuffix = date.year != now.year ? ' ${date.year}' : '';
    return '$prefix, ${date.day} ${_months[date.month - 1]}$yearSuffix';
  }

  @override
  Widget build(BuildContext context) {
    final rideController = Get.find<NewRideController>();
    final timeController = Get.put(TimeSelectorController());

    return _SectionCard(
      title: 'Quando você vai viajar?',
      child: Row(
        children: [
          Expanded(
            child: Obx(() {
              final date = rideController.departureDate.value;
              return _PickerTile(
                icon: Icons.calendar_today_outlined,
                label: 'Data',
                value: date == null ? 'Selecionar' : _formatDate(date),
                isEmpty: date == null,
                onTap: () => rideController.selectDate(context),
              );
            }),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Obx(() {
              // Lê o Rx para o Obx reconstruir ao escolher outro horário
              timeController.selectedTime.value;
              return _PickerTile(
                icon: Icons.access_time,
                label: 'Horário',
                value: timeController.formattedTime,
                onTap: timeController.selectTime,
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.isEmpty = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final bool isEmpty;

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).primaryColor;

    return Material(
      color: Colors.grey.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 18, color: Colors.grey.shade700),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: isEmpty ? Colors.grey.shade500 : Colors.black87,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                isEmpty ? 'Toque para escolher' : 'Alterar',
                style: TextStyle(
                  fontSize: 13,
                  color: primaryColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Assentos ────────────────────────────────────────────────────────────────

class _SeatsSection extends StatelessWidget {
  const _SeatsSection();

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(PassengerSelectorController());
    final primaryColor = Theme.of(context).primaryColor;

    return _SectionCard(
      title: 'Assentos disponíveis',
      subtitle: 'Quantos passageiros você pode levar?',
      child: Obx(() {
        final count = controller.passengerCount.value;
        return Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: primaryColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.airline_seat_recline_normal,
                color: primaryColor,
              ),
            ),
            const SizedBox(width: 12),
            _StepperButton(
              icon: Icons.remove,
              tooltip: 'Diminuir vagas',
              onPressed: controller.canDecrement ? controller.decrement : null,
            ),
            Expanded(
              child: Text(
                count == 1 ? '1 passageiro' : '$count passageiros',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            _StepperButton(
              icon: Icons.add,
              tooltip: 'Aumentar vagas',
              onPressed: controller.canIncrement ? controller.increment : null,
            ),
          ],
        );
      }),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final color = enabled ? Theme.of(context).primaryColor : Colors.grey.shade400;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: enabled ? Colors.white : Colors.grey.shade100,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: color, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, color: color),
          ),
        ),
      ),
    );
  }
}

// ── Valor ───────────────────────────────────────────────────────────────────

class _PriceSection extends StatelessWidget {
  const _PriceSection();

  void _openValueSheet(BuildContext context, ValueController controller) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ValueInputSheet(controller: controller),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(ValueController());
    final primaryColor = Theme.of(context).primaryColor;

    return _SectionCard(
      title: 'Contribuição por passageiro',
      subtitle: 'Toque no valor para alterar',
      child: Column(
        children: [
          InkWell(
            key: const Key('ride_price_value'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => _openValueSheet(context, controller),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Obx(() {
                final isFree = controller.cents == 0;
                return Column(
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'R\$ ${controller.formattedValue}',
                              style: TextStyle(
                                fontSize: 36,
                                fontWeight: FontWeight.bold,
                                color: isFree
                                    ? Colors.grey.shade500
                                    : Colors.black87,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(Icons.edit_outlined, color: Colors.grey.shade600),
                      ],
                    ),
                    if (isFree)
                      Text(
                        'Carona gratuita',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: primaryColor,
                        ),
                      ),
                  ],
                );
              }),
            ),
          ),
          const SizedBox(height: 14),
          const _FreeRideNotice(),
        ],
      ),
    );
  }
}

class _FreeRideNotice extends StatelessWidget {
  const _FreeRideNotice();

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).primaryColor;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: primaryColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: primaryColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.volunteer_activism_outlined, color: primaryColor, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: TextStyle(fontSize: 13, color: Colors.grey.shade800),
                children: [
                  TextSpan(
                    text: 'A carona pode ser gratuita! ',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: primaryColor,
                    ),
                  ),
                  const TextSpan(
                    text: 'Deixe o valor em R\$ 0,00 para oferecer a viagem '
                        'sem custo aos passageiros.',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Botão final ─────────────────────────────────────────────────────────────

class _SubmitButton extends StatelessWidget {
  const _SubmitButton({required this.controller});

  final NewRideController controller;

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).primaryColor;

    return SizedBox(
      height: 52,
      child: Obx(() {
        final submitting = controller.isSubmitting.value;
        return ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryColor,
            foregroundColor: Colors.white,
            disabledBackgroundColor: primaryColor.withValues(alpha: 0.6),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          // Evita criar a carona duas vezes com toques repetidos
          onPressed: submitting ? null : controller.nextStep,
          child: submitting
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.white,
                  ),
                )
              : const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Criar carona',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    SizedBox(width: 6),
                    Icon(Icons.chevron_right),
                  ],
                ),
        );
      }),
    );
  }
}
