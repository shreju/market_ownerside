import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

// ──────────────────────────────────────────────────────────────
//  UserSession  (singleton – keeps role + owner/employee keys)
// ──────────────────────────────────────────────────────────────
class UserSessionSingleton {
  UserSessionSingleton._();
  static final UserSessionSingleton instance = UserSessionSingleton._();

  String role = 'owner'; // 'owner' | 'employee'
  String? ownerUid; // set for employees: which owner they belong to
  String? employeeKey; // set for employees: their RTDB push-key

  void setOwner(String uid) {
    role = 'owner';
    ownerUid = uid;
    employeeKey = null;
  }

  void setEmployee({required String ownerUid, required String employeeKey}) {
    role = 'employee';
    this.ownerUid = ownerUid;
    this.employeeKey = employeeKey;
  }

  void clear() {
    role = 'owner';
    ownerUid = null;
    employeeKey = null;
  }
}

// ──────────────────────────────────────────────────────────────
//  OwnerModel + OwnerService
// ──────────────────────────────────────────────────────────────
class OwnerModel {
  final String uid;
  final String name;
  final String email;
  final String phone;
  final String address;

  OwnerModel({
    required this.uid,
    required this.name,
    required this.email,
    required this.phone,
    required this.address,
  });

  factory OwnerModel.fromMap(String uid, Map<dynamic, dynamic> map) {
    return OwnerModel(
      uid: uid,
      name: (map['name'] ?? '').toString(),
      email: (map['email'] ?? '').toString(),
      phone: (map['phone'] ?? '').toString(),
      address: (map['address'] ?? '').toString(),
    );
  }
}

class OwnerService {
  Future<OwnerModel?> getCurrentOwner() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    final snap = await FirebaseDatabase.instance
        .ref()
        .child('owner/${user.uid}')
        .get();

    if (!snap.exists || snap.value == null) return null;

    final map = Map<dynamic, dynamic>.from(snap.value as Map);
    return OwnerModel.fromMap(user.uid, map);
  }
}

// ──────────────────────────────────────────────────────────────
//  EmployeeModel + EmployeeService
// ──────────────────────────────────────────────────────────────
class EmployeeModel {
  final String key;
  final String ownerUid;
  final String name;
  final String email;
  final String phone;
  final String address;
  final String age;

  EmployeeModel({
    required this.key,
    required this.ownerUid,
    required this.name,
    required this.email,
    required this.phone,
    required this.address,
    required this.age,
  });

  factory EmployeeModel.fromMap(
    String key,
    String ownerUid,
    Map<dynamic, dynamic> map,
  ) {
    return EmployeeModel(
      key: key,
      ownerUid: ownerUid,
      name: (map['name'] ?? '').toString(),
      email: (map['email'] ?? '').toString(),
      phone: (map['phone'] ?? '').toString(),
      address: (map['address'] ?? '').toString(),
      age: (map['age'] ?? '').toString(),
    );
  }
}

class EmployeeService {
  /// Reads directly from owners/{ownerUid}/employees/{employeeKey}
  /// using the values stored in UserSession — no scanning required.
  Future<EmployeeModel?> getCurrentEmployee() async {
    final session = UserSessionSingleton.instance;
    final ownerUid = session.ownerUid;
    final employeeKey = session.employeeKey;

    if (ownerUid == null || employeeKey == null) return null;

    final snap = await FirebaseDatabase.instance
        .ref()
        .child('owners/$ownerUid/employees/$employeeKey')
        .get();

    if (!snap.exists || snap.value == null) return null;

    final map = Map<dynamic, dynamic>.from(snap.value as Map);
    return EmployeeModel.fromMap(employeeKey, ownerUid, map);
  }
}

// ──────────────────────────────────────────────────────────────
//  ServiceEmployees
// ──────────────────────────────────────────────────────────────
class ServiceEmployees {
  final String email;
  final String name;
  final String password;
  final String age;
  final String phone;
  final String address;

  ServiceEmployees({
    required this.email,
    required this.name,
    required this.password,
    required this.age,
    required this.phone,
    required this.address,
  });

  /// Creates the employee's Firebase Auth account on a temporary
  /// secondary app, so the primary (owner) session stays intact.
  Future<String> registeruser(String email, String password) async {
    FirebaseApp? secondary;

    try {
      final appName =
          'employeeCreator_${DateTime.now().millisecondsSinceEpoch}';

      secondary = await Firebase.initializeApp(
        name: appName,
        options: Firebase.app().options,
      );

      final auth = FirebaseAuth.instanceFor(app: secondary);

      UserCredential credential;

      try {
        credential = await auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
      } on FirebaseAuthException catch (e) {
        if (e.code == 'email-already-in-use') {
          credential = await auth.signInWithEmailAndPassword(
            email: email,
            password: password,
          );
        } else {
          rethrow;
        }
      }

      final uid = credential.user!.uid;
      await auth.signOut();
      return uid;
    } finally {
      if (secondary != null) {
        await secondary.delete();
      }
    }
  }

  /// Writes the employee record under the OWNER's UID.
  /// Includes authUid, isAvailable, fcmToken, lastAssignedAt
  /// so AssignmentService can find and assign them automatically.
  Future<void> add_employeed({required String ownerUid}) async {
    final employeeUid = await registeruser(email, password);

    await FirebaseDatabase.instance
        .ref('owners/$ownerUid/employees/$employeeUid')
        .set({
          'email': email,
          'name': name,
          'phone': phone,
          'age': age,
          'address': address,
          'createdAt': ServerValue.timestamp,
          'authUid': employeeUid, // ← required by AssignmentService
          'isAvailable': true, // ← marks them as free to receive orders
          'fcmToken': '', // ← filled when employee logs in
          'lastAssignedAt': 0, // ← used for round-robin ordering
        });
  }
}
