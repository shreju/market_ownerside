import 'package:flutter/material.dart';
import 'package:ownerside/pages/features/Order_page/delivery/DeliveryMapPage.dart';
import 'package:ownerside/pages/features/Order_page/order_backend/orders_backend.dart';
import 'package:ownerside/pages/features/Order_page/delivery/delivery_agent_model.dart';
import 'package:ownerside/pages/providers/theme_provider.dart';
import 'package:ownerside/pages/themes/design_tokens.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

// ─────────────────────────────────────────────
// DeliveryAssignmentPage
// ─────────────────────────────────────────────

class DeliveryAssignmentPage extends StatefulWidget {
  const DeliveryAssignmentPage({super.key});

  @override
  State<DeliveryAssignmentPage> createState() => _DeliveryAssignmentPageState();
}

class _DeliveryAssignmentPageState extends State<DeliveryAssignmentPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.select<ThemeProvider, bool>((t) => t.isDarkMode);

    return Scaffold(
      backgroundColor: isDark
          ? const Color(0xFF121212)
          : const Color(0xFFFFF5EE),
      appBar: _buildAppBar(isDark),
      body: Column(
        children: [
          _buildTabBar(isDark),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _AssignOrdersTab(isDark: isDark),
                _EmployeesTab(isDark: isDark),
              ],
            ),
          ),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(bool isDark) {
    final textColor = isDark ? Colors.white : Colors.black;
    return AppBar(
      backgroundColor: isDark ? const Color(0xFF1A1A1A) : Colors.white,
      foregroundColor: textColor,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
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
              Icons.delivery_dining_rounded,
              color: Colors.white,
              size: 15,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'Deliveries',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              fontFamily: 'Poppins',
              color: textColor,
            ),
          ),
        ],
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(
          height: 1,
          color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
        ),
      ),
    );
  }

  Widget _buildTabBar(bool isDark) {
    return Container(
      color: isDark ? const Color(0xFF1A1A1A) : Colors.white,
      child: TabBar(
        controller: _tabs,
        labelColor: kPrimary,
        unselectedLabelColor: Colors.grey,
        indicatorColor: kPrimary,
        indicatorWeight: 2.5,
        labelStyle: const TextStyle(
          fontFamily: 'Poppins',
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
        tabs: const [
          Tab(text: 'Assign Orders'),
          Tab(text: 'Employees'),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Tab 1 — Assign Orders
// ─────────────────────────────────────────────

class _AssignOrdersTab extends StatelessWidget {
  const _AssignOrdersTab({required this.isDark});
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<OrderModel>>(
      stream: OrderService.allOrdersStream(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final all = snap.data ?? [];

        final pending = all.where((o) {
          final isPendingStatus =
              o.status == OrderStatus.confirmed || o.status == OrderStatus.placed;
          final isUnassigned = o.assignedTo == null || o.assignedTo!.isEmpty;
          return isPendingStatus && isUnassigned;
        }).toList();

        final active = all.where((o) {
          final isOutForDelivery = o.status == OrderStatus.outForDelivery;
          final isAssigned = o.assignedTo != null && o.assignedTo!.isNotEmpty;
          return isOutForDelivery || isAssigned;
        }).toList();

        if (pending.isEmpty && active.isEmpty) {
          return _EmptyState(
            icon: Icons.check_circle_outline_rounded,
            message: 'All caught up!\nNo orders need assignment right now.',
            isDark: isDark,
          );
        }

        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            if (pending.isNotEmpty) ...[
              _SectionHeader(
                label: 'NEEDS AGENT',
                count: pending.length,
                color: const Color(0xFFC45200),
                isDark: isDark,
              ),
              ...pending.map(
                (o) => _PendingOrderCard(order: o, isDark: isDark),
              ),
              const SizedBox(height: 12),
            ],
            if (active.isNotEmpty) ...[
              _SectionHeader(
                label: 'OUT FOR DELIVERY',
                count: active.length,
                color: const Color(0xFF1355A0),
                isDark: isDark,
              ),
              ...active.map(
                (o) => _ActiveDeliveryCard(order: o, isDark: isDark),
              ),
            ],
          ],
        );
      },
    );
  }
}

// ─────────────────────────────────────────────
// _PendingOrderCard
// ─────────────────────────────────────────────

class _PendingOrderCard extends StatelessWidget {
  const _PendingOrderCard({required this.order, required this.isDark});
  final OrderModel order;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? Colors.grey.shade800 : Colors.grey.shade100,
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
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF0E0),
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
                      '#${_shortId(order.id)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Poppins',
                        fontSize: 13,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                    Text(
                      order.timeAgo,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                _UrgencyBadge(timeAgo: order.timeAgo),
              ],
            ),
            const SizedBox(height: 10),
            _InfoRow(
              icon: Icons.person_outline_rounded,
              text: order.customerName,
              isDark: isDark,
            ),
            const SizedBox(height: 4),
            _InfoRow(
              icon: Icons.location_on_outlined,

              text: order.location,
              isDark: isDark,
              overflow: true,
            ),
            const SizedBox(height: 4),
            _InfoRow(
              icon: Icons.shopping_bag_outlined,
              text:
                  '${order.itemCount} item${order.itemCount == 1 ? '' : 's'} · ${order.itemsSummary}',
              isDark: isDark,
              overflow: true,
            ),
            const SizedBox(height: 10),
            Divider(
              height: 1,
              color: isDark ? Colors.grey.shade800 : const Color(0xFFF0F0F0),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  '₹ ${order.grandTotal.toStringAsFixed(0)}',
                  style: const TextStyle(
                    color: kPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    fontFamily: 'Poppins',
                  ),
                ),
                const Spacer(),
                ElevatedButton.icon(
                  onPressed: () => _showAssignSheet(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kPrimary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.delivery_dining_rounded, size: 16),
                  label: const Text(
                    'Assign',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showAssignSheet(BuildContext context) async {
    final picked = await showModalBottomSheet<DeliveryAgentModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AgentPickerSheet(order: order, isDark: isDark),
    );

    if (picked == null || !context.mounted) return;

    try {
      await DeliveryAgentService.assignAgent(
        agentId: picked.id,
        agentName: picked.name,
        agentPhone: picked.phone,
        orderId: order.id,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✓ Assigned to ${picked.name}'),
            backgroundColor: const Color(0xFF1E6B35),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }
}

// ─────────────────────────────────────────────
// _ActiveDeliveryCard
// ─────────────────────────────────────────────

class _ActiveDeliveryCard extends StatelessWidget {
  const _ActiveDeliveryCard({required this.order, required this.isDark});
  final OrderModel order;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF1355A0).withOpacity(0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF4FF),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.delivery_dining_rounded,
                    size: 16,
                    color: Color(0xFF1355A0),
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '#${_shortId(order.id)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Poppins',
                        fontSize: 13,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                    Text(
                      order.customerName,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        color: Colors.grey,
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
                    color: const Color(0xFFEAF4FF),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'En Route',
                    style: TextStyle(
                      color: Color(0xFF1355A0),
                      fontFamily: 'Poppins',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (order.assignedTo != null && order.assignedTo!.isNotEmpty)
              _AgentChip(
                name: 'Agent: ${order.assignedAgentName != null && order.assignedAgentName!.isNotEmpty ? order.assignedAgentName! : 'Assigned'}',
                phone: order.assignedAgentPhone ?? '',
                isDark: isDark,
              ),
            const SizedBox(height: 8),
            _InfoRow(
              icon: Icons.location_on_outlined,
              text: order.location,
              isDark: isDark,
              overflow: true,
            ),
            const SizedBox(height: 10),
            Divider(
              height: 1,
              color: isDark ? Colors.grey.shade800 : const Color(0xFFF0F0F0),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DeliveryMapPage(
                        deliveryAddress: order.location,
                        customerName: order.customerName,
                        orderId: order.id,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.map_outlined, size: 14),
                  label: const Text(
                    'Track',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: kPrimary,
                    side: const BorderSide(color: kPrimary),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () => _confirmReassign(context),
                  icon: const Icon(Icons.swap_horiz_rounded, size: 14),
                  label: const Text(
                    'Reassign',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.grey,
                    side: BorderSide(color: Colors.grey.shade300),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const Spacer(),
                ElevatedButton.icon(
                  onPressed: () => _confirmComplete(context),
                  icon: const Icon(Icons.check_rounded, size: 14),
                  label: const Text(
                    'Done',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E6B35),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    elevation: 0,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmComplete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Mark as Delivered?',
          style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Complete order #${_shortId(order.id)} and free the employee.',
          style: const TextStyle(fontFamily: 'Poppins', fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'Cancel',
              style: TextStyle(fontFamily: 'Poppins', color: Colors.grey),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1E6B35),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              elevation: 0,
            ),
            child: const Text(
              'Confirm',
              style: TextStyle(fontFamily: 'Poppins'),
            ),
          ),
        ],
      ),
    );
    if (ok == true && order.assignedTo != null) {
      try {
        await DeliveryAgentService.completeDelivery(
          agentId: order.assignedTo!, // ← was order.assignedAgentId!
          orderId: order.id,
        );
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✓ Delivery completed!'),
              backgroundColor: Color(0xFF1E6B35),
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error: $e')));
        }
      }
    }
  }

  Future<void> _confirmReassign(BuildContext context) async {
    if (order.assignedTo == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Reassign?',
          style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700),
        ),
        content: const Text(
          'Current employee will be freed.',
          style: TextStyle(fontFamily: 'Poppins', fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'Cancel',
              style: TextStyle(fontFamily: 'Poppins', color: Colors.grey),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: kPrimary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              elevation: 0,
            ),
            child: const Text(
              'Reassign',
              style: TextStyle(fontFamily: 'Poppins'),
            ),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await DeliveryAgentService.unassignAgent(
          agentId: order.assignedTo!,
          orderId: order.id,
        );
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error: $e')));
        }
      }
    }
  }
}

// ─────────────────────────────────────────────
// _AgentPickerSheet — used by the assignment page's "Assign" button
// ─────────────────────────────────────────────

class _AgentPickerSheet extends StatelessWidget {
  const _AgentPickerSheet({required this.order, required this.isDark});
  final OrderModel order;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF1A1A1A) : Colors.white;

    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 10, bottom: 6),
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: kPrimary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.delivery_dining_rounded,
                        size: 16,
                        color: kPrimary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pick an employee',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: isDark ? Colors.white : Colors.black,
                            ),
                          ),
                          Text(
                            'Order #${_shortId(order.id)} · ₹${order.grandTotal.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 11,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded, size: 20),
                      color: Colors.grey,
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: StreamBuilder<List<DeliveryAgentModel>>(
                  stream: DeliveryAgentService.agentsStream(),
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final agents = snap.data ?? [];

                    if (agents.isEmpty) {
                      return _EmptyState(
                        icon: Icons.person_search_rounded,
                        message: 'No employees yet.',
                        isDark: isDark,
                      );
                    }

                    final available = agents
                        .where((a) => a.status == AgentStatus.available)
                        .toList();
                    final others = agents
                        .where((a) => a.status != AgentStatus.available)
                        .toList();

                    if (available.isEmpty) {
                      return _EmptyState(
                        icon: Icons.hourglass_empty_rounded,
                        message: 'All employees are busy right now.',
                        isDark: isDark,
                      );
                    }

                    return ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                      children: [
                        _PickerSectionLabel(
                          label: 'AVAILABLE (${available.length})',
                          color: const Color(0xFF1E6B35),
                        ),
                        const SizedBox(height: 6),
                        ...available.map(
                          (a) => _AgentRow(
                            agent: a,
                            isDark: isDark,
                            enabled: true,
                            onTap: () => Navigator.pop(context, a),
                          ),
                        ),
                        if (others.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          _PickerSectionLabel(
                            label: 'UNAVAILABLE (${others.length})',
                            color: Colors.grey,
                          ),
                          const SizedBox(height: 6),
                          ...others.map(
                            (a) => _AgentRow(
                              agent: a,
                              isDark: isDark,
                              enabled: false,
                              onTap: null,
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PickerSectionLabel extends StatelessWidget {
  const _PickerSectionLabel({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
          color: color,
        ),
      ),
    );
  }
}

class _AgentRow extends StatelessWidget {
  const _AgentRow({
    required this.agent,
    required this.isDark,
    required this.enabled,
    required this.onTap,
  });

  final DeliveryAgentModel agent;
  final bool isDark;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cardColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final borderColor = isDark ? Colors.grey.shade800 : Colors.grey.shade200;

    return Opacity(
      opacity: enabled ? 1.0 : 0.55,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: kPrimary.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      agent.avatarInitials,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: kPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          agent.name,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Icon(
                              agent.vehicleIcon,
                              size: 12,
                              color: Colors.grey,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${agent.totalDeliveries} deliveries · ⭐ ${agent.rating.toStringAsFixed(1)}',
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 11,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                        if (agent.status == AgentStatus.busy &&
                            agent.currentOrderId != null &&
                            agent.currentOrderId!.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            'On Order #${_shortId(agent.currentOrderId!)}',
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFC45200),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: agent.status.bgColor,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          agent.status.icon,
                          size: 11,
                          color: agent.status.color,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          agent.status.label,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: agent.status.color,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Tab 2 — Employees panel
// ─────────────────────────────────────────────

class _EmployeesTab extends StatelessWidget {
  const _EmployeesTab({required this.isDark});
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<DeliveryAgentModel>>(
      stream: DeliveryAgentService.agentsStream(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final agents = snap.data ?? [];

        if (agents.isEmpty) {
          return _EmptyState(
            icon: Icons.person_search_rounded,
            message:
                'No employees found.\nAdd employees from the Employee section.',
            isDark: isDark,
          );
        }

        final available = agents
            .where((a) => a.status == AgentStatus.available)
            .toList();
        final busy = agents.where((a) => a.status == AgentStatus.busy).toList();
        final offline = agents
            .where((a) => a.status == AgentStatus.offline)
            .toList();

        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            _AgentStatBar(
              available: available.length,
              busy: busy.length,
              offline: offline.length,
              isDark: isDark,
            ),
            const SizedBox(height: 12),
            if (available.isNotEmpty) ...[
              _SectionHeader(
                label: 'FREE',
                count: available.length,
                color: const Color(0xFF1E6B35),
                isDark: isDark,
              ),
              ...available.map((a) => _EmployeeCard(agent: a, isDark: isDark)),
              const SizedBox(height: 12),
            ],
            if (busy.isNotEmpty) ...[
              _SectionHeader(
                label: 'ON DELIVERY',
                count: busy.length,
                color: const Color(0xFFC45200),
                isDark: isDark,
              ),
              ...busy.map((a) => _EmployeeCard(agent: a, isDark: isDark)),
              const SizedBox(height: 12),
            ],
            if (offline.isNotEmpty) ...[
              _SectionHeader(
                label: 'OFFLINE',
                count: offline.length,
                color: Colors.grey,
                isDark: isDark,
              ),
              ...offline.map((a) => _EmployeeCard(agent: a, isDark: isDark)),
            ],
          ],
        );
      },
    );
  }
}

class _EmployeeCard extends StatelessWidget {
  const _EmployeeCard({required this.agent, required this.isDark});
  final DeliveryAgentModel agent;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? Colors.grey.shade800 : Colors.grey.shade100,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: kPrimary.withOpacity(0.12),
              borderRadius: BorderRadius.circular(22),
            ),
            alignment: Alignment.center,
            child: Text(
              agent.avatarInitials,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: kPrimary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  agent.name,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(agent.vehicleIcon, size: 12, color: Colors.grey),
                    const SizedBox(width: 4),
                    Text(
                      '${agent.totalDeliveries} deliveries · ⭐ ${agent.rating.toStringAsFixed(1)}',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
                if (agent.status == AgentStatus.busy &&
                    agent.currentOrderId != null &&
                    agent.currentOrderId!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF0E0),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: const Color(0xFFC45200).withOpacity(0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.local_shipping_outlined,
                          size: 11,
                          color: Color(0xFFC45200),
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'Assigned to Order #${_shortId(agent.currentOrderId!)}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'Poppins',
                              color: Color(0xFFC45200),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (agent.phone.isNotEmpty)
            IconButton(
              onPressed: () async {
                final uri = Uri.parse('tel:${agent.phone}');
                if (await canLaunchUrl(uri)) await launchUrl(uri);
              },
              icon: const Icon(
                Icons.call_rounded,
                size: 18,
                color: Color(0xFF1E6B35),
              ),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: agent.status.bgColor,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(agent.status.icon, size: 11, color: agent.status.color),
                const SizedBox(width: 4),
                Text(
                  agent.status.label,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: agent.status.color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Shared bits
// ─────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.label,
    required this.count,
    required this.color,
    required this.isDark,
  });
  final String label;
  final int count;
  final Color color;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8, top: 4),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                color: color,
                fontSize: 10,
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.text,
    required this.isDark,
    this.overflow = false,
  });
  final IconData icon;
  final String text;
  final bool isDark;
  final bool overflow;

  @override
  Widget build(BuildContext context) {
    final textWidget = Text(
      text,
      style: const TextStyle(
        fontFamily: 'Poppins',
        fontSize: 12,
        color: Colors.grey,
      ),
      overflow: overflow ? TextOverflow.ellipsis : null,
    );
    return Row(
      children: [
        Icon(icon, size: 13, color: Colors.grey),
        const SizedBox(width: 5),
        overflow ? Flexible(child: textWidget) : textWidget,
      ],
    );
  }
}

class _AgentChip extends StatelessWidget {
  const _AgentChip({
    required this.name,
    required this.phone,
    required this.isDark,
  });
  final String name;
  final String phone;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2A2A2A) : const Color(0xFFF5F5F5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.delivery_dining_rounded, size: 14, color: kPrimary),
          const SizedBox(width: 6),
          Text(
            name,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          if (phone.isNotEmpty) ...[
            const SizedBox(width: 6),
            GestureDetector(
              onTap: () async {
                final uri = Uri.parse('tel:$phone');
                if (await canLaunchUrl(uri)) await launchUrl(uri);
              },
              child: const Icon(
                Icons.call_rounded,
                size: 14,
                color: Color(0xFF1E6B35),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _UrgencyBadge extends StatelessWidget {
  const _UrgencyBadge({required this.timeAgo});
  final String timeAgo;

  bool get _isUrgent {
    if (timeAgo.contains('Just')) return true;
    final match = RegExp(r'(\d+) min').firstMatch(timeAgo);
    if (match != null) return (int.tryParse(match.group(1) ?? '') ?? 99) <= 10;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (!_isUrgent) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFFFEAEA),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Text(
        '🔴 Urgent',
        style: TextStyle(
          color: Color(0xFFC40000),
          fontFamily: 'Poppins',
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _AgentStatBar extends StatelessWidget {
  const _AgentStatBar({
    required this.available,
    required this.busy,
    required this.offline,
    required this.isDark,
  });
  final int available, busy, offline;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _MiniStat(
          count: available,
          label: 'Free',
          color: const Color(0xFF1E6B35),
          isDark: isDark,
        ),
        const SizedBox(width: 8),
        _MiniStat(
          count: busy,
          label: 'Busy',
          color: const Color(0xFFC45200),
          isDark: isDark,
        ),
        const SizedBox(width: 8),
        _MiniStat(
          count: offline,
          label: 'Offline',
          color: Colors.grey,
          isDark: isDark,
        ),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.count,
    required this.label,
    required this.color,
    required this.isDark,
  });
  final int count;
  final String label;
  final Color color;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark ? Colors.grey.shade800 : Colors.grey.shade100,
          ),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 11,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.message,
    required this.isDark,
  });
  final IconData icon;
  final String message;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 48, color: Colors.grey.shade300),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Poppins',
              color: Colors.grey,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

String _shortId(String id) => id.length > 12 ? '${id.substring(0, 12)}…' : id;
