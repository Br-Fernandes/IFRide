import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:if_ride/controllers/auth_controller.dart';
import 'package:if_ride/controllers/global_chat_controller.dart';
import 'package:if_ride/controllers/vehicle_controller.dart';
import 'package:if_ride/views/screens/account_screen.dart';
import 'package:if_ride/views/screens/conversations_screen.dart';
import 'package:if_ride/views/screens/home_screen.dart';
import 'package:if_ride/views/screens/new_ride_screen.dart';
import 'package:if_ride/views/screens/register_driver_screen.dart';
import 'package:if_ride/views/screens/your_rides_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen>
    with WidgetsBindingObserver {
  int _currentIndex = 0;
  final _pageController = PageController();
  late final AuthController _authController;

  @override
  void initState() {
    super.initState();
    _authController = Get.find<AuthController>();
    final chatController = Get.put(GlobalChatController());
    unawaited(chatController.loadConversations());
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    if (Get.isRegistered<GlobalChatController>()) {
      Get.delete<GlobalChatController>();
    }
    super.dispose();
  }

  // Verifica role sempre que o app volta do background
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _authController.refreshRoleFromBackend();
    }
  }

  // Administrador não oferece caronas nem cadastra veículos (trabalho futuro):
  // a aba "Oferecer" fica escondida para ele.
  bool get _showOfferTab => !_authController.isAdmin;

  Future<void> _onTabTapped(int index) async {
    if (_showOfferTab && index == 1) {
      // Antes de decidir, verifica se o role foi atualizado no backend
      await _authController.refreshRoleFromBackend();
      if (!mounted) return; // ex.: logout durante a verificação

      if (!_authController.isDriver && !_authController.isAdmin) {
        Get.to(() => RegisterDriverScreen());
        return;
      }

      if (!Get.isRegistered<VehicleController>()) {
        Get.put(VehicleController());
      }
    }

    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final showOffer = _showOfferTab;
      final pages = <Widget>[
        const HomeScreen(),
        if (showOffer) NewRideScreen(),
        const YourRidesScreen(),
        ConversationsScreen(),
        AccountScreen(),
      ];
      // Garante índice válido caso a quantidade de abas mude
      final currentIndex = _currentIndex.clamp(0, pages.length - 1);

      return Scaffold(
        body: PageView(
          controller: _pageController,
          physics: const NeverScrollableScrollPhysics(),
          onPageChanged: (i) => setState(() => _currentIndex = i),
          children: pages,
        ),
        bottomNavigationBar: Obx(() {
          final checking = _authController.isCheckingRole.value;
          return BottomNavigationBar(
            currentIndex: currentIndex,
            items: [
              const BottomNavigationBarItem(
                icon: Icon(Icons.home_sharp),
                label: 'Início',
              ),
              if (showOffer)
                const BottomNavigationBarItem(
                  icon: Icon(Icons.add_circle),
                  label: 'Oferecer',
                ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.directions_car),
                label: 'Caronas',
              ),
              BottomNavigationBarItem(
                icon: Obx(() {
                  final count =
                      Get.find<GlobalChatController>().totalUnreadCount;
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      const Icon(Icons.message),
                      if (count > 0)
                        Positioned(
                          right: -10,
                          top: -6,
                          child: _NavigationUnreadBadge(count: count),
                        ),
                    ],
                  );
                }),
                label: 'Mensagens',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.person),
                label: 'Conta',
              ),
            ],
            type: BottomNavigationBarType.fixed,
            selectedItemColor: Theme.of(context).primaryColor,
            unselectedItemColor: Colors.grey,
            selectedLabelStyle: const TextStyle(fontSize: 12),
            unselectedLabelStyle: const TextStyle(fontSize: 12),
            backgroundColor: Colors.white,
            // Desabilita toque enquanto verifica role para evitar double-tap
            onTap: checking ? null : _onTabTapped,
          );
        }),
      );
    });
  }
}

class _NavigationUnreadBadge extends StatelessWidget {
  const _NavigationUnreadBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        color: Colors.red,
        borderRadius: BorderRadius.circular(10),
      ),
      alignment: Alignment.center,
      child: Text(
        count > 99 ? '99+' : '$count',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 9,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
