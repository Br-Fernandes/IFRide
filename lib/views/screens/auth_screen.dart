import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:if_ride/controllers/auth_controller.dart';
import 'package:if_ride/models/auth_form_data.dart';
import 'package:if_ride/views/widgets/forgot_password_dialog.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final AuthFormData _formData = AuthFormData();
  String _documentNumber = '';
  DateTime? _birthDate;
  final _birthDateController = TextEditingController();
  bool _isObscure = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _birthDateController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    _formKey.currentState?.save();
    setState(() => _isLoading = true);

    final authController = Get.find<AuthController>();

    if (_formData.isLogin) {
      await authController.login(_formData.email, _formData.password);
    } else {
      await authController.register(
        _formData.name,
        _formData.email,
        _formData.password,
        _documentNumber,
        _formatIsoDate(_birthDate!),
      );
    }

    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _forgotPassword() async {
    // Reaproveita o e-mail já digitado no formulário de login
    _formKey.currentState?.save();
    final sent = await showForgotPasswordDialog(context, initialEmail: _formData.email.trim());
    if (!sent) return;
    Get.snackbar(
      'Verifique seu e-mail',
      'Se o e-mail estiver cadastrado, você vai receber um link para criar uma nova senha. '
          'O link vale por 15 minutos.',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: Colors.green,
      colorText: Colors.white,
      duration: const Duration(seconds: 6),
    );
  }

  @override
  Widget build(BuildContext context) {
    const verticalPadding = 24.0;
    const fieldGap = SizedBox(height: 16);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        // Rola quando não cabe (teclado aberto, tela pequena, fonte grande);
        // quando cabe, ocupa a tela toda com título no topo e o "Clique aqui" no rodapé.
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: verticalPadding, horizontal: 25),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - verticalPadding * 2).clamp(0, double.infinity),
              ),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _formData.isLogin ? 'Entrar' : 'Cadastrar',
                      style: const TextStyle(fontSize: 27, fontWeight: FontWeight.bold),
                    ),
                    const Spacer(),
                    const SizedBox(height: 24),
                    Form(
                      key: _formKey,
                      child: Column(
                        children: [
                          if (_formData.isSignup) ...[
                            _nameField(context),
                            fieldGap,
                            _documentField(context),
                            fieldGap,
                            _birthDateField(context),
                            fieldGap,
                          ],
                          _emailField(context),
                          fieldGap,
                          _passwordField(context, 'senha'),
                          if (_formData.isSignup) ...[
                            fieldGap,
                            _passwordField(context, 'confirmar senha'),
                          ],
                          const SizedBox(height: 24),
                          _submitButton(context),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Spacer(),
                    SizedBox(width: double.infinity, child: _toggleAuthMode()),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  TextFormField _nameField(BuildContext context) {
    return TextFormField(
      key: const ValueKey('name'),
      onSaved: (v) => _formData.name = v ?? '',
      validator: (v) {
        if (v == null || v.trim().length < 4) return 'Nome deve ter no mínimo 4 caracteres.';
        return null;
      },
      cursorColor: Theme.of(context).primaryColor,
      decoration: _decoration('nome completo', Icons.person),
    );
  }

  TextFormField _documentField(BuildContext context) {
    return TextFormField(
      key: const ValueKey('document'),
      onSaved: (v) => _documentNumber = v ?? '',
      validator: (v) {
        if (v == null || v.trim().length < 11) return 'CPF deve ter 11 dígitos.';
        return null;
      },
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(11),
      ],
      cursorColor: Theme.of(context).primaryColor,
      decoration: _decoration('CPF (somente números)', Icons.badge_outlined),
    );
  }

  TextFormField _birthDateField(BuildContext context) {
    return TextFormField(
      key: const ValueKey('birthDate'),
      controller: _birthDateController,
      readOnly: true,
      onTap: _selectBirthDate,
      validator: (_) {
        if (_birthDate == null) return 'Informe a data de nascimento.';
        return null;
      },
      cursorColor: Theme.of(context).primaryColor,
      decoration: _decoration('data de nascimento', Icons.cake_outlined),
    );
  }

  Future<void> _selectBirthDate() async {
    final today = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(today.year - 18, today.month, today.day),
      firstDate: DateTime(1900),
      // O backend exige uma data no passado
      lastDate: today.subtract(const Duration(days: 1)),
      initialDatePickerMode: DatePickerMode.year,
      helpText: 'Data de nascimento',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _birthDate = picked;
      _birthDateController.text =
          '${picked.day.toString().padLeft(2, '0')}/${picked.month.toString().padLeft(2, '0')}/${picked.year}';
    });
  }

  String _formatIsoDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  TextFormField _emailField(BuildContext context) {
    return TextFormField(
      key: const ValueKey('email'),
      onSaved: (v) => _formData.email = v ?? '',
      validator: (v) {
        if (v == null || !v.contains('@')) return 'E-mail inválido.';
        return null;
      },
      keyboardType: TextInputType.emailAddress,
      cursorColor: Theme.of(context).primaryColor,
      decoration: _decoration('e-mail', Icons.email),
    );
  }

  Widget _passwordField(BuildContext context, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        TextFormField(
          key: ValueKey(label),
          onSaved: (v) {
            if (label == 'senha') _formData.password = v ?? '';
          },
          validator: (v) {
            if (v == null || v.length < 8) return 'Senha deve ter no mínimo 8 caracteres.';
            return null;
          },
          obscureText: _isObscure,
          cursorColor: Theme.of(context).primaryColor,
          decoration: _decoration(label, Icons.lock_outlined).copyWith(
            suffixIcon: IconButton(
              onPressed: () => setState(() => _isObscure = !_isObscure),
              icon: Icon(_isObscure ? Icons.visibility : Icons.visibility_off),
            ),
          ),
        ),
        if (_formData.isLogin && label == 'senha')
          TextButton(
            onPressed: _isLoading ? null : _forgotPassword,
            child: Text(
              'Esqueceu a senha?',
              style: TextStyle(color: Theme.of(context).primaryColor),
            ),
          ),
      ],
    );
  }

  Widget _submitButton(BuildContext context) {
    // Altura fixa: proporcional à tela ficava minúsculo na horizontal
    return SizedBox(
      height: 52,
      width: double.infinity,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Theme.of(context).primaryColor,
          foregroundColor: Colors.white,
        ),
        onPressed: _isLoading ? null : _submit,
        child: _isLoading
            ? const CircularProgressIndicator(color: Colors.white)
            : Text(_formData.isSignup ? 'Criar Conta' : 'Entrar'),
      ),
    );
  }

  Widget _toggleAuthMode() {
    // Wrap: com fonte grande, o botão desce para a linha de baixo em vez de estourar
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          _formData.isSignup ? 'Já possui uma conta? ' : 'Ainda não tem uma conta? ',
          style: const TextStyle(fontSize: 14),
        ),
        TextButton(
          onPressed: () => setState(() => _formData.toggleAuthMode()),
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          child: const Text(
            'Clique aqui',
            style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  InputDecoration _decoration(String label, IconData icon) {
    return InputDecoration(
      label: Text(label),
      labelStyle: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
      prefixIcon: Icon(icon, size: 28),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: Colors.black),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: Colors.red),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: Colors.red),
      ),
    );
  }
}
