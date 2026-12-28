import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

// ─────────────────────────────────────────────
// Enums
// ─────────────────────────────────────────────

enum AgentStatus { available, busy, offline }

extension AgentStatusX on AgentStatus {
  String get label {
    switch (this) {
      case AgentStatus.available:
        return 'Available';
      case AgentStatus.busy:
        return 'On Delivery';
      case AgentStatus.offline:
        return 'Offline';
    }
  }

  String get dbValue {
    switch (this) {
      case AgentStatus.available:
        return 'available';
      case AgentStatus.busy:
        return 'busy';
      case AgentStatus.offline:
        return 'offline';
    }
  }

  Color get color {
    switch (this) {
      case AgentStatus.available:
        return const Color(0xFF1E6B35);
      case AgentStatus.busy:
        return const Color(0xFFC45200);
      case AgentStatus.offline:
        return Colors.grey;
    }
  }

  Color get bgColor {
    switch (this) {
      case AgentStatus.available:
        return const Color(0xFFEAF7EE);
      case AgentStatus.busy:
        return const Color(0xFFFFF0E0);
      case AgentStatus.offline:
        return const Color(0xFFF0F0F0);
    }
  }

  IconData get icon {
    switch (this) {
      case AgentStatus.available:
        return Icons.check_circle_rounded;
      case AgentStatus.busy:
        return Icons.delivery_dining_rounded;
      case AgentStatus.offline:
        return Icons.remove_circle_outline_rounded;
    }
  }

  static AgentStatus fromDb(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'busy':
        return AgentStatus.busy;
      case 'offline':
        return AgentStatus.offline;
      default:
        return AgentStatus.available;
    }
  }
}

// ─────────────────────────────────────────────
// DeliveryAgentModel
// Combined view of an employee + their delivery state.
// ─────────────────────────────────────────────

class DeliveryAgentModel {
  final String id; // shared key between employees/ and delivery_agents/

  // From owners/{ownerId}/employees/{id}
  final String name;
  final String phone;
  final String email;
  final String address;
  final String avatarInitials;

  // From delivery_agents/{id}  (defaults applied when missing)
  final AgentStatus status;
  final String? currentOrderId;
  final int totalDeliveries;
  final double rating;
  final String vehicleType; // 'bike', 'scooter', 'cycle'

  const DeliveryAgentModel({
    required this.id,
    required this.name,
    required this.phone,
    required this.email,
    required this.address,
    required this.avatarInitials,
    required this.status,
    this.currentOrderId,
    required this.totalDeliveries,
    required this.rating,
    required this.vehicleType,
  });

  /// Backward-compat alias.
  AgentStatus get deliveryStatus => status;

  /// Build from an employee record + (optional) delivery_agents record.
  /// If [agentMap] is null/empty, sensible defaults are used.
  factory DeliveryAgentModel.fromMaps({
    required String key,
    required Map<dynamic, dynamic> employeeMap,
    Map<dynamic, dynamic>? agentMap,
  }) {
    final name = (employeeMap['name'] ?? '').toString();
    final parts = name.trim().split(' ').where((p) => p.isNotEmpty).toList();
    final initials = parts.length >= 2
        ? '${parts.first[0]}${parts.last[0]}'.toUpperCase()
        : name.isNotEmpty
        ? name[0].toUpperCase()
        : '?';

    final agent = agentMap ?? const {};

    AgentStatus status;
    if (agent['status'] != null) {
      status = AgentStatusX.fromDb(agent['status'].toString());
    } else {
      final isAvail = employeeMap['isAvailable'] != false;
      status = isAvail ? AgentStatus.available : AgentStatus.busy;
    }

    final currentOrderId =
        (agent['currentOrderId'] ?? employeeMap['currentOrderId'])?.toString();

    return DeliveryAgentModel(
      id: key,
      name: name,
      phone: (employeeMap['phone'] ?? '').toString(),
      email: (employeeMap['email'] ?? '').toString(),
      address: (employeeMap['address'] ?? '').toString(),
      avatarInitials: initials,
      status: status,
      currentOrderId: currentOrderId,
      totalDeliveries: _toInt(agent['totalDeliveries'] ?? employeeMap['totalDeliveries']),
      rating: _toDouble(agent['rating'] ?? employeeMap['rating'] ?? 4.5),
      vehicleType: (agent['vehicleType'] ?? employeeMap['vehicleType'] ?? 'bike').toString(),
    );
  }

  static int _toInt(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString()) ?? 0;
  }

  static double _toDouble(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  DeliveryAgentModel copyWith({AgentStatus? status, String? currentOrderId}) {
    return DeliveryAgentModel(
      id: id,
      name: name,
      phone: phone,
      email: email,
      address: address,
      avatarInitials: avatarInitials,
      status: status ?? this.status,
      currentOrderId: currentOrderId ?? this.currentOrderId,
      totalDeliveries: totalDeliveries,
      rating: rating,
      vehicleType: vehicleType,
    );
  }

  IconData get vehicleIcon {
    switch (vehicleType) {
      case 'scooter':
        return Icons.electric_scooter_rounded;
      case 'cycle':
        return Icons.pedal_bike_rounded;
      default:
        return Icons.delivery_dining_rounded;
    }
  }
}

// ─────────────────────────────────────────────
// DeliveryAgentService
// Bridges owners/{ownerId}/employees/ and delivery_agents/.
// ─────────────────────────────────────────────

class DeliveryAgentService {
  /// Resolves the current owner's UID. Override via [ownerId] if you have
  /// a different source (e.g. provider). Returns null if not signed in.
  static String? get currentOwnerId => FirebaseAuth.instance.currentUser?.uid;

  static DatabaseReference _employeesRef(String ownerId) =>
      FirebaseDatabase.instance.ref('owners/$ownerId/employees');

  static final _agentsRef = FirebaseDatabase.instance.ref('delivery_agents');
  static final _ordersRef = FirebaseDatabase.instance.ref('orders');

  // ── Streams ──────────────────────────────────

  /// Live stream of all delivery agents for the given owner.
  /// Manually merges the employees node with the delivery_agents node.
  static Stream<List<DeliveryAgentModel>> agentsStream({String? ownerId}) {
    final ownerUid = ownerId ?? currentOwnerId;
    if (ownerUid == null) {
      return Stream.value(<DeliveryAgentModel>[]);
    }

    final controller = StreamController<List<DeliveryAgentModel>>();

    Map<dynamic, dynamic> latestEmployees = const {};
    Map<dynamic, dynamic> latestAgents = const {};

    void emit() {
      try {
        final list = <DeliveryAgentModel>[];
        latestEmployees.forEach((key, value) {
          if (value is Map) {
            final id = key.toString();
            final agentMap = latestAgents[id] is Map
                ? Map<dynamic, dynamic>.from(latestAgents[id] as Map)
                : null;
            list.add(
              DeliveryAgentModel.fromMaps(
                key: id,
                employeeMap: Map<dynamic, dynamic>.from(value),
                agentMap: agentMap,
              ),
            );
          }
        });
        list.sort((a, b) => a.name.compareTo(b.name));
        if (!controller.isClosed) controller.add(list);
      } catch (e) {
        debugPrint('agentsStream emit error: $e');
        if (!controller.isClosed) controller.add(<DeliveryAgentModel>[]);
      }
    }

    final empSub = _employeesRef(ownerUid).onValue.listen(
      (event) {
        final snap = event.snapshot;
        latestEmployees = (snap.exists && snap.value != null)
            ? Map<dynamic, dynamic>.from(snap.value as Map)
            : const {};
        emit();
      },
      onError: (e) {
        debugPrint('employees onValue error: $e');
      },
    );

    final agentSub = _agentsRef.onValue.listen(
      (event) {
        final snap = event.snapshot;
        latestAgents = (snap.exists && snap.value != null)
            ? Map<dynamic, dynamic>.from(snap.value as Map)
            : const {};
        emit();
      },
      onError: (e) {
        debugPrint('delivery_agents onValue error: $e');
      },
    );

    controller.onCancel = () async {
      await empSub.cancel();
      await agentSub.cancel();
    };

    return controller.stream;
  }

  /// One-shot fetch of all agents for the given owner.
  static Future<List<DeliveryAgentModel>> fetchAgentsOnce({
    String? ownerId,
  }) async {
    final ownerUid = ownerId ?? currentOwnerId;
    if (ownerUid == null) return [];

    try {
      final empSnap = await _employeesRef(ownerUid).get();
      Map<dynamic, dynamic> agents = const {};
      try {
        final agentSnap = await _agentsRef.get();
        if (agentSnap.exists && agentSnap.value != null) {
          agents = Map<dynamic, dynamic>.from(agentSnap.value as Map);
        }
      } catch (e) {
        debugPrint('fetchAgentsOnce optional delivery_agents get warning: $e');
      }

      final employees = (empSnap.exists && empSnap.value != null)
          ? Map<dynamic, dynamic>.from(empSnap.value as Map)
          : const {};

      final list = <DeliveryAgentModel>[];
      employees.forEach((key, value) {
        if (value is Map) {
          final id = key.toString();
          final agentMap = agents[id] is Map
              ? Map<dynamic, dynamic>.from(agents[id] as Map)
              : null;
          list.add(
            DeliveryAgentModel.fromMaps(
              key: id,
              employeeMap: Map<dynamic, dynamic>.from(value),
              agentMap: agentMap,
            ),
          );
        }
      });
      list.sort((a, b) => a.name.compareTo(b.name));
      return list;
    } catch (e) {
      debugPrint('fetchAgentsOnce error: $e');
      return [];
    }
  }

  // ── Mutations ────────────────────────────────

  /// Assign an agent to an order. Lazily creates the delivery_agents/{id}
  /// node if it doesn't exist yet.
  /// Assign an agent to an order. Lazily creates the delivery_agents/{id}
  /// node if it doesn't exist yet.
  static Future<void> assignAgent({
    required String agentId,
    required String agentName,
    required String orderId,
    String? agentPhone,
  }) async {
    try {
      final nowTs = DateTime.now().millisecondsSinceEpoch;
      final nowIso = DateTime.now().toIso8601String();

      // Update delivery_agents/{agentId}
      await _agentsRef.child(agentId).update({
        'status': AgentStatus.busy.dbValue,
        'currentOrderId': orderId,
        'lastAssignedAt': nowIso,
      });

      // Also sync owners/{ownerId}/employees/{agentId} if ownerId is available
      final ownerUid = currentOwnerId;
      if (ownerUid != null) {
        await _employeesRef(ownerUid).child(agentId).update({
          'isAvailable': false,
          'currentOrderId': orderId,
          'lastAssignedAt': nowTs,
        });
      }

      await _ordersRef.child(orderId).update({
        'assignedAgentId': agentId,
        'assignedTo': agentId,
        'assignedAgentName': agentName,
        'assignedAgentPhone': agentPhone ?? '',
        'status': 'out for delivery',
        'outfordelivery': true,
        'assignedAt': nowIso,
      });
    } catch (e) {
      debugPrint('assignAgent error: $e');
      rethrow;
    }
  }

  /// Automatically picks the next available agent and assigns them to [orderId]
  /// if no agent is currently assigned.
  static Future<DeliveryAgentModel?> autoAssignIfUnassigned(
    String orderId,
  ) async {
    try {
      final agents = await fetchAgentsOnce();
      final available =
          agents.where((a) => a.status == AgentStatus.available).toList();
      if (available.isEmpty) {
        debugPrint('autoAssignIfUnassigned: no available agents found');
        return null;
      }

      final picked = available.first;
      await assignAgent(
        agentId: picked.id,
        agentName: picked.name,
        orderId: orderId,
        agentPhone: picked.phone,
      );
      debugPrint(
        'autoAssignIfUnassigned: assigned order $orderId to agent ${picked.name}',
      );
      return picked;
    } catch (e) {
      debugPrint('autoAssignIfUnassigned error: $e');
      return null;
    }
  }

  /// Frees the agent. Used for reassign / reject / step-back.
  static Future<void> unassignAgent({
    required String agentId,
    required String orderId,
    String fallbackStatus = 'confirmed',
  }) async {
    try {
      await _agentsRef.child(agentId).update({
        'status': AgentStatus.available.dbValue,
        'currentOrderId': null,
      });

      final ownerUid = currentOwnerId;
      if (ownerUid != null) {
        await _employeesRef(ownerUid).child(agentId).update({
          'isAvailable': true,
          'currentOrderId': null,
        });
      }

      await _ordersRef.child(orderId).update({
        'assignedAgentId': null,
        'assignedTo': null,
        'assignedAgentName': null,
        'assignedAgentPhone': null,
        'status': fallbackStatus,
        'outfordelivery': false,
      });
    } catch (e) {
      debugPrint('unassignAgent error: $e');
      rethrow;
    }
  }

  /// Mark delivery completed: frees agent, bumps totalDeliveries.
  static Future<void> completeDelivery({
    required String agentId,
    required String orderId,
  }) async {
    try {
      final snap = await _agentsRef.child(agentId).get();
      int current = 0;
      if (snap.exists && snap.value != null) {
        final m = Map<dynamic, dynamic>.from(snap.value as Map);
        current = DeliveryAgentModel._toInt(m['totalDeliveries']);
      }

      await _agentsRef.child(agentId).update({
        'status': AgentStatus.available.dbValue,
        'currentOrderId': null,
        'totalDeliveries': current + 1,
      });

      final ownerUid = currentOwnerId;
      if (ownerUid != null) {
        await _employeesRef(ownerUid).child(agentId).update({
          'isAvailable': true,
          'currentOrderId': null,
        });
      }

      await _ordersRef.child(orderId).update({
        'status': 'completed',
        'delivered': true,
        'outfordelivery': false,
        'completedAt': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      debugPrint('completeDelivery error: $e');
      rethrow;
    }
  }

  /// Manually toggle an agent's availability (e.g. from the Employees tab).
  /// Cannot set to "available" if the agent currently has an order.
  static Future<void> setAvailability({
    required String agentId,
    required AgentStatus status,
  }) async {
    try {
      await _agentsRef.child(agentId).update({'status': status.dbValue});
    } catch (e) {
      debugPrint('setAvailability error: $e');
      rethrow;
    }
  }
}
