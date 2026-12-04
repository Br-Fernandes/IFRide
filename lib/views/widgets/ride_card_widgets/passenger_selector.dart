import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:if_ride/controllers/passenger_selector_controller.dart';

class PassengerSelector extends StatelessWidget {
  PassengerSelector({Key? key}) : super(key: key);

  final PassengerSelectorController controller = 
      Get.put(PassengerSelectorController());

  @override
  Widget build(BuildContext context) {
    // Tamanhos fixos: proporcionais à tela ficavam desproporcionais na horizontal
    const boxHeight = 56.0;
    const buttonSize = 40.0;

    return Obx(() {
      return Column(
        children: [
          const Text(
            "Quantidade de vagas disponíveis",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                height: boxHeight,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(45),
                  color: Theme.of(context).canvasColor,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.person, size: 36),
                    const SizedBox(width: 8),
                    Text(
                      controller.passengerCount.value.toString(),
                      style: const TextStyle(fontSize: 25),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Column(
                children: [
                  InkWell(
                    onTap: controller.canIncrement 
                        ? controller.increment 
                        : null,
                    child: Container(
                      height: buttonSize,
                      width: buttonSize,
                      decoration: BoxDecoration(
                        color: controller.canIncrement
                            ? Theme.of(context).canvasColor
                            : const Color.fromARGB(50, 191, 215, 106),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.add,
                        color: controller.canIncrement
                            ? Colors.black
                            : Colors.grey,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: controller.canDecrement
                        ? controller.decrement
                        : null,
                    child: Container(
                      height: buttonSize,
                      width: buttonSize,
                      decoration: BoxDecoration(
                        color: controller.canDecrement
                            ? const Color.fromARGB(255, 191, 236, 106)
                            : const Color.fromARGB(50, 191, 215, 106),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.remove,
                        color: controller.canDecrement
                            ? Colors.black
                            : Colors.grey,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      );
    });
  }
}