import 'dart:async';
import 'package:firebase_database/firebase_database.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

// ─────────────────────────────────────────────
// Model — PendingOrderModel
// ─────────────────────────────────────────────

class PendingOrderModel {
  final String orderId;
  final String username;
  final String grandTotal;
  final String itemCount;
  final String timestamp;

  const PendingOrderModel({
    required this.orderId,
    required this.username,
    required this.grandTotal,
    required this.itemCount,
    required this.timestamp,
  });
}

// ─────────────────────────────────────────────
// Model — UserLocationModel
// ─────────────────────────────────────────────

class UserLocationModel {
  final String address;
  final String buildingName;
  final String city;
  final String flatNo;
  final String floorNo;
  final String landmark;
  final double latitude;
  final double longitude;
  final String pincode;

  UserLocationModel({
    required this.address,
    required this.buildingName,
    required this.city,
    required this.flatNo,
    required this.floorNo,
    required this.landmark,
    required this.latitude,
    required this.longitude,
    required this.pincode,
  });

  factory UserLocationModel.fromMap(Map<dynamic, dynamic> map) {
    return UserLocationModel(
      address: map['address']?.toString() ?? '',
      buildingName: map['building_name']?.toString() ?? '',
      city: map['city']?.toString() ?? '',
      flatNo: map['flat_no']?.toString() ?? '',
      floorNo: map['floor_no']?.toString() ?? '',
      landmark: map['landmark']?.toString() ?? '',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      pincode: map['pincode']?.toString() ?? '',
    );
  }
}

// ─────────────────────────────────────────────
// Model — NewUserModel
// ─────────────────────────────────────────────

class NewUserModel {
  final String uid;
  final String name;
  final String email;
  final String phoneNumber;
  final DateTime createdAt;
  final UserLocationModel? location;

  NewUserModel({
    required this.uid,
    required this.name,
    required this.email,
    required this.phoneNumber,
    required this.createdAt,
    this.location,
  });
}

// ─────────────────────────────────────────────
// Model — RevenueChartFilter & Data
// ─────────────────────────────────────────────

enum RevenueChartFilter { day, week, month, year }

class RevenueChartData {
  final List<String> labels;
  final List<double> values;
  final double maxValue;
  final int highlightedIndex;

  const RevenueChartData({
    required this.labels,
    required this.values,
    required this.maxValue,
    required this.highlightedIndex,
  });
}

// ─────────────────────────────────────────────
// Model — DashboardMetrics
// ─────────────────────────────────────────────

class DashboardMetrics {
  final double revenueToday;
  final double revenueYesterday;
  final String revenuePercent;
  final bool isRevenueUp;

  final int ordersToday;
  final int ordersYesterday;
  final String ordersPercent;
  final bool isOrdersUp;

  final int itemsInStock;
  final String stockPercent;
  final bool isStockUp;

  final int totalCustomers;
  final String customersPercent;
  final bool isCustomersUp;

  final List<double> weeklyRevenue; // 7 days (Mon..Sun)
  final double maxWeeklyRevenue;

  final Map<dynamic, dynamic>? rawOrdersMap;
  final List<int> availableYears;

  const DashboardMetrics({
    required this.revenueToday,
    required this.revenueYesterday,
    required this.revenuePercent,
    required this.isRevenueUp,
    required this.ordersToday,
    required this.ordersYesterday,
    required this.ordersPercent,
    required this.isOrdersUp,
    required this.itemsInStock,
    required this.stockPercent,
    required this.isStockUp,
    required this.totalCustomers,
    required this.customersPercent,
    required this.isCustomersUp,
    required this.weeklyRevenue,
    required this.maxWeeklyRevenue,
    this.rawOrdersMap,
    this.availableYears = const [],
  });
}

// ─────────────────────────────────────────────
// DashboardService — Firebase streams & helpers
// ─────────────────────────────────────────────

class DashboardService {
  static final _db = FirebaseDatabase.instance.ref();
  static final _ordersRef = FirebaseDatabase.instance.ref('orders');
  static final _itemsRef = FirebaseDatabase.instance.ref('items');

  /// Dynamic live stream for today's dashboard metrics (Revenue, Orders, Items, Customers, Weekly Revenue)
  static Stream<DashboardMetrics> metricsStream() {
    late StreamController<DashboardMetrics> controller;
    StreamSubscription? subOrders;
    StreamSubscription? subItems;
    StreamSubscription? subUsers;

    DataSnapshot? lastOrdersSnap;
    DataSnapshot? lastItemsSnap;
    DataSnapshot? lastUsersSnap;

    void pushMetrics() {
      if (controller.isClosed) return;
      final metrics = _calculateMetrics(lastOrdersSnap, lastItemsSnap, lastUsersSnap);
      controller.add(metrics);
    }

    controller = StreamController<DashboardMetrics>(
      onListen: () {
        subOrders = _ordersRef.onValue.listen((event) {
          lastOrdersSnap = event.snapshot;
          pushMetrics();
        }, onError: (e) => debugPrint('metricsStream orders error: $e'));

        subItems = _itemsRef.onValue.listen((event) {
          lastItemsSnap = event.snapshot;
          pushMetrics();
        }, onError: (e) => debugPrint('metricsStream items error: $e'));

        subUsers = _db.child('users').onValue.listen((event) {
          lastUsersSnap = event.snapshot;
          pushMetrics();
        }, onError: (e) => debugPrint('metricsStream users error: $e'));
      },
      onCancel: () {
        subOrders?.cancel();
        subItems?.cancel();
        subUsers?.cancel();
        controller.close();
      },
    );

    return controller.stream;
  }

  static DashboardMetrics _calculateMetrics(
    DataSnapshot? ordersSnap,
    DataSnapshot? itemsSnap,
    DataSnapshot? usersSnap,
  ) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final yesterdayStart = todayStart.subtract(const Duration(days: 1));

    // Find Monday of current week
    final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    final nextMonday = monday.add(const Duration(days: 7));

    double revenueToday = 0.0;
    double revenueYesterday = 0.0;
    int ordersToday = 0;
    int ordersYesterday = 0;

    final List<double> weeklyRevenue = List.filled(7, 0.0);

    if (ordersSnap != null && ordersSnap.exists && ordersSnap.value != null) {
      try {
        final rawMap = Map<dynamic, dynamic>.from(ordersSnap.value as Map);
        for (final entry in rawMap.values) {
          if (entry is! Map) continue;
          final data = Map<dynamic, dynamic>.from(entry);

          final status = (data['status'] ?? '').toString().toLowerCase();
          if (status == 'rejected') continue;

          final grandTotal = _toDouble(data['grand_total'] ?? data['grandTotal'] ?? data['subtotal']);
          final dt = _parseDateTime(data['timestamp'] ?? data['createdAt'] ?? data['date']);

          if (dt != null) {
            // Today check
            if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
              revenueToday += grandTotal;
              ordersToday++;
            }
            // Yesterday check
            else if (dt.year == yesterdayStart.year && dt.month == yesterdayStart.month && dt.day == yesterdayStart.day) {
              revenueYesterday += grandTotal;
              ordersYesterday++;
            }

            // Weekly check (Mon..Sun)
            if (!dt.isBefore(monday) && dt.isBefore(nextMonday)) {
              final dayIdx = dt.weekday - 1; // 0 for Mon, 6 for Sun
              if (dayIdx >= 0 && dayIdx < 7) {
                weeklyRevenue[dayIdx] += grandTotal;
              }
            }
          }
        }
      } catch (e) {
        debugPrint('DashboardService metrics calculation orders error: $e');
      }
    }

    // Items calculation
    int itemsInStock = 0;
    int totalItems = 0;
    if (itemsSnap != null && itemsSnap.exists && itemsSnap.value != null) {
      try {
        final rawMap = Map<dynamic, dynamic>.from(itemsSnap.value as Map);
        totalItems = rawMap.length;
        int availableProductsCount = 0;
        for (final entry in rawMap.values) {
          if (entry is! Map) continue;
          final m = Map<dynamic, dynamic>.from(entry);
          final stock = (m['stock'] as num?)?.toInt() ?? int.tryParse(m['stock']?.toString() ?? '0');
          final isAvailable = m['isAvailable'] != false;
          // Count as in stock if available and stock is not 0
          if (isAvailable && (stock == null || stock > 0)) {
            availableProductsCount++;
          }
        }
        itemsInStock = availableProductsCount > 0 ? availableProductsCount : totalItems;
      } catch (e) {
        debugPrint('DashboardService metrics calculation items error: $e');
      }
    }

    // Users calculation
    int totalCustomers = 0;
    int customersToday = 0;
    int customersYesterday = 0;
    if (usersSnap != null && usersSnap.exists && usersSnap.value != null) {
      try {
        final rawMap = Map<dynamic, dynamic>.from(usersSnap.value as Map);
        totalCustomers = rawMap.length;
        for (final entry in rawMap.values) {
          if (entry is! Map) continue;
          final u = Map<dynamic, dynamic>.from(entry);
          final createdMs = (u['createdAt'] as num?)?.toInt() ?? 0;
          if (createdMs > 0) {
            final dt = DateTime.fromMillisecondsSinceEpoch(createdMs);
            if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
              customersToday++;
            } else if (dt.year == yesterdayStart.year && dt.month == yesterdayStart.month && dt.day == yesterdayStart.day) {
              customersYesterday++;
            }
          }
        }
      } catch (e) {
        debugPrint('DashboardService metrics calculation users error: $e');
      }
    }

    // Collect raw orders map & available years
    Map<dynamic, dynamic>? rawOrdersMap;
    final currentYear = now.year;
    final Set<int> yearsSet = {
      currentYear,
      currentYear - 1,
      currentYear - 2,
      currentYear - 3,
      currentYear - 4,
      currentYear - 5,
    };

    if (ordersSnap != null && ordersSnap.exists && ordersSnap.value != null) {
      try {
        rawOrdersMap = Map<dynamic, dynamic>.from(ordersSnap.value as Map);
        for (final entry in rawOrdersMap.values) {
          if (entry is! Map) continue;
          final data = Map<dynamic, dynamic>.from(entry);
          final dt = _parseDateTime(data['timestamp'] ?? data['createdAt'] ?? data['date']);
          if (dt != null) {
            yearsSet.add(dt.year);
          }
        }
      } catch (e) {
        debugPrint('Error reading orders map for chart: $e');
      }
    }
    final availableYears = yearsSet.toList()..sort((a, b) => b.compareTo(a));

    final revPercent = _calcPercent(revenueToday, revenueYesterday);
    final isRevUp = revenueToday >= revenueYesterday;

    final ordPercent = _calcPercent(ordersToday.toDouble(), ordersYesterday.toDouble());
    final isOrdUp = ordersToday >= ordersYesterday;

    final stockPercent = _calcPercent(itemsInStock.toDouble(), totalItems.toDouble());
    final isStockUp = itemsInStock >= totalItems;

    final custPercent = _calcPercent(customersToday.toDouble(), customersYesterday.toDouble());
    final isCustUp = customersToday >= customersYesterday;

    double maxWeekly = 1000.0;
    for (final v in weeklyRevenue) {
      if (v > maxWeekly) maxWeekly = v;
    }

    return DashboardMetrics(
      revenueToday: revenueToday,
      revenueYesterday: revenueYesterday,
      revenuePercent: revPercent,
      isRevenueUp: isRevUp,
      ordersToday: ordersToday,
      ordersYesterday: ordersYesterday,
      ordersPercent: ordPercent,
      isOrdersUp: isOrdUp,
      itemsInStock: itemsInStock,
      stockPercent: stockPercent,
      isStockUp: isStockUp,
      totalCustomers: totalCustomers,
      customersPercent: custPercent,
      isCustomersUp: isCustUp,
      weeklyRevenue: weeklyRevenue,
      maxWeeklyRevenue: maxWeekly,
      rawOrdersMap: rawOrdersMap,
      availableYears: availableYears,
    );
  }

  /// Calculate chart bar data based on filter mode (Day, Week, Month, Year) & selectedYear
  static RevenueChartData calculateChartData({
    required Map<dynamic, dynamic>? rawOrdersMap,
    required RevenueChartFilter filter,
    required int selectedYear,
  }) {
    final now = DateTime.now();

    if (filter == RevenueChartFilter.day) {
      // Day (6 intervals of 4 hours)
      final labels = ['4 AM', '8 AM', '12 PM', '4 PM', '8 PM', '12 AM'];
      final values = List.filled(6, 0.0);
      int highlightedIdx = now.hour ~/ 4;

      if (rawOrdersMap != null) {
        for (final entry in rawOrdersMap.values) {
          if (entry is! Map) continue;
          final data = Map<dynamic, dynamic>.from(entry);
          final status = (data['status'] ?? '').toString().toLowerCase();
          if (status == 'rejected') continue;

          final grandTotal = _toDouble(data['grand_total'] ?? data['grandTotal'] ?? data['subtotal']);
          final dt = _parseDateTime(data['timestamp'] ?? data['createdAt'] ?? data['date']);

          if (dt != null && dt.year == now.year && dt.month == now.month && dt.day == now.day) {
            int slot = dt.hour ~/ 4;
            if (slot >= 0 && slot < 6) {
              values[slot] += grandTotal;
            }
          }
        }
      }

      double maxV = 1000.0;
      for (final v in values) {
        if (v > maxV) maxV = v;
      }

      return RevenueChartData(
        labels: labels,
        values: values,
        maxValue: maxV,
        highlightedIndex: highlightedIdx,
      );
    } else if (filter == RevenueChartFilter.week) {
      // Week (Mon..Sun)
      final labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      final values = List.filled(7, 0.0);
      final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
      final nextMonday = monday.add(const Duration(days: 7));
      int highlightedIdx = now.weekday - 1;

      if (rawOrdersMap != null) {
        for (final entry in rawOrdersMap.values) {
          if (entry is! Map) continue;
          final data = Map<dynamic, dynamic>.from(entry);
          final status = (data['status'] ?? '').toString().toLowerCase();
          if (status == 'rejected') continue;

          final grandTotal = _toDouble(data['grand_total'] ?? data['grandTotal'] ?? data['subtotal']);
          final dt = _parseDateTime(data['timestamp'] ?? data['createdAt'] ?? data['date']);

          if (dt != null && !dt.isBefore(monday) && dt.isBefore(nextMonday)) {
            int dayIdx = dt.weekday - 1;
            if (dayIdx >= 0 && dayIdx < 7) {
              values[dayIdx] += grandTotal;
            }
          }
        }
      }

      double maxV = 1000.0;
      for (final v in values) {
        if (v > maxV) maxV = v;
      }

      return RevenueChartData(
        labels: labels,
        values: values,
        maxValue: maxV,
        highlightedIndex: highlightedIdx,
      );
    } else if (filter == RevenueChartFilter.month) {
      // Month (5 weeks of current month)
      final labels = ['Wk 1', 'Wk 2', 'Wk 3', 'Wk 4', 'Wk 5'];
      final values = List.filled(5, 0.0);
      int highlightedIdx = (now.day - 1) ~/ 7;

      if (rawOrdersMap != null) {
        for (final entry in rawOrdersMap.values) {
          if (entry is! Map) continue;
          final data = Map<dynamic, dynamic>.from(entry);
          final status = (data['status'] ?? '').toString().toLowerCase();
          if (status == 'rejected') continue;

          final grandTotal = _toDouble(data['grand_total'] ?? data['grandTotal'] ?? data['subtotal']);
          final dt = _parseDateTime(data['timestamp'] ?? data['createdAt'] ?? data['date']);

          if (dt != null && dt.year == now.year && dt.month == now.month) {
            int wkIdx = (dt.day - 1) ~/ 7;
            if (wkIdx >= 0 && wkIdx < 5) {
              values[wkIdx] += grandTotal;
            }
          }
        }
      }

      double maxV = 1000.0;
      for (final v in values) {
        if (v > maxV) maxV = v;
      }

      return RevenueChartData(
        labels: labels,
        values: values,
        maxValue: maxV,
        highlightedIndex: highlightedIdx,
      );
    } else {
      // Year (12 months for selectedYear)
      final labels = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      final values = List.filled(12, 0.0);
      int highlightedIdx = selectedYear == now.year ? now.month - 1 : -1;

      if (rawOrdersMap != null) {
        for (final entry in rawOrdersMap.values) {
          if (entry is! Map) continue;
          final data = Map<dynamic, dynamic>.from(entry);
          final status = (data['status'] ?? '').toString().toLowerCase();
          if (status == 'rejected') continue;

          final grandTotal = _toDouble(data['grand_total'] ?? data['grandTotal'] ?? data['subtotal']);
          final dt = _parseDateTime(data['timestamp'] ?? data['createdAt'] ?? data['date']);

          if (dt != null && dt.year == selectedYear) {
            int monthIdx = dt.month - 1;
            if (monthIdx >= 0 && monthIdx < 12) {
              values[monthIdx] += grandTotal;
            }
          }
        }
      }

      double maxV = 1000.0;
      for (final v in values) {
        if (v > maxV) maxV = v;
      }

      return RevenueChartData(
        labels: labels,
        values: values,
        maxValue: maxV,
        highlightedIndex: highlightedIdx,
      );
    }
  }

  static DateTime? _parseDateTime(dynamic rawTs) {
    if (rawTs == null) return null;
    if (rawTs is num) {
      return DateTime.fromMillisecondsSinceEpoch(rawTs.toInt()).toLocal();
    }
    final str = rawTs.toString().trim();
    if (str.isEmpty) return null;
    final parsedInt = int.tryParse(str);
    if (parsedInt != null && str.length >= 10) {
      return DateTime.fromMillisecondsSinceEpoch(parsedInt).toLocal();
    }
    return DateTime.tryParse(str)?.toLocal();
  }

  static double _toDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  static String _calcPercent(double current, double previous) {
    if (previous <= 0) {
      if (current > 0) return '+100%';
      return '0%';
    }
    final diff = ((current - previous) / previous) * 100;
    final sign = diff >= 0 ? '+' : '';
    return '$sign${diff.toStringAsFixed(0)}%';
  }

  /// Live stream of only "placed" (pending) orders, newest first.
  static Stream<List<PendingOrderModel>> pendingOrdersStream() {
    return _ordersRef.orderByChild('status').equalTo('placed').onValue.map((
      event,
    ) {
      try {
        final snap = event.snapshot;
        if (!snap.exists || snap.value == null) return [];

        final raw = Map<dynamic, dynamic>.from(snap.value as Map);

        final list = raw.entries
            .where((e) {
              final data = Map<dynamic, dynamic>.from(e.value as Map);
              final isConfirmed = data['confirmed'] == true;
              final isOutForDel = data['outfordelivery'] == true;
              final isDelivered = data['delivered'] == true;
              final isRejected =
                  (data['status'] ?? '').toString().toLowerCase() == 'rejected';
              return !isConfirmed &&
                  !isOutForDel &&
                  !isDelivered &&
                  !isRejected;
            })
            .map((e) {
              final data = Map<dynamic, dynamic>.from(e.value as Map);

              int count = 0;
              if (data['items'] != null) {
                if (data['items'] is List) {
                  count = (data['items'] as List).length;
                } else if (data['items'] is Map) {
                  count = (data['items'] as Map).length;
                }
              }

              return PendingOrderModel(
                orderId: e.key.toString(),
                username: (data['username'] ?? 'Unknown').toString(),
                grandTotal: (data['grand_total'] ?? '0').toString(),
                itemCount: count.toString(),
                timestamp: (data['timestamp'] ?? '').toString(),
              );
            })
            .toList();

        list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
        return list;
      } catch (e) {
        debugPrint('DashboardService.pendingOrdersStream error: $e');
        return [];
      }
    });
  }

  /// Streams ALL users joined with their first saved location, newest first.
  static Stream<List<NewUserModel>> allUsersStream() {
    return _db.child('users').onValue.asyncMap((event) async {
      try {
        final usersSnap = event.snapshot;
        if (!usersSnap.exists || usersSnap.value == null) return [];

        final usersMap = Map<dynamic, dynamic>.from(usersSnap.value as Map);

        // Fetch all locations in one read; don't let it block the user list
        DataSnapshot? locSnap;
        try {
          locSnap = await _db.child('userlocation').get();
        } catch (e) {
          debugPrint('DashboardService: could not fetch locations: $e');
        }

        final locMap =
            (locSnap != null && locSnap.exists && locSnap.value != null)
            ? Map<dynamic, dynamic>.from(locSnap.value as Map)
            : <dynamic, dynamic>{};

        final List<NewUserModel> users = [];

        for (final entry in usersMap.entries) {
          try {
            final uid = entry.key.toString();
            final data = Map<dynamic, dynamic>.from(entry.value as Map);

            // Pick the first location entry for this user (if any)
            UserLocationModel? location;
            if (locMap.containsKey(uid)) {
              final userLocs = Map<dynamic, dynamic>.from(locMap[uid] as Map);
              if (userLocs.isNotEmpty) {
                final firstLoc = Map<dynamic, dynamic>.from(
                  userLocs.values.first as Map,
                );
                location = UserLocationModel.fromMap(firstLoc);
              }
            }

            final createdAtMs = (data['createdAt'] as num?)?.toInt() ?? 0;

            users.add(
              NewUserModel(
                uid: uid,
                name: data['name']?.toString() ?? 'Unknown',
                email: data['email']?.toString() ?? '',
                phoneNumber: data['phone_number']?.toString() ?? '',
                createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtMs),
                location: location,
              ),
            );
          } catch (e) {
            // Skip malformed entries instead of crashing the whole stream
            debugPrint('DashboardService: skipped malformed user entry: $e');
          }
        }

        users.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return users;
      } catch (e) {
        debugPrint('DashboardService.allUsersStream error: $e');
        return [];
      }
    });
  }
}

// ─────────────────────────────────────────────
// Bar chart helper
// ─────────────────────────────────────────────

BarChartGroupData barData(
  int x,
  double value,
  bool isHighlighted,
  bool isDarkMode,
) {
  return BarChartGroupData(
    x: x,
    barRods: [
      BarChartRodData(
        toY: value,
        color: isHighlighted
            ? const Color(0xFFFF6D00)
            : const Color(0xFFFF6D00).withOpacity(isDarkMode ? 0.25 : 0.15),
        width: 20,
        borderRadius: BorderRadius.circular(6),
      ),
    ],
  );
}

// ─────────────────────────────────────────────
// Stat card widget
// ─────────────────────────────────────────────

Widget statCard({
  required Color color,
  required String value,
  required String label,
  required String percent,
  required bool isUp,
  required bool isDarkMode,
}) {
  final cardColor = isDarkMode ? const Color(0xFF1E1E1E) : Colors.white;
  final textColor = isDarkMode ? Colors.white : Colors.black;

  return Container(
    margin: const EdgeInsets.all(6),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: cardColor,
      borderRadius: BorderRadius.circular(12),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(isDarkMode ? 0.3 : 0.05),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: color.withOpacity(0.2),
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: (isUp ? Colors.green : Colors.red).withOpacity(0.15),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isUp ? Icons.arrow_upward : Icons.arrow_downward,
                    size: 10,
                    color: isUp ? Colors.green : Colors.red,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    percent,
                    style: TextStyle(
                      fontSize: 10,
                      color: isUp ? Colors.green : Colors.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontFamily: 'Poppins',
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: isDarkMode ? Colors.grey.shade500 : Colors.grey,
            fontFamily: 'Poppins',
          ),
        ),
      ],
    ),
  );
}

// ─────────────────────────────────────────────
// Recent order card widget
// ─────────────────────────────────────────────

Widget recentOrderCard({
  required Color color,
  required String name,
  required String orderid,
  required String status,
  required String price,
  required String quantity,
  required bool isDarkMode,
}) {
  final cardColor = isDarkMode ? const Color(0xFF1E1E1E) : Colors.white;
  final textColor = isDarkMode ? Colors.white : const Color(0xFF1A1A1A);

  return Container(
    height: 120,
    decoration: BoxDecoration(
      color: cardColor,
      borderRadius: BorderRadius.circular(12),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(isDarkMode ? 0.3 : 0.05),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    padding: const EdgeInsets.all(12),
    child: Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Colors.orange.withOpacity(isDarkMode ? 0.2 : 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.shopping_bag_outlined,
            color: Colors.orange,
            size: 22,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                name,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Poppins',
                  color: textColor,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$orderid  ·  $quantity items',
                style: TextStyle(
                  fontSize: 12,
                  color: isDarkMode
                      ? Colors.grey.shade500
                      : const Color(0xFF888888),
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
        Text(
          '₹$price',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            fontFamily: 'Poppins',
            color: textColor,
          ),
        ),
      ],
    ),
  );
}
