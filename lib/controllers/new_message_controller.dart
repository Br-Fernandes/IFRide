import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:if_ride/controllers/auth_controller.dart';
import 'package:if_ride/controllers/chat_controller.dart';
import 'package:if_ride/utils/profanity_filter.dart';

class NewMessageController extends GetxController {
  final ChatController chatController;

  NewMessageController(this.chatController);

  final _message = ''.obs;
  final _messageController = TextEditingController();
  final isSending = false.obs;

  String get message => _message.value;
  set message(String msg) => _message.value = msg;

  TextEditingController get messageController => _messageController;

  Future<void> sendMessage() async {
    final text = _message.value.trim();
    if (text.isEmpty || isSending.value) return;

    final user = Get.find<AuthController>().currentUser;
    // Limpa na hora para a conversa fluir; o texto volta se o envio falhar
    _messageController.clear();
    _message.value = '';
    isSending.value = true;

    final result = await chatController.save(ProfanityFilter.censor(text), user.value!);
    isSending.value = false;
    if (result == SendResult.sent) return;

    if (result != SendResult.blocked && _message.value.isEmpty) {
      _messageController.text = text;
      _message.value = text;
    }
    Get.snackbar(
      'Mensagem não enviada',
      switch (result) {
        SendResult.notConnected => 'Sem conexão com o chat. Aguarde a reconexão e tente novamente.',
        SendResult.blocked => 'Esta conversa foi encerrada.',
        _ => 'Não foi possível enviar a mensagem. Tente novamente.',
      },
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: Colors.red.shade600,
      colorText: Colors.white,
      margin: const EdgeInsets.all(16),
      borderRadius: 12,
    );
  }

  @override
  void onClose() {
    _messageController.dispose();
    super.onClose();
  }
}
