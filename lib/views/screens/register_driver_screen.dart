import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:if_ride/controllers/auth_controller.dart';
import 'package:if_ride/controllers/register_driver_controller.dart';
import 'package:if_ride/models/driver_application.dart';
import 'package:if_ride/services/driver_service.dart';

class RegisterDriverScreen extends StatelessWidget {
  RegisterDriverScreen({super.key});

  final _formKey = GlobalKey<FormState>();
  final controller = Get.put(RegisterDriverController());

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final primaryColor = Theme.of(context).primaryColor;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Form(
          key: _formKey,
          // Rola quando não cabe; quando cabe, os botões ficam no rodapé
          child: LayoutBuilder(
            builder: (context, constraints) {
              final padding = EdgeInsets.symmetric(
                horizontal: size.width * 0.06,
                vertical: 20,
              );
              return SingleChildScrollView(
                padding: padding,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - padding.vertical).clamp(0, double.infinity),
                  ),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHeader(),
                        const SizedBox(height: 24),
                        _buildInfoCard(),
                        const SizedBox(height: 20),
                        _buildSectionTitle('Dados da Habilitação'),
                        const SizedBox(height: 12),
                        _buildCnhField(),
                        const SizedBox(height: 12),
                        _buildCnhSecurityNumberField(),
                        const SizedBox(height: 12),
                        _buildCategoryDropdown(context, primaryColor),
                        const SizedBox(height: 12),
                        _buildExpirationPicker(context, primaryColor),
                        const SizedBox(height: 24),
                        const Spacer(),
                        _buildCheckStatusButton(context, primaryColor),
                        const SizedBox(height: 10),
                        _buildSubmitButton(context, primaryColor),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        GestureDetector(
          onTap: () => Get.back(),
          child: const Icon(Icons.arrow_back_ios_new, size: 20),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tornar-se Motorista',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              Text(
                'Envie sua solicitação para análise',
                style: TextStyle(fontSize: 12, color: Colors.black45),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInfoCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.shade100),
      ),
      child: const Row(
        children: [
          Icon(Icons.info_outline, color: Colors.blue, size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Após o envio, um administrador irá analisar sua solicitação. Quando aprovada, você poderá cadastrar veículos e oferecer caronas.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold));
  }

  Widget _buildCnhField() {
    return TextFormField(
      onSaved: (v) => controller.cnhNumber.value = v ?? '',
      validator: (v) {
        if (v == null || v.trim().isEmpty) return 'Informe o número da CNH.';
        if (v.trim().length != 11) return 'CNH deve ter exatamente 11 dígitos.';
        return null;
      },
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(11),
      ],
      style: const TextStyle(fontSize: 14),
      decoration: _inputDecoration('Número da CNH (11 dígitos)', Icons.badge_outlined),
    );
  }

  Widget _buildCnhSecurityNumberField() {
    return TextFormField(
      onSaved: (v) => controller.cnhSecurityNumber.value = v ?? '',
      validator: (v) {
        if (v == null || v.trim().isEmpty) return 'Informe o número de segurança da CNH.';
        return null;
      },
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(11),
      ],
      style: const TextStyle(fontSize: 14),
      decoration: _inputDecoration('Número de segurança da CNH', Icons.verified_user_outlined),
    );
  }

  Widget _buildCategoryDropdown(BuildContext context, Color primaryColor) {
    return DropdownButtonFormField<String>(
      initialValue: controller.cnhCategory.value,
      decoration: _inputDecoration('Categoria da CNH', Icons.category_outlined),
      items: controller.cnhCategories
          .map((cat) => DropdownMenuItem(value: cat, child: Text(cat)))
          .toList(),
      onChanged: (val) {
        if (val != null) controller.cnhCategory.value = val;
      },
    );
  }

  Widget _buildExpirationPicker(BuildContext context, Color primaryColor) {
    return Obx(() => GestureDetector(
          onTap: () => controller.selectExpiration(context),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.black26),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(Icons.calendar_today_outlined, size: 20, color: Colors.black54),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    controller.cnhExpiration.value == null
                        ? 'Validade da CNH *'
                        : controller.formattedExpiration,
                    style: TextStyle(
                      fontSize: 14,
                      color: controller.cnhExpiration.value == null
                          ? Colors.black54
                          : Colors.black87,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ));
  }

  // Consulta a última solicitação do usuário para distinguir pendente de recusada.
  Future<void> _showApplicationStatus() async {
    DriverApplicationSummary? application;
    try {
      application = await DriverService().getMyApplication();
    } catch (_) {
      // 404 = nenhuma solicitação; demais erros tratados abaixo como "sem dados"
    }

    final _ApplicationStatusSheet sheet;
    if (application == null) {
      sheet = const _ApplicationStatusSheet(
        icon: Icons.search_off_rounded,
        color: Colors.blueGrey,
        badge: 'Sem solicitação',
        title: 'Nenhuma solicitação encontrada',
        message: 'Você ainda não enviou uma solicitação para ser motorista. '
            'Preencha os dados da CNH e envie para análise.',
      );
    } else if (application.applicationStatus == 'DENIED') {
      final reason = application.rejectionReason?.trim();
      sheet = _ApplicationStatusSheet(
        icon: Icons.cancel_rounded,
        color: Colors.red.shade600,
        badge: 'Recusada',
        title: 'Solicitação recusada',
        message: 'Um administrador analisou seus dados e não aprovou a solicitação.',
        reason: (reason == null || reason.isEmpty) ? null : reason,
        footer: 'Você pode corrigir os dados e enviar uma nova solicitação.',
      );
    } else {
      sheet = _ApplicationStatusSheet(
        icon: Icons.hourglass_top_rounded,
        color: Colors.orange.shade700,
        badge: 'Em análise',
        title: 'Solicitação em análise',
        message: 'Sua solicitação foi recebida e está aguardando a avaliação '
            'de um administrador. Volte mais tarde para conferir.',
      );
    }

    Get.bottomSheet(sheet, isScrollControlled: true);
  }

  Widget _buildCheckStatusButton(BuildContext context, Color primaryColor) {
    final authController = Get.find<AuthController>();
    return Obx(() => SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: primaryColor,
              side: BorderSide(color: primaryColor),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: authController.isCheckingRole.value
                ? null
                : () async {
                    final canCheck = await authController.refreshRoleFromBackend();
                    if (!canCheck) {
                      // userId não disponível — re-login resolve
                      Get.dialog(AlertDialog(
                        title: const Text('Reconexão necessária'),
                        content: const Text(
                            'Saia e entre novamente para sincronizar seu status de motorista.'),
                        actions: [
                          TextButton(
                              onPressed: () => Get.back(),
                              child: const Text('Cancelar')),
                          ElevatedButton(
                              onPressed: () {
                                Get.back();
                                authController.logout();
                              },
                              child: const Text('Sair agora')),
                        ],
                      ));
                    } else if (authController.isDriver) {
                      Get.back();
                      Get.snackbar(
                        'Aprovado!',
                        'Sua solicitação foi aprovada. Agora você é motorista!',
                        snackPosition: SnackPosition.BOTTOM,
                        backgroundColor: Colors.green.shade600,
                        colorText: Colors.white,
                        duration: const Duration(seconds: 4),
                      );
                    } else {
                      await _showApplicationStatus();
                    }
                  },
            icon: authController.isCheckingRole.value
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh, size: 18),
            label: Text(
              authController.isCheckingRole.value
                  ? 'Verificando...'
                  : 'Verificar status da solicitação',
              style: const TextStyle(fontSize: 14),
            ),
          ),
        ));
  }

  Widget _buildSubmitButton(BuildContext context, Color primaryColor) {
    return Obx(() => SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: controller.isLoading.value
                ? null
                : () {
                    final isValid = _formKey.currentState?.validate() ?? false;
                    if (!isValid) return;
                    if (controller.cnhExpiration.value == null) {
                      Get.snackbar('Campo obrigatório', 'Selecione a data de validade da CNH.',
                          snackPosition: SnackPosition.BOTTOM,
                          backgroundColor: Colors.red.shade600,
                          colorText: Colors.white);
                      return;
                    }
                    _formKey.currentState?.save();
                    controller.submit();
                  },
            child: controller.isLoading.value
                ? const CircularProgressIndicator(color: Colors.white)
                : const Text(
                    'Enviar solicitação',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
          ),
        ));
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.black54, fontSize: 13),
      prefixIcon: Icon(icon, size: 20),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.black26),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.black87),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.red),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.red),
      ),
    );
  }
}

class _ApplicationStatusSheet extends StatelessWidget {
  const _ApplicationStatusSheet({
    required this.icon,
    required this.color,
    required this.badge,
    required this.title,
    required this.message,
    this.reason,
    this.footer,
  });

  final IconData icon;
  final Color color;
  final String badge;
  final String title;
  final String message;
  final String? reason;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 24),
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 40),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  badge.toUpperCase(),
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: Colors.grey.shade700, height: 1.4),
              ),
              if (reason != null) ...[
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: color.withValues(alpha: 0.25)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.chat_bubble_outline_rounded, size: 16, color: color),
                          const SizedBox(width: 6),
                          Text(
                            'Motivo informado',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: color,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        reason!,
                        style: const TextStyle(fontSize: 14, color: Colors.black87, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
              if (footer != null) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Icon(Icons.info_outline_rounded, size: 16, color: Colors.grey.shade600),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        footer!,
                        style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () => Get.back(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).primaryColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: const Text(
                    'Entendi',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
