import 'package:flutter/material.dart';
import 'package:ownerside/pages/features/Order_page/order_backend/orders_backend.dart';
import 'package:ownerside/pages/features/Order_page/order_frontend/orderspage.dart';
import 'package:ownerside/pages/features/adv_page/adv_page.dart';
import 'package:ownerside/pages/features/dashboardPage/dashBoard_front/dashboard.dart';
import 'package:ownerside/pages/sessions/user_session_provider.dart';
import 'package:ownerside/pages/themes/design_tokens.dart';
import 'package:ownerside/pages/features/item_controller/menu_page_ui/dashboard_item.dart';
import 'package:ownerside/pages/features/profile_pages/settings_front_end/settings_page.dart';

import 'package:provider/provider.dart';

enum NavTab { dashboard, items, orders, advpage, settings } // ← advpage added

class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, required this.currentTab});

  final NavTab currentTab;

  static const _employeeAllowedTabs = {NavTab.orders, NavTab.settings};
  static const _superEmployeeAllowedTabs = {
    NavTab.orders,
    NavTab.advpage,
    NavTab.settings,
  };

  bool _isAllowed(NavTab tab, UserRole role, bool isEmployeeFree) {
    if (role == UserRole.employee) {
      return isEmployeeFree
          ? _superEmployeeAllowedTabs.contains(tab)
          : _employeeAllowedTabs.contains(tab);
    }
    return true;
  }

  void _go(
    BuildContext context,
    NavTab tab,
    UserRole role,
    bool isEmployeeFree,
  ) {
    if (tab == currentTab) return;
    if (!_isAllowed(tab, role, isEmployeeFree)) {
      debugPrint('Blocked: ${role.name} tried to access $tab');
      return;
    }

    Widget page;
    switch (tab) {
      case NavTab.dashboard:
        page = const DashBoard_page();
        break;
      case NavTab.items:
        page = const DashboardItemPage();
        break;
      case NavTab.orders:
        page = OrderPage(userRole: role, isEmployeeFree: isEmployeeFree);
        break;
      case NavTab.advpage:
        page = advpage(userRole: role, isEmployeeFree: isEmployeeFree);
        break;
      case NavTab.settings:
        page = const SettingsPage();
        break;
    }

    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final t = Tk.of(context);
    final session = context.watch<UserSession>();
    final role = session.role;
    final isEmployeeFree = session.isEmployeeFree;

    debugPrint('AppBottomNav build: role=${role.name}');

    final tabs = <Widget>[
      if (_isAllowed(NavTab.dashboard, role, isEmployeeFree)) // ← fixed
        _NavBtn(
          icon: Icons.grid_view_rounded,
          label: 'Dashboard',
          active: currentTab == NavTab.dashboard,
          onTap: () => _go(context, NavTab.dashboard, role, isEmployeeFree),
        ),
      if (_isAllowed(NavTab.items, role, isEmployeeFree)) // ← fixed
        _NavBtn(
          icon: Icons.inventory_2_outlined,
          label: 'Items',
          active: currentTab == NavTab.items,
          onTap: () => _go(context, NavTab.items, role, isEmployeeFree),
        ),
      if (_isAllowed(NavTab.orders, role, isEmployeeFree)) // ← fixed
        _NavBtn(
          icon: Icons.receipt_long_outlined,
          label: 'Orders',
          active: currentTab == NavTab.orders,
          onTap: () => _go(context, NavTab.orders, role, isEmployeeFree),
        ),
      if (_isAllowed(NavTab.advpage, role, isEmployeeFree)) // ← added
        _NavBtn(
          icon: Icons.campaign_outlined,
          label: 'Ads',
          active: currentTab == NavTab.advpage,
          onTap: () => _go(context, NavTab.advpage, role, isEmployeeFree),
        ),
      if (_isAllowed(NavTab.settings, role, isEmployeeFree)) // ← fixed
        _NavBtn(
          icon: Icons.settings_outlined,
          label: 'Settings',
          active: currentTab == NavTab.settings,
          onTap: () => _go(context, NavTab.settings, role, isEmployeeFree),
        ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(top: BorderSide(color: t.border)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisAlignment: tabs.length <= 2
                ? MainAxisAlignment.spaceEvenly
                : MainAxisAlignment.spaceAround,
            children: tabs,
          ),
        ),
      ),
    );
  }
}

class _NavBtn extends StatelessWidget {
  const _NavBtn({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Tk.of(context);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
            decoration: BoxDecoration(
              color: active ? t.primaryLight : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 21, color: active ? kPrimary : t.textMuted),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontFamily: 'Poppins',
              fontWeight: FontWeight.bold,
              color: active ? kPrimary : t.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
