import 'package:flutter/material.dart';
import 'package:ownerside/pages/features/Order_page/order_backend/orders_backend.dart';

class SuperEmployeePermissions {
  final bool manageOrders;
  final bool manageEmployees;
  final bool accessDeliverySettings;

  const SuperEmployeePermissions({
    this.manageOrders = false,
    this.manageEmployees = false,
    this.accessDeliverySettings = false,
  });

  // Empty — regular employee or owner
  factory SuperEmployeePermissions.none() => const SuperEmployeePermissions();

  // Full — all permissions on
  factory SuperEmployeePermissions.all() => const SuperEmployeePermissions(
    manageOrders: true,
    manageEmployees: true,
    accessDeliverySettings: true,
  );

  // Build from Firebase map
  factory SuperEmployeePermissions.fromMap(Map<dynamic, dynamic> map) {
    return SuperEmployeePermissions(
      manageOrders: map['manageOrders'] == true,
      manageEmployees: map['manageEmployees'] == true,
      accessDeliverySettings: map['accessDeliverySettings'] == true,
    );
  }
}

class UserSession extends ChangeNotifier {
  UserRole _role = UserRole.owner;
  bool _isEmployeeFree = false;
  String _ownerUid = '';
  String _employeeKey = '';
  String _detectedRole = 'owner'; // 'owner' | 'employee' | 'super_employee'
  SuperEmployeePermissions _superPermissions = SuperEmployeePermissions.none();

  // ── Getters ──
  UserRole get role => _role;
  bool get isOwner => _role == UserRole.owner;
  bool get isEmployeeFree => _isEmployeeFree;
  String get ownerUid => _ownerUid;
  String get employeeKey => _employeeKey;
  String get detectedRole => _detectedRole;
  SuperEmployeePermissions get superPermissions => _superPermissions;
  bool get isSuperEmployee => _detectedRole == 'super_employee';

  // ── Permission Getters ──

  /// Owner always can. Super employee only if manageOrders is true.
  /// Regular employee cannot.
  bool get canManageOrders =>
      _detectedRole == 'owner' ||
      (_detectedRole == 'super_employee' && _superPermissions.manageOrders);

  /// Owner always can. Super employee only if manageEmployees is true.
  bool get canManageEmployees =>
      _detectedRole == 'owner' ||
      (_detectedRole == 'super_employee' && _superPermissions.manageEmployees);

  /// Owner always can. Super employee only if accessDeliverySettings is true.
  bool get canAccessDeliverySettings =>
      _detectedRole == 'owner' ||
      (_detectedRole == 'super_employee' &&
          _superPermissions.accessDeliverySettings);

  // ── Set session ──
  void setSession({
    required UserRole role,
    required bool isEmployeeFree,
    String ownerUid = '',
    String employeeKey = '',
    String detectedRole = 'employee',
    SuperEmployeePermissions? superPermissions,
  }) {
    _role = role;
    _isEmployeeFree = isEmployeeFree;
    _ownerUid = ownerUid;
    _employeeKey = employeeKey;
    _detectedRole = detectedRole;
    _superPermissions = superPermissions ?? SuperEmployeePermissions.none();
    notifyListeners();
  }

  // ── Employee free status update ──
  void updateFreeStatus(bool isFree) {
    _isEmployeeFree = isFree;
    notifyListeners();
  }

  // ── Clear on logout ──
  void clear() {
    _role = UserRole.owner;
    _isEmployeeFree = false;
    _ownerUid = '';
    _employeeKey = '';
    _detectedRole = 'owner';
    _superPermissions = SuperEmployeePermissions.none();
    notifyListeners();
  }
}
