import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

// ─────────────────────────────────────────────
// Enums
// ─────────────────────────────────────────────

enum UserRole { owner, superEmployee, employee }

enum OrderStatus { placed, confirmed, outForDelivery, completed, rejected }

extension OrderStatusX on OrderStatus {
  String get label {
    switch (this) {
      case OrderStatus.placed:
        return 'Placed';
      case OrderStatus.confirmed:
        return 'Confirmed';
      case OrderStatus.outForDelivery:
        return 'Out for Delivery';
      case OrderStatus.completed:
        return 'Completed';
      case OrderStatus.rejected:
        return 'Rejected';
    }
  }

  String get dbValue {
    switch (this) {
      case OrderStatus.placed:
        return 'placed';
      case OrderStatus.confirmed:
        return 'confirmed';
      case OrderStatus.outForDelivery:
        return 'out for delivery';
      case OrderStatus.completed:
        return 'completed';
      case OrderStatus.rejected:
        return 'rejected';
    }
  }

  Color get badgeBg {
    switch (this) {
      case OrderStatus.outForDelivery:
        return const Color(0xFFEAF4FF);
      case OrderStatus.completed:
        return const Color(0xFFEAF7EE);
      case OrderStatus.rejected:
        return const Color(0xFFFFEAEA);
      default:
        return const Color(0xFFFFF0E0);
    }
  }

  Color get badgeText {
    switch (this) {
      case OrderStatus.outForDelivery:
        return const Color(0xFF1355A0);
      case OrderStatus.completed:
        return const Color(0xFF1E6B35);
      case OrderStatus.rejected:
        return const Color(0xFFC40000);
      default:
        return const Color(0xFFC45200);
    }
  }

  static OrderStatus fromDb(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'confirmed':
        return OrderStatus.confirmed;
      case 'out for delivery':
        return OrderStatus.outForDelivery;
      case 'completed':
      case 'done':
        return OrderStatus.completed;
      case 'rejected':
        return OrderStatus.rejected;
      case 'placed':
      default:
        return OrderStatus.placed;
    }
  }
}

// ─────────────────────────────────────────────
// OrderItem
// ─────────────────────────────────────────────

class OrderItem {
  final String name;
  final double price;
  final int quantity;
  final double total;

  const OrderItem({
    required this.name,
    required this.price,
    required this.quantity,
    required this.total,
  });
}

// ─────────────────────────────────────────────
// EmployeeRecord — used for round-robin picking
// ─────────────────────────────────────────────

class EmployeeRecord {
  final String authUid;
  final String key;
  final String ownerUid;
  final String name;
  final String phone;
  final String fcmToken; // to notify employee on assignment
  final bool isAvailable;
  final int lastAssignedAt;

  const EmployeeRecord({
    required this.authUid,
    required this.key,
    required this.ownerUid,
    required this.name,
    required this.phone,
    required this.fcmToken,
    required this.isAvailable,
    required this.lastAssignedAt,
  });

  factory EmployeeRecord.fromMap(
    String key,
    String ownerUid,
    Map<dynamic, dynamic> map,
  ) {
    final uid = (map['authUid'] ?? key).toString();
    return EmployeeRecord(
      authUid: uid.isNotEmpty ? uid : key,
      key: key,
      ownerUid: ownerUid,
      name: (map['name'] ?? '').toString(),
      phone: (map['phone'] ?? '').toString(),
      fcmToken: (map['fcmToken'] ?? '').toString(),
      isAvailable: map['isAvailable'] != false,
      lastAssignedAt:
          int.tryParse(map['lastAssignedAt']?.toString() ?? '0') ?? 0,
    );
  }
}

// ─────────────────────────────────────────────
// OrderModel — matches Firebase exactly
// ─────────────────────────────────────────────

class OrderModel {
  final String id;
  final String username; // customer name from Firebase
  final String customerName; // alias — same as username
  final String location; // delivery address string
  final String phone; // customer phone
  final String fcmToken; // customer FCM token — for notifications
  final double latitude; // for map
  final double longitude; // for map
  final int itemCount;
  final String itemsSummary;
  final List<OrderItem> items;
  final double grandTotal;
  final double subtotal;
  final double delivery;
  final OrderStatus status;
  final bool confirmed;
  final bool delivered;
  final bool outForDelivery;
  final String timestamp;
  final String timeAgo;
  final String? assignedTo; // employee authUid
  final String? assignedAgentName;
  final String? assignedAgentPhone;
  final String? assignedAt;
  final bool isPaid; // ✅ NEW — owner manually marks payment received

  const OrderModel({
    required this.id,
    required this.username,
    required this.customerName,
    required this.location,
    required this.phone,
    required this.fcmToken,
    required this.latitude,
    required this.longitude,
    required this.itemCount,
    required this.itemsSummary,
    required this.items,
    required this.grandTotal,
    required this.subtotal,
    required this.delivery,
    required this.status,
    required this.confirmed,
    required this.delivered,
    required this.outForDelivery,
    required this.timestamp,
    required this.timeAgo,
    this.assignedTo,
    this.assignedAgentName,
    this.assignedAgentPhone,
    this.assignedAt,
    this.isPaid = false,
  });

  bool get isAssigned => assignedTo != null && assignedTo!.isNotEmpty;

  factory OrderModel.fromMap(String key, Map<dynamic, dynamic> map) {
    // ── Parse items (stored as list with integer keys) ──
    int count = 0;
    String summary = '';
    List<OrderItem> parsedItems = [];
    try {
      if (map['items'] != null) {
        List<dynamic> rawList = [];
        if (map['items'] is List) {
          rawList = List<dynamic>.from(map['items'] as List);
        } else if (map['items'] is Map) {
          final m = Map<dynamic, dynamic>.from(map['items'] as Map);
          // Sort by key (0,1,2...) to preserve order
          final sorted = m.entries.toList()
            ..sort(
              (a, b) =>
                  int.tryParse(
                    a.key.toString(),
                  )?.compareTo(int.tryParse(b.key.toString()) ?? 0) ??
                  0,
            );
          rawList = sorted.map((e) => e.value).toList();
        }

        for (final item in rawList) {
          if (item == null) continue;
          if (item is Map) {
            final m = Map<dynamic, dynamic>.from(item);
            final name = (m['name'] ?? '').toString();
            final price = _toDouble(m['price']);
            final qty = int.tryParse(m['quantity']?.toString() ?? '1') ?? 1;
            final total = _toDouble(m['total']);
            if (name.isNotEmpty) {
              parsedItems.add(
                OrderItem(
                  name: name,
                  price: price,
                  quantity: qty,
                  total: total,
                ),
              );
            }
          }
        }
        count = parsedItems.length;
        summary = parsedItems
            .map((i) => i.quantity == 1 ? i.name : '${i.name} ×${i.quantity}')
            .join(', ');
      }
    } catch (e) {
      debugPrint('OrderModel.fromMap items error: $e');
    }

    // ── Timestamp → time ago ──
    String timeAgo = '';
    final rawTs = (map['timestamp'] ?? '').toString();
    try {
      final dt = DateTime.tryParse(rawTs);
      if (dt != null) {
        final diff = DateTime.now().difference(dt);
        if (diff.inMinutes < 1) {
          timeAgo = 'Just now';
        } else if (diff.inMinutes < 60)
          timeAgo = '${diff.inMinutes} min ago';
        else if (diff.inHours < 24)
          timeAgo = '${diff.inHours} hr ago';
        else
          timeAgo = '${diff.inDays}d ago';
      }
    } catch (_) {}

    // ── Derive status from boolean fields + status string ──
    OrderStatus status;
    final rawStatus = (map['status'] ?? '').toString().trim().toLowerCase();

    if (map['delivered'] == true || rawStatus == 'completed' || rawStatus == 'delivered') {
      status = OrderStatus.completed;
    } else if (map['outfordelivery'] == true || rawStatus == 'out for delivery' || rawStatus == 'outfordelivery') {
      status = OrderStatus.outForDelivery;
    } else if (map['confirmed'] == true || rawStatus == 'confirmed') {
      status = OrderStatus.confirmed;
    } else {
      status = OrderStatusX.fromDb(rawStatus);
    }

    final username = (map['username'] ?? map['customerName'] ?? '').toString();

    return OrderModel(
      id: key,
      username: username,
      customerName: username,
      location: (map['location'] ?? map['deliveryAddress'] ?? '').toString(),
      phone: (map['phone'] ?? '').toString(),
      fcmToken: (map['fcm_token'] ?? map['fcmToken'] ?? '').toString(),
      latitude: _toDouble(map['latitude']),
      longitude: _toDouble(map['longitude']),
      itemCount: count,
      itemsSummary: summary,
      items: parsedItems,
      grandTotal: _toDouble(map['grand_total']),
      subtotal: _toDouble(map['subtotal']),
      delivery: _toDouble(map['delivery']),
      status: status,
      confirmed: map['confirmed'] == true,
      delivered: map['delivered'] == true,
      outForDelivery: map['outfordelivery'] == true,
      timestamp: rawTs,
      timeAgo: timeAgo,
      assignedTo: (map['assignedAgentId'] ?? map['assignedTo'])?.toString(),
      assignedAgentName: map['assignedAgentName']?.toString(),
      assignedAgentPhone: map['assignedAgentPhone']?.toString(),
      assignedAt: map['assignedAt']?.toString(),
      isPaid: map['isPaid'] == true,
    );
  }

  OrderModel copyWith({
    OrderStatus? status,
    String? assignedTo,
    String? assignedAgentName,
    String? assignedAgentPhone,
    bool? isPaid,
  }) {
    return OrderModel(
      id: id,
      username: username,
      customerName: customerName,
      location: location,
      phone: phone,
      fcmToken: fcmToken,
      latitude: latitude,
      longitude: longitude,
      itemCount: itemCount,
      itemsSummary: itemsSummary,
      items: items,
      grandTotal: grandTotal,
      subtotal: subtotal,
      delivery: delivery,
      status: status ?? this.status,
      confirmed: confirmed,
      delivered: delivered,
      outForDelivery: outForDelivery,
      timestamp: timestamp,
      timeAgo: timeAgo,
      assignedTo: assignedTo ?? this.assignedTo,
      assignedAgentName: assignedAgentName ?? this.assignedAgentName,
      assignedAgentPhone: assignedAgentPhone ?? this.assignedAgentPhone,
      assignedAt: assignedAt,
      isPaid: isPaid ?? this.isPaid,
    );
  }

  static double _toDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }
}

// ─────────────────────────────────────────────
// OrderService
// ─────────────────────────────────────────────

class OrderService {
  static final _ordersRef = FirebaseDatabase.instance.ref('orders');

  static Stream<List<OrderModel>> allOrdersStream({String? ownerId}) {
    final ownerUid = ownerId ?? FirebaseAuth.instance.currentUser?.uid;
    final controller = StreamController<List<OrderModel>>();

    Map<dynamic, dynamic> latestOrders = const {};
    Map<dynamic, dynamic> latestEmployees = const {};

    void emit() {
      try {
        if (latestOrders.isEmpty) {
          if (!controller.isClosed) controller.add([]);
          return;
        }

        final list = <OrderModel>[];
        latestOrders.forEach((key, value) {
          if (value is Map) {
            final orderMap = Map<dynamic, dynamic>.from(value);
            var model = OrderModel.fromMap(key.toString(), orderMap);

            // If assignedTo is set but assignedAgentName/Phone is missing, resolve from employees node!
            if (model.isAssigned &&
                (model.assignedAgentName == null ||
                    model.assignedAgentName!.isEmpty)) {
              final empData = _findEmployeeData(latestEmployees, model.assignedTo!);
              if (empData != null) {
                model = model.copyWith(
                  assignedAgentName: (empData['name'] ?? '').toString(),
                  assignedAgentPhone: (empData['phone'] ?? '').toString(),
                );
              }
            }
            list.add(model);
          }
        });

        list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
        if (!controller.isClosed) controller.add(list);
      } catch (e) {
        debugPrint('allOrdersStream emit error: $e');
        if (!controller.isClosed) controller.add([]);
      }
    }

    final orderSub = _ordersRef.onValue.listen((event) {
      final snap = event.snapshot;
      latestOrders = (snap.exists && snap.value != null)
          ? Map<dynamic, dynamic>.from(snap.value as Map)
          : const {};
      emit();
    });

    StreamSubscription? empSub;
    if (ownerUid != null) {
      empSub = FirebaseDatabase.instance
          .ref('owners/$ownerUid/employees')
          .onValue
          .listen((event) {
        final snap = event.snapshot;
        latestEmployees = (snap.exists && snap.value != null)
            ? Map<dynamic, dynamic>.from(snap.value as Map)
            : const {};
        emit();
      });
    }

    controller.onCancel = () async {
      await orderSub.cancel();
      await empSub?.cancel();
    };

    return controller.stream;
  }

  static Map<dynamic, dynamic>? _findEmployeeData(
      Map<dynamic, dynamic> employees, String empId) {
    if (employees.isEmpty) return null;
    if (employees.containsKey(empId) && employees[empId] is Map) {
      return Map<dynamic, dynamic>.from(employees[empId] as Map);
    }
    for (final entry in employees.entries) {
      if (entry.value is Map) {
        final m = Map<dynamic, dynamic>.from(entry.value as Map);
        if (m['authUid'] == empId || entry.key.toString() == empId) {
          return m;
        }
      }
    }
    return null;
  }

  static double _toDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  static Future<({double latitude, double longitude})?> resolveCustomerCoords(
    String orderId,
  ) async {
    try {
      final snap = await _ordersRef.child(orderId).get();
      if (!snap.exists || snap.value == null) return null;

      final map = Map<dynamic, dynamic>.from(snap.value as Map);
      final lat = _toDouble(map['latitude']);
      final lng = _toDouble(map['longitude']);

      if (lat == 0.0 && lng == 0.0) return null;
      return (latitude: lat, longitude: lng);
    } catch (e) {
      debugPrint('OrderService.resolveCustomerCoords error: $e');
      return null;
    }
  }

  static Stream<List<OrderModel>> employeeOrdersStream(String authUid) {
    return _ordersRef.orderByChild('assignedTo').equalTo(authUid).onValue.map((
      event,
    ) {
      try {
        final snap = event.snapshot;
        if (!snap.exists || snap.value == null) return [];
        final raw = Map<dynamic, dynamic>.from(snap.value as Map);
        final list =
            raw.entries
                .map(
                  (e) => OrderModel.fromMap(
                    e.key.toString(),
                    Map<dynamic, dynamic>.from(e.value as Map),
                  ),
                )
                .toList()
              ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
        return list;
      } catch (e, s) {
        debugPrint('OrderService.employeeOrdersStream error: $e\n$s');
        return [];
      }
    });
  }

  /// Update status + sync the boolean fields Firebase uses
  static Future<void> updateStatus(
    String orderId,
    OrderStatus newStatus,
  ) async {
    try {
      final updates = <String, dynamic>{'status': newStatus.dbValue};

      // Keep Firebase boolean fields in sync
      switch (newStatus) {
        case OrderStatus.confirmed:
          updates['confirmed'] = true;
          updates['outfordelivery'] = false;
          updates['delivered'] = false;
          break;
        case OrderStatus.outForDelivery:
          updates['outfordelivery'] = true;
          updates['delivered'] = false;
          break;
        case OrderStatus.completed:
          updates['delivered'] = true;
          updates['outfordelivery'] = true;
          break;
        case OrderStatus.rejected:
          updates['confirmed'] = false;
          updates['outfordelivery'] = false;
          updates['delivered'] = false;
          break;
        default:
          break;
      }

      await _ordersRef.child(orderId).update(updates);
    } catch (e) {
      debugPrint('OrderService.updateStatus error: $e');
      rethrow;
    }
  }

  static List<OrderModel> filter(List<OrderModel> all, String label) {
    if (label == 'All') return all;
    final target = OrderStatusX.fromDb(label.toLowerCase());
    return all.where((o) => o.status == target).toList();
  }

  // ✅ NEW — owner manually marks payment as received
  static Future<void> updatePaid(String orderId, bool isPaid) async {
    try {
      await _ordersRef.child(orderId).update({'isPaid': isPaid});
    } catch (e) {
      debugPrint('OrderService.updatePaid error: $e');
      rethrow;
    }
  }

  /// Deducts ordered quantities from stock when order is confirmed.
  static Future<void> deductStock(List<OrderItem> items) async {
    try {
      final itemsRef = FirebaseDatabase.instance.ref('items');
      final snap = await itemsRef.get();
      if (!snap.exists || snap.value == null) return;

      final itemsMap = Map<dynamic, dynamic>.from(snap.value as Map);

      for (final orderedItem in items) {
        for (final entry in itemsMap.entries) {
          final productData = Map<dynamic, dynamic>.from(entry.value as Map);
          final productName = (productData['name'] ?? '').toString();

          if (productName.toLowerCase().trim() ==
              orderedItem.name.toLowerCase().trim()) {
            final currentStock =
                int.tryParse(productData['stock']?.toString() ?? '0') ?? 0;
            final newStock = (currentStock - orderedItem.quantity).clamp(
              0,
              999999,
            );

            await itemsRef.child(entry.key.toString()).update({
              'stock': newStock,
            });

            debugPrint(
              'Stock deducted: $productName | $currentStock → $newStock',
            );
            break; // found the product, move to next ordered item
          }
        }
      }
    } catch (e) {
      debugPrint('OrderService.deductStock error: $e');
      rethrow;
    }
  }
}

// ─────────────────────────────────────────────
// AssignmentService — round-robin, atomic
// ─────────────────────────────────────────────

class AssignmentService {
  static final _ordersRef = FirebaseDatabase.instance.ref('orders');
  static final _ownersRef = FirebaseDatabase.instance.ref('owners');
  static final Set<String> _processing = {};

  static Stream<void> watchAndAssign() {
    return _ordersRef.onChildAdded.asyncMap((event) async {
      try {
        final snap = event.snapshot;
        if (!snap.exists || snap.value == null) return;
        final orderId = snap.key!;
        final map = Map<dynamic, dynamic>.from(snap.value as Map);
        if (map['assignedTo'] != null) return;
        if (_processing.contains(orderId)) return;
        _processing.add(orderId);
        await _assign(orderId, map);
        _processing.remove(orderId);
      } catch (e) {
        debugPrint('AssignmentService.watchAndAssign error: $e');
      }
    });
  }

  static Future<void> assignPending() async {
    try {
      final snap = await _ordersRef.get();
      if (!snap.exists || snap.value == null) return;
      final raw = Map<dynamic, dynamic>.from(snap.value as Map);
      for (final entry in raw.entries) {
        final orderId = entry.key.toString();
        final map = Map<dynamic, dynamic>.from(entry.value as Map);
        if (map['assignedTo'] == null && !_processing.contains(orderId)) {
          _processing.add(orderId);
          await _assign(orderId, map);
          _processing.remove(orderId);
        }
      }
    } catch (e) {
      debugPrint('AssignmentService.assignPending error: $e');
    }
  }

  static Future<void> _assign(
    String orderId,
    Map<dynamic, dynamic> orderMap,
  ) async {
    try {
      final employee = await _pickEmployee();
      if (employee == null) {
        debugPrint('AssignmentService: no available employees for $orderId');
        return;
      }

      // Atomic transaction — only one device wins
      final result = await _ordersRef.child(orderId).runTransaction((current) {
        if (current == null) return Transaction.abort();
        final order = Map<dynamic, dynamic>.from(current as Map);
        if (order['assignedTo'] != null && order['assignedTo'].toString().isNotEmpty) {
          return Transaction.abort();
        }
        final agentId = employee.authUid.isNotEmpty ? employee.authUid : employee.key;
        order['assignedTo'] = agentId;
        order['assignedAgentId'] = agentId;
        order['assignedAgentName'] = employee.name;
        order['assignedAgentPhone'] = employee.phone;
        order['status'] = 'out for delivery';
        order['outfordelivery'] = true;
        order['assignedAt'] = DateTime.now().toIso8601String();
        return Transaction.success(order);
      });

      if (result.committed) {
        debugPrint('AssignmentService: $orderId → ${employee.name}');

        // Mark employee unavailable
        await _ownersRef
            .child('${employee.ownerUid}/employees/${employee.key}')
            .update({
              'isAvailable': false,
              'currentOrderId': orderId,
              'lastAssignedAt': ServerValue.timestamp,
            });

        // Notify employee via FCM
        if (employee.fcmToken.isNotEmpty) {
          final location = (orderMap['location'] ?? '').toString();
          final amount = OrderModel._toDouble(orderMap['grand_total']);
          await _notifyEmployee(
            token: employee.fcmToken,
            orderId: orderId,
            location: location,
            amount: amount,
          );
        }
      }
    } catch (e) {
      debugPrint('AssignmentService._assign error: $e');
    }
  }

  static Future<EmployeeRecord?> _pickEmployee() async {
    try {
      final snap = await _ownersRef.get();
      if (!snap.exists || snap.value == null) return null;

      final owners = Map<dynamic, dynamic>.from(snap.value as Map);
      final available = <EmployeeRecord>[];

      for (final ownerEntry in owners.entries) {
        final ownerUid = ownerEntry.key.toString();
        final ownerData = ownerEntry.value;
        if (ownerData['employees'] == null) continue;

        final employees = Map<dynamic, dynamic>.from(
          ownerData['employees'] as Map,
        );
        for (final empEntry in employees.entries) {
          final emp = EmployeeRecord.fromMap(
            empEntry.key.toString(),
            ownerUid,
            Map<dynamic, dynamic>.from(empEntry.value as Map),
          );
          if (emp.authUid.isNotEmpty && emp.isAvailable) {
            available.add(emp);
          }
        }
      }

      if (available.isEmpty) return null;
      available.sort((a, b) => a.lastAssignedAt.compareTo(b.lastAssignedAt));
      return available.first;
    } catch (e) {
      debugPrint('AssignmentService._pickEmployee error: $e');
      return null;
    }
  }

  static Future<void> _notifyEmployee({
    required String token,
    required String orderId,
    required String location,
    required double amount,
  }) async {
    // Import is handled in NotificationService
    // Called via NotificationService.notifyEmployeeOrderAssigned
    debugPrint('AssignmentService: notify employee token=$token');
  }

  static Future<void> freeEmployee({
    required String ownerUid,
    required String employeeKey,
  }) async {
    try {
      await _ownersRef.child('$ownerUid/employees/$employeeKey').update({
        'isAvailable': true,
        'currentOrderId': null,
      });
    } catch (e) {
      debugPrint('AssignmentService.freeEmployee error: $e');
    }
  }
}
