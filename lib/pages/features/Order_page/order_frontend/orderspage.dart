import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:ownerside/pages/features/Order_page/delivery/DeliveryMapPage.dart';
import 'package:ownerside/pages/features/Order_page/delivery/delivery_agent_model.dart';
import 'package:ownerside/pages/features/Order_page/order_backend/notification_service.dart';
import 'package:ownerside/pages/features/Order_page/order_backend/orders_backend.dart';
import 'package:ownerside/pages/navigation/bottom_navigation.dart';
import 'package:ownerside/pages/providers/theme_provider.dart';
import 'package:ownerside/pages/sessions/user_session_provider.dart';
import 'package:ownerside/pages/themes/design_tokens.dart';
import 'package:provider/provider.dart';

class OrderPage extends StatefulWidget {
  const OrderPage({
    super.key,
    required this.userRole,
    required this.isEmployeeFree,
  });

  final UserRole userRole;
  final bool isEmployeeFree;

  @override
  State<OrderPage> createState() => _OrderPageState();
}

class _OrderPageState extends State<OrderPage> {
  static const List<String> _filterLabels = [
    'All',
    'Placed',
    'Confirmed',
    'Out for Delivery',
    'Completed',
  ];

  String _selectedFilter = 'All';
  StreamSubscription<void>? _assignmentSub;

  // ── Audio ──
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isAlertPlaying = false;

  @override
  void initState() {
    super.initState();
    NotificationService.requestPermission();
    if (widget.userRole == UserRole.owner) _startAutoAssignment();
  }

  @override
  void dispose() {
    _assignmentSub?.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }

  void _startAutoAssignment() {
    AssignmentService.assignPending();
    _assignmentSub = AssignmentService.watchAndAssign().listen(
      (_) {},
      onError: (e) => debugPrint('Assignment stream error: $e'),
    );
  }

  Future<void> _playAlert() async {
    if (_isAlertPlaying) return;

    // No beep after 9:00 PM
    final hour = DateTime.now().hour;
    if (hour >= 21) return;

    try {
      _isAlertPlaying = true;
      await _audioPlayer.setReleaseMode(ReleaseMode.loop);
      await _audioPlayer.play(AssetSource('sounds/alert.mp3'));
      Future.delayed(const Duration(seconds: 10), _stopAlert);
    } catch (e) {
      debugPrint('Alert sound error: $e');
      _isAlertPlaying = false;
    }
  }

  Future<void> _stopAlert() async {
    if (!_isAlertPlaying) return;
    try {
      await _audioPlayer.stop();
      _isAlertPlaying = false;
    } catch (e) {
      debugPrint('Stop alert error: $e');
    }
  }

  Future<void> _onStatusChanged(
    BuildContext context,
    OrderModel order,
    OrderStatus newStatus,
  ) async {
    try {
      await OrderService.updateStatus(order.id, newStatus);
      debugPrint('FCM token for order ${order.id}: "${order.fcmToken}"');

      switch (newStatus) {
        case OrderStatus.confirmed:
          await OrderService.deductStock(order.items);
          if (order.fcmToken.isNotEmpty) {
            await NotificationService.notifyCustomerOrderConfirmed(
              customerFcmToken: order.fcmToken,
              orderId: order.id,
              amount: order.grandTotal,
              username: order.username,
            );
          }
          break;

        case OrderStatus.outForDelivery:
          if (order.assignedTo == null || order.assignedTo!.isEmpty) {
            final autoAssigned =
                await DeliveryAgentService.autoAssignIfUnassigned(order.id);
            if (autoAssigned != null && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('✓ Automatically assigned to ${autoAssigned.name}'),
                  backgroundColor: const Color(0xFF1E6B35),
                ),
              );
            }
          }
          if (order.fcmToken.isNotEmpty) {
            await NotificationService.notifyCustomerOutForDelivery(
              customerFcmToken: order.fcmToken,
              orderId: order.id,
              username: order.username,
            );
          }
          break;

        case OrderStatus.completed:
          if (order.fcmToken.isNotEmpty) {
            await NotificationService.notifyCustomerOrderDelivered(
              customerFcmToken: order.fcmToken,
              orderId: order.id,
              username: order.username,
            );
          }
          if (widget.userRole == UserRole.employee) {
            final session = context.read<UserSession>();
            await AssignmentService.freeEmployee(
              ownerUid: session.ownerUid,
              employeeKey: session.employeeKey,
            );
            session.updateFreeStatus(true);
          }
          await _clearOrderAssignment(order.id);
          break;

        case OrderStatus.rejected:
          if (order.fcmToken.isNotEmpty) {
            await NotificationService.notifyCustomerOrderRejected(
              customerFcmToken: order.fcmToken,
              orderId: order.id,
              username: order.username,
            );
          }
          if (widget.userRole == UserRole.employee) {
            final session = context.read<UserSession>();
            await AssignmentService.freeEmployee(
              ownerUid: session.ownerUid,
              employeeKey: session.employeeKey,
            );
            session.updateFreeStatus(true);
          }
          await _clearOrderAssignment(order.id);
          break;

        default:
          break;
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to update: $e')));
    }
  }

  Future<void> _clearOrderAssignment(String orderId) async {
    try {
      await FirebaseDatabase.instance.ref('orders/$orderId').update({
        'assignedAt': null,
        'assignedTo': null,
      });
    } catch (e) {
      debugPrint('Failed to clear assignment on order $orderId: $e');
    }
  }

  Future<void> _onPaidChanged(
    BuildContext context,
    OrderModel order,
    bool isPaid,
  ) async {
    try {
      await OrderService.updatePaid(order.id, isPaid);
      if (isPaid && order.fcmToken.isNotEmpty) {
        await NotificationService.notifyCustomerPaymentReceived(
          customerFcmToken: order.fcmToken,
          orderId: order.id,
          amount: order.grandTotal,
          username: order.username,
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to update payment: $e')));
    }
  }

  Future<void> _openMap(OrderModel order) async {
    if (!context.mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DeliveryMapPage(
          deliveryAddress: order.location,
          customerName: order.customerName,
          orderId: order.id,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = context.select<ThemeProvider, bool>((t) => t.isDarkMode);

    // ✅ Read session to determine which view to show
    final session = context.watch<UserSession>();

    return Scaffold(
      backgroundColor: isDarkMode
          ? const Color(0xFF121212)
          : const Color(0xFFFFF5EE),
      appBar: _buildAppBar(isDarkMode),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PageHeader(isDarkMode: isDarkMode),
          _FilterTabBar(
            isDarkMode: isDarkMode,
            selectedFilter: _selectedFilter,
            labels: _filterLabels,
            onFilterChanged: (f) => setState(() => _selectedFilter = f),
          ),
          const _SectionLabel(label: 'ORDERS'),
          Expanded(
            // ✅ owner OR super_employee with manageOrders → full order view
            // ✅ regular employee → address-only assigned orders view
            child: session.canManageOrders
                ? _OwnerOrderList(
                    selectedFilter: _selectedFilter,
                    isDarkMode: isDarkMode,
                    onStatusChanged: (order, s) =>
                        _onStatusChanged(context, order, s),
                    onPaidChanged: (order, paid) =>
                        _onPaidChanged(context, order, paid),
                    onPlayAlert: _playAlert,
                    onStopAlert: _stopAlert,
                    onOpenMap: _openMap,
                  )
                : _EmployeeOrderList(
                    isDarkMode: isDarkMode,
                    selectedFilter: _selectedFilter,
                    onStatusChanged: (order, s) =>
                        _onStatusChanged(context, order, s),
                    onOpenMap: _openMap,
                  ),
          ),
        ],
      ),
      bottomNavigationBar: const AppBottomNav(currentTab: NavTab.orders),
    );
  }

  PreferredSizeWidget _buildAppBar(bool isDarkMode) {
    return AppBar(
      backgroundColor: isDarkMode ? const Color(0xFF1A1A1A) : Colors.white,
      foregroundColor: isDarkMode ? Colors.white : Colors.black,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(
          color: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200,
          height: 1,
        ),
      ),
      title: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: kPrimary,
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Icon(
              Icons.storefront_rounded,
              color: Colors.white,
              size: 15,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'VMART',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              fontFamily: 'Poppins',
              color: isDarkMode ? Colors.white : Colors.black,
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: Icon(
            Icons.notifications_outlined,
            size: 20,
            color: isDarkMode ? Colors.grey.shade400 : Colors.grey,
          ),
          onPressed: () {},
        ),
        const Padding(
          padding: EdgeInsets.only(right: 14),
          child: CircleAvatar(
            radius: 14,
            backgroundColor: kPrimary,
            child: Text(
              'SV',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                fontFamily: 'Poppins',
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────
// Owner order list — also used for super_employee
// ─────────────────────────────────────────────

class _OwnerOrderList extends StatelessWidget {
  const _OwnerOrderList({
    required this.selectedFilter,
    required this.isDarkMode,
    required this.onStatusChanged,
    required this.onPaidChanged,
    required this.onPlayAlert,
    required this.onStopAlert,
    required this.onOpenMap,
  });

  final String selectedFilter;
  final bool isDarkMode;
  final void Function(OrderModel, OrderStatus) onStatusChanged;
  final void Function(OrderModel, bool) onPaidChanged;
  final VoidCallback onPlayAlert;
  final VoidCallback onStopAlert;
  final Future<void> Function(OrderModel) onOpenMap;

  @override
  Widget build(BuildContext context) {
    // ✅ Always use allOrdersStream — both owner and super_employee see all orders
    return StreamBuilder<List<OrderModel>>(
      stream: OrderService.allOrdersStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _ErrorView(message: snapshot.error.toString());
        }

        final all = snapshot.data ?? [];
        final orders = OrderService.filter(all, selectedFilter);

        final hasNewUnassigned = all.any(
          (o) => o.status == OrderStatus.placed && !o.isAssigned,
        );
        if (hasNewUnassigned) {
          onPlayAlert();
        } else {
          onStopAlert();
        }

        final newCount = all
            .where((o) => o.status == OrderStatus.placed)
            .length;
        final doneCount = all
            .where((o) => o.status == OrderStatus.completed)
            .length;
        final confCount = all
            .where((o) => o.status == OrderStatus.confirmed)
            .length;

        return Column(
          children: [
            _StatRow(
              active: newCount,
              done: doneCount,
              confirmed: confCount,
              isDarkMode: isDarkMode,
            ),
            if (orders.isEmpty)
              const Expanded(child: _EmptyView())
            else
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: orders.length,
                  itemBuilder: (_, i) => _FullOrderCard(
                    order: orders[i],
                    isDarkMode: isDarkMode,
                    onStatusChanged: (s) => onStatusChanged(orders[i], s),
                    onPaidChanged: (paid) => onPaidChanged(orders[i], paid),
                    onOpenMap: onOpenMap,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ─────────────────────────────────────────────
// Employee order list — regular employee only
// ─────────────────────────────────────────────

class _EmployeeOrderList extends StatelessWidget {
  const _EmployeeOrderList({
    required this.isDarkMode,
    required this.selectedFilter,
    required this.onStatusChanged,
    required this.onOpenMap,
  });

  final bool isDarkMode;
  final String selectedFilter;
  final void Function(OrderModel, OrderStatus) onStatusChanged;
  final Future<void> Function(OrderModel) onOpenMap;

  @override
  Widget build(BuildContext context) {
    final authUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (authUid.isEmpty) {
      return const Center(
        child: Text(
          'Not signed in.',
          style: TextStyle(fontFamily: 'Poppins', color: Colors.grey),
        ),
      );
    }

    return StreamBuilder<List<OrderModel>>(
      stream: OrderService.employeeOrdersStream(authUid),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _ErrorView(message: snapshot.error.toString());
        }

        final all = snapshot.data ?? [];
        final orders = OrderService.filter(all, selectedFilter);

        if (orders.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.inbox_outlined,
                  size: 48,
                  color: isDarkMode
                      ? Colors.grey.shade700
                      : Colors.grey.shade300,
                ),
                const SizedBox(height: 12),
                const Text(
                  'No orders assigned to you yet.',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    color: Colors.grey,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'New orders will appear here automatically.',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    color: Colors.grey,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          itemCount: orders.length,
          itemBuilder: (_, i) => _EmployeeOrderCard(
            order: orders[i],
            isDarkMode: isDarkMode,
            onStatusChanged: (s) => onStatusChanged(orders[i], s),
            onOpenMap: onOpenMap,
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────
// Full order card — Owner + Super Employee
// ─────────────────────────────────────────────

class _FullOrderCard extends StatelessWidget {
  const _FullOrderCard({
    required this.order,
    required this.isDarkMode,
    required this.onStatusChanged,
    required this.onPaidChanged,
    required this.onOpenMap,
  });

  final OrderModel order;
  final bool isDarkMode;
  final ValueChanged<OrderStatus> onStatusChanged;
  final ValueChanged<bool> onPaidChanged;
  final Future<void> Function(OrderModel) onOpenMap;

  @override
  Widget build(BuildContext context) {
    final textColor = isDarkMode ? Colors.white : Colors.black;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade100,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header ──
            Row(
              children: [
                Text(
                  '#${order.id.length > 10 ? order.id.substring(1, 11) : order.id}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    color: textColor,
                  ),
                ),
                const SizedBox(width: 8),
                _AssignedBadge(isAssigned: order.isAssigned),
                const Spacer(),
                _StatusDropdown(
                  currentStatus: order.status,
                  onChanged: onStatusChanged,
                ),
              ],
            ),
            const SizedBox(height: 8),

            // ── Customer info ──
            if (order.username.isNotEmpty)
              _InfoRow(
                icon: Icons.person_outline,
                value: order.username,
                isDarkMode: isDarkMode,
              ),
            if (order.phone.isNotEmpty)
              _InfoRow(
                icon: Icons.phone_outlined,
                value: order.phone,
                isDarkMode: isDarkMode,
              ),

            // ── Assigned Delivery Agent Chip ──
            if (order.assignedTo != null && order.assignedTo!.isNotEmpty)
              Container(
                margin: const EdgeInsets.symmetric(vertical: 4),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF4FF),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color(0xFF1355A0).withOpacity(0.2),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.delivery_dining_rounded,
                      size: 16,
                      color: Color(0xFF1355A0),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Delivery Agent: ${order.assignedAgentName != null && order.assignedAgentName!.isNotEmpty ? order.assignedAgentName! : 'Assigned Agent'}',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1355A0),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (order.assignedAgentPhone != null &&
                        order.assignedAgentPhone!.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: () async {
                          final uri =
                              Uri.parse('tel:${order.assignedAgentPhone}');
                          if (await canLaunchUrl(uri)) await launchUrl(uri);
                        },
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: Color(0xFF1E6B35),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.call_rounded,
                            size: 11,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

            // ── Location with map button ──
            if (order.location.isNotEmpty)
              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 14,
                    color: Colors.grey,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      order.location,
                      style: const TextStyle(
                        color: Colors.grey,
                        fontFamily: 'Poppins',
                        fontSize: 12,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (order.latitude != 0 && order.longitude != 0)
                    GestureDetector(
                      onTap: () => onOpenMap(order),
                      child: Container(
                        margin: const EdgeInsets.only(left: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: kPrimary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Map',
                          style: TextStyle(
                            color: kPrimary,
                            fontFamily: 'Poppins',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),

            const SizedBox(height: 6),

            // ── Items ──
            if (order.items.isNotEmpty) ...[
              ...order.items.map(
                (item) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      const Icon(Icons.circle, size: 5, color: Colors.grey),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '${item.name} ×${item.quantity}',
                          style: const TextStyle(
                            color: Colors.grey,
                            fontFamily: 'Poppins',
                            fontSize: 12,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '₹${item.total.toStringAsFixed(0)}',
                        style: TextStyle(
                          color: textColor,
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Divider(
                height: 14,
                color: isDarkMode
                    ? Colors.grey.shade800
                    : const Color(0xFFF0F0F0),
              ),
            ],

            // ── Totals ──
            _TotalRow(
              label: 'Subtotal',
              value: '₹${order.subtotal.toStringAsFixed(0)}',
              textColor: textColor,
            ),
            if (order.delivery > 0)
              _TotalRow(
                label: 'Delivery',
                value: '₹${order.delivery.toStringAsFixed(0)}',
                textColor: textColor,
              ),
            _TotalRow(
              label: 'Grand Total',
              value: '₹${order.grandTotal.toStringAsFixed(0)}',
              textColor: kPrimary,
              bold: true,
            ),

            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.access_time_rounded,
                  size: 12,
                  color: Colors.grey,
                ),
                const SizedBox(width: 4),
                Text(
                  order.timeAgo,
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 11,
                    fontFamily: 'Poppins',
                  ),
                ),
              ],
            ),

            // ── Paid toggle ──
            const SizedBox(height: 10),
            Divider(
              height: 1,
              color: isDarkMode
                  ? Colors.grey.shade800
                  : const Color(0xFFF0F0F0),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: order.isPaid
                        ? const Color(0xFFEAF7EE)
                        : const Color(0xFFFFF0E0),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    order.isPaid
                        ? Icons.currency_rupee
                        : Icons.currency_rupee_outlined,
                    size: 14,
                    color: order.isPaid
                        ? const Color(0xFF1E6B35)
                        : const Color(0xFFC45200),
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Payment',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                    Text(
                      order.isPaid ? 'Paid ✓' : 'Not paid yet',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        color: order.isPaid
                            ? const Color(0xFF1E6B35)
                            : Colors.grey,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Switch(
                  value: order.isPaid,
                  activeThumbColor: const Color(0xFF1E6B35),
                  onChanged: onPaidChanged,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Employee order card — regular employee only
// ─────────────────────────────────────────────

class _EmployeeOrderCard extends StatelessWidget {
  const _EmployeeOrderCard({
    required this.order,
    required this.isDarkMode,
    required this.onStatusChanged,
    required this.onOpenMap,
  });

  final OrderModel order;
  final bool isDarkMode;
  final ValueChanged<OrderStatus> onStatusChanged;
  final Future<void> Function(OrderModel) onOpenMap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade100,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: kPrimary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.receipt_long_outlined,
                    size: 16,
                    color: kPrimary,
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '#${order.id.length > 10 ? order.id.substring(1, 11) : order.id}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Poppins',
                        fontSize: 13,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                    Text(
                      order.timeAgo,
                      style: const TextStyle(
                        color: Colors.grey,
                        fontFamily: 'Poppins',
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: order.status.badgeBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    order.status.label,
                    style: TextStyle(
                      color: order.status.badgeText,
                      fontFamily: 'Poppins',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (order.username.isNotEmpty)
              _InfoRow(
                icon: Icons.person_outline,
                value: order.username,
                isDarkMode: isDarkMode,
              ),
            if (order.phone.isNotEmpty)
              _InfoRow(
                icon: Icons.phone_outlined,
                value: order.phone,
                isDarkMode: isDarkMode,
              ),

            if (order.location.isNotEmpty) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 14,
                    color: Colors.grey,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      order.location,
                      style: const TextStyle(
                        color: Colors.grey,
                        fontFamily: 'Poppins',
                        fontSize: 12,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (order.latitude != 0 && order.longitude != 0) ...[
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: () => onOpenMap(order),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1355A0).withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFF1355A0).withOpacity(0.3),
                      ),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.map_outlined,
                          size: 16,
                          color: Color(0xFF1355A0),
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Open Delivery Location in Maps',
                          style: TextStyle(
                            color: Color(0xFF1355A0),
                            fontFamily: 'Poppins',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],

            const SizedBox(height: 10),

            if (order.items.isNotEmpty) ...[
              ...order.items.map(
                (item) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      const Icon(Icons.circle, size: 5, color: Colors.grey),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '${item.name} ×${item.quantity}',
                          style: const TextStyle(
                            color: Colors.grey,
                            fontFamily: 'Poppins',
                            fontSize: 12,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '₹${item.total.toStringAsFixed(0)}',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: isDarkMode ? Colors.white : Colors.black,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Divider(
                height: 14,
                color: isDarkMode
                    ? Colors.grey.shade800
                    : const Color(0xFFF0F0F0),
              ),
            ],

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Grand Total',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: Colors.grey,
                  ),
                ),
                Text(
                  '₹${order.grandTotal.toStringAsFixed(0)}',
                  style: const TextStyle(
                    color: kPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    fontFamily: 'Poppins',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildActions(),
          ],
        ),
      ),
    );
  }

  Widget _buildActions() {
    switch (order.status) {
      case OrderStatus.confirmed:
        return Row(
          children: [
            Expanded(
              child: _ActionBtn(
                label: 'Out for Delivery',
                icon: Icons.delivery_dining,
                color: const Color(0xFF1355A0),
                onTap: () => onStatusChanged(OrderStatus.outForDelivery),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ActionBtn(
                label: 'Reject',
                icon: Icons.close,
                color: Colors.red,
                outlined: true,
                onTap: () => onStatusChanged(OrderStatus.rejected),
              ),
            ),
          ],
        );

      case OrderStatus.outForDelivery:
        return _ActionBtn(
          label: 'Mark as Delivered',
          icon: Icons.check_circle_outline,
          color: const Color(0xFF1E6B35),
          onTap: () => onStatusChanged(OrderStatus.completed),
        );

      case OrderStatus.completed:
        return const Row(
          children: [
            Icon(Icons.check_circle, color: Color(0xFF1E6B35), size: 16),
            SizedBox(width: 6),
            Text(
              'Order Delivered',
              style: TextStyle(
                color: Color(0xFF1E6B35),
                fontFamily: 'Poppins',
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        );

      case OrderStatus.rejected:
        return const Row(
          children: [
            Icon(Icons.cancel_outlined, color: Colors.red, size: 16),
            SizedBox(width: 6),
            Text(
              'Order Rejected',
              style: TextStyle(
                color: Colors.red,
                fontFamily: 'Poppins',
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        );

      default:
        return const SizedBox.shrink();
    }
  }
}

// ─────────────────────────────────────────────
// Shared small widgets
// ─────────────────────────────────────────────

class _AssignedBadge extends StatelessWidget {
  const _AssignedBadge({required this.isAssigned});
  final bool isAssigned;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: isAssigned ? const Color(0xFFEAF7EE) : const Color(0xFFFFF0E0),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        isAssigned ? 'Assigned' : 'Unassigned',
        style: TextStyle(
          fontSize: 10,
          fontFamily: 'Poppins',
          fontWeight: FontWeight.w600,
          color: isAssigned ? const Color(0xFF1E6B35) : const Color(0xFFC45200),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.value,
    required this.isDarkMode,
  });
  final IconData icon;
  final String value;
  final bool isDarkMode;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 14, color: Colors.grey),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              value,
              style: TextStyle(
                color: isDarkMode ? Colors.white70 : Colors.black87,
                fontFamily: 'Poppins',
                fontSize: 12,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow({
    required this.label,
    required this.value,
    required this.textColor,
    this.bold = false,
  });
  final String label, value;
  final Color textColor;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.grey,
              fontFamily: 'Poppins',
              fontSize: 12,
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: textColor,
              fontFamily: 'Poppins',
              fontSize: bold ? 15 : 12,
              fontWeight: bold ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionBtn extends StatelessWidget {
  const _ActionBtn({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
    this.outlined = false,
  });
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: outlined ? Colors.transparent : color,
          borderRadius: BorderRadius.circular(10),
          border: outlined ? Border.all(color: color) : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14, color: outlined ? color : Colors.white),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: outlined ? color : Colors.white,
                fontFamily: 'Poppins',
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusDropdown extends StatelessWidget {
  const _StatusDropdown({required this.currentStatus, required this.onChanged});
  final OrderStatus currentStatus;
  final ValueChanged<OrderStatus> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: currentStatus.badgeBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<OrderStatus>(
          value: currentStatus,
          isDense: true,
          icon: const Icon(Icons.keyboard_arrow_down, size: 14),
          style: TextStyle(
            color: currentStatus.badgeText,
            fontFamily: 'Poppins',
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
          items: OrderStatus.values
              .map((s) => DropdownMenuItem(value: s, child: Text(s.label)))
              .toList(),
          onChanged: (val) {
            if (val != null) onChanged(val);
          },
        ),
      ),
    );
  }
}

class _PageHeader extends StatelessWidget {
  const _PageHeader({required this.isDarkMode});
  final bool isDarkMode;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 16, top: 16, bottom: 2),
          child: Text(
            'Orders',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              fontFamily: 'Poppins',
              color: isDarkMode ? Colors.white : Colors.black,
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.only(left: 16, bottom: 14),
          child: Text(
            'Track and manage your orders',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey,
              fontFamily: 'Poppins',
            ),
          ),
        ),
      ],
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({
    required this.active,
    required this.done,
    required this.confirmed,
    required this.isDarkMode,
  });
  final int active, done, confirmed;
  final bool isDarkMode;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          _StatCard(
            number: '$active',
            label: 'New',
            icon: Icons.fiber_new_outlined,
            iconBg: const Color(0xFFFFF0E0),
            iconColor: kPrimary,
            isDarkMode: isDarkMode,
          ),
          const SizedBox(width: 8),
          _StatCard(
            number: '$done',
            label: 'Done',
            icon: Icons.check_circle_outline_rounded,
            iconBg: const Color(0xFFEAF7EE),
            iconColor: const Color(0xFF1E6B35),
            isDarkMode: isDarkMode,
          ),
          const SizedBox(width: 8),
          _StatCard(
            number: '$confirmed',
            label: 'Confirmed',
            icon: Icons.hourglass_empty_rounded,
            iconBg: const Color(0xFFFFF8E0),
            iconColor: const Color(0xFFB07800),
            isDarkMode: isDarkMode,
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.number,
    required this.label,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.isDarkMode,
  });
  final String number, label;
  final IconData icon;
  final Color iconBg, iconColor;
  final bool isDarkMode;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        height: 90,
        decoration: BoxDecoration(
          color: isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade100,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 15, color: iconColor),
            ),
            const SizedBox(height: 6),
            Text(
              number,
              style: const TextStyle(
                color: kPrimary,
                fontSize: 18,
                fontWeight: FontWeight.bold,
                fontFamily: 'Poppins',
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                color: Colors.grey,
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w400,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterTabBar extends StatelessWidget {
  const _FilterTabBar({
    required this.isDarkMode,
    required this.selectedFilter,
    required this.labels,
    required this.onFilterChanged,
  });
  final bool isDarkMode;
  final String selectedFilter;
  final List<String> labels;
  final ValueChanged<String> onFilterChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: labels.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final label = labels[i];
          final selected = selectedFilter == label;
          return GestureDetector(
            onTap: () => onFilterChanged(label),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: selected ? kPrimary : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected
                      ? kPrimary
                      : isDarkMode
                      ? Colors.grey.shade700
                      : Colors.grey.shade300,
                ),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : Colors.grey,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, left: 16, bottom: 6),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.grey,
          fontSize: 11,
          fontFamily: 'Poppins',
          fontWeight: FontWeight.w600,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView();
  @override
  Widget build(BuildContext context) => const Center(
    child: Text(
      'No orders found.',
      style: TextStyle(fontFamily: 'Poppins', color: Colors.grey, fontSize: 13),
    ),
  );
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      'Error: $message',
      textAlign: TextAlign.center,
      style: const TextStyle(
        color: Colors.red,
        fontFamily: 'Poppins',
        fontSize: 13,
      ),
    ),
  );
}
