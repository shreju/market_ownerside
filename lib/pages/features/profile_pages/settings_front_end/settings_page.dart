import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:ownerside/pages/features/authentication/login_ui/login.dart';
import 'package:ownerside/pages/features/profile_pages/settings_back_end/settings_back.dart';
import 'package:ownerside/pages/navigation/bottom_navigation.dart';
import 'package:ownerside/pages/providers/theme_provider.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:provider/provider.dart';

// ──────────────────────────────────────────────────────────────
//  Settings Page  (role-aware: owner & employee)
// ──────────────────────────────────────────────────────────────
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  // Holds either an OwnerModel or an EmployeeModel depending on role.
  dynamic _profile;
  bool _loading = true;

  bool get _isOwner => UserSessionSingleton.instance.role == 'owner';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    dynamic profile;
    if (_isOwner) {
      profile = await OwnerService().getCurrentOwner();
    } else {
      profile = await EmployeeService().getCurrentEmployee();
    }
    if (mounted) {
      setState(() {
        _profile = profile;
        _loading = false;
      });
    }
  }

  String _initials(String? name) {
    if (name == null || name.trim().isEmpty) return '?';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  // Convenience getters that work for both model types.
  String get _name => (_profile?.name ?? 'No name').toString();
  String get _email => (_profile?.email ?? 'No email').toString();
  String get _phone => (_profile?.phone ?? 'No phone').toString();
  String get _address => (_profile?.address ?? 'No address').toString();
  String get _age =>
      _isOwner ? '' : ((_profile as EmployeeModel?)?.age ?? '').toString();

  Future<void> _handleLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Logout', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      UserSessionSingleton.instance.clear();
      await FirebaseAuth.instance.signOut();
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
        (route) => false,
      );
    } catch (e) {
      Fluttertoast.showToast(msg: "Logout failed: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDarkMode = themeProvider.isDarkMode;

    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final cardBg = Theme.of(context).cardColor;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final borderColor = isDarkMode
        ? const Color(0xFF2A2A2A)
        : const Color(0xFFE5E7F0);
    final subtitleColor = isDarkMode ? Colors.grey[400] : Colors.grey[600];
    final dividerColor = isDarkMode
        ? Colors.grey.shade800
        : Colors.grey.shade200;

    final initials = _initials(_profile?.name);

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: isDarkMode ? const Color(0xFF1A1A1A) : Colors.white,
        foregroundColor: isDarkMode ? Colors.white : Colors.black,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: dividerColor, height: 1),
        ),
        title: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: Colors.orange,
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
            onPressed: () =>
                Fluttertoast.showToast(msg: 'Notifications coming soon'),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: CircleAvatar(
              radius: 14,
              backgroundColor: Colors.orange,
              child: Text(
                initials,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  fontFamily: 'Poppins',
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                child: Column(
                  children: [
                    const SizedBox(height: 30),
                    Center(
                      child: Text(
                        'My Profile',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Poppins',
                          color: textColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),

                    // ── Profile card ──────────────────────────────────
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        children: [
                          SizedBox(
                            width: 70,
                            height: 70,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  width: 70,
                                  height: 70,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFFF7A3D),
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: Container(
                                    width: 62,
                                    height: 62,
                                    decoration: BoxDecoration(
                                      color: cardBg,
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      initials,
                                      style: const TextStyle(
                                        color: Color(0xFFFF7A3D),
                                        fontSize: 22,
                                        fontWeight: FontWeight.w700,
                                        fontFamily: 'Poppins',
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  bottom: 0,
                                  right: 0,
                                  child: GestureDetector(
                                    onTap: () => Fluttertoast.showToast(
                                      msg: 'Change photo coming soon',
                                    ),
                                    child: Container(
                                      width: 22,
                                      height: 22,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFF7A3D),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: cardBg,
                                          width: 2,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.camera_alt,
                                        size: 11,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            _name,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'Poppins',
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _isOwner ? 'Store admin' : 'Employee',
                            style: TextStyle(
                              fontSize: 12,
                              fontFamily: 'Poppins',
                              color: subtitleColor,
                            ),
                          ),
                          const SizedBox(height: 12),
                          // Role badge
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: isDarkMode
                                  ? const Color(0xFF3A2418)
                                  : const Color(0xFFFFF1E8),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.circle,
                                  size: 6,
                                  color: Color(0xFFFF7A3D),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _isOwner ? 'Owner' : 'Employee',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    fontFamily: 'Poppins',
                                    color: Color(0xFFE85F1F),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 30),

                    // ── Account info ──────────────────────────────────
                    Padding(
                      padding: const EdgeInsets.only(left: 15),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          "Account",
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Poppins',
                            color: textColor,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 15),
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        children: [
                          _buildInfoRow(
                            icon: Icons.email_outlined,
                            title: "Email",
                            value: _email,
                            textColor: textColor,
                            fieldKey: 'email',
                          ),
                          Divider(color: dividerColor),
                          _buildInfoRow(
                            icon: Icons.phone_android_outlined,
                            title: "Phone",
                            value: _phone,
                            textColor: textColor,
                            fieldKey: 'phone',
                          ),
                          Divider(color: dividerColor),
                          _buildInfoRow(
                            icon: Icons.map_outlined,
                            title: "Address",
                            value: _address,
                            textColor: textColor,
                            fieldKey: 'address',
                          ),
                          // Age row — employees only
                          if (!_isOwner && _age.isNotEmpty) ...[
                            Divider(color: dividerColor),
                            _buildInfoRow(
                              icon: Icons.cake_outlined,
                              title: "Age",
                              value: _age,
                              textColor: textColor,
                              fieldKey: 'age',
                            ),
                          ],
                          Divider(color: dividerColor),
                          // Theme toggle
                          Row(
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(left: 10),
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: Colors.orange.withValues(alpha: 0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.color_lens_outlined,
                                    color: Colors.orange,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      "Theme",
                                      style: TextStyle(
                                        fontFamily: 'Poppins',
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                        color: textColor,
                                      ),
                                    ),
                                    Text(
                                      isDarkMode ? "Dark Mode" : "Light Mode",
                                      style: TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 12,
                                        color: subtitleColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(right: 10),
                                child: Switch(
                                  value: isDarkMode,
                                  activeThumbColor: Colors.orange,
                                  onChanged: (v) =>
                                      themeProvider.toggleTheme(v),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 30),

                    // ── Employees section  (owner only) ───────────────
                    if (_isOwner) ...[
                      Padding(
                        padding: const EdgeInsets.only(left: 15),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            "Employees",
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Poppins',
                              color: textColor,
                            ),
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        width: double.infinity,
                        child: Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            TextButton.icon(
                              onPressed: () => showDialog(
                                context: context,
                                builder: (_) => const CreateEmployee(),
                              ),
                              icon: Icon(
                                Icons.person_2_outlined,
                                color: textColor,
                              ),
                              label: Text(
                                "Create Employees",
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontWeight: FontWeight.bold,
                                  color: textColor,
                                ),
                              ),
                              style: TextButton.styleFrom(
                                backgroundColor: Colors.orange.withValues(
                                  alpha: 0.3,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () => showDialog(
                                context: context,
                                builder: (_) => const ViewEmployees(),
                              ),
                              icon: Icon(
                                Icons.view_agenda_sharp,
                                color: textColor,
                              ),
                              label: Text(
                                "View Employees",
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontWeight: FontWeight.bold,
                                  color: textColor,
                                ),
                              ),
                              style: TextButton.styleFrom(
                                backgroundColor: Colors.orange.withValues(
                                  alpha: 0.3,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),

                      // ── Delivery Settings  (owner only) ───────────────
                      Padding(
                        padding: const EdgeInsets.only(left: 15),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            "Delivery Settings",
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Poppins',
                              color: textColor,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: Colors.orange.withValues(alpha: 0.1),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.delivery_dining,
                                color: Colors.orange,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Delivery Price per KM",
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                      color: textColor,
                                    ),
                                  ),
                                  Text(
                                    "Set how much to charge per kilometre",
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 11,
                                      color: subtitleColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () => showDialog(
                                context: context,
                                builder: (_) => const _DeliveryPriceDialog(),
                              ),
                              style: TextButton.styleFrom(
                                backgroundColor: Colors.orange.withValues(
                                  alpha: 0.15,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: Text(
                                "Set Price",
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontWeight: FontWeight.bold,
                                  color: textColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      // ── Store Location ────────────────────────────────
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: Colors.orange.withValues(alpha: 0.1),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.store_mall_directory_outlined,
                                color: Colors.orange,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Store Location",
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                      color: textColor,
                                    ),
                                  ),
                                  Text(
                                    "Set the store's GPS coordinates for delivery distance",
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 11,
                                      color: subtitleColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () => showDialog(
                                context: context,
                                builder: (_) => const _StoreLocationDialog(),
                              ),
                              style: TextButton.styleFrom(
                                backgroundColor: Colors.orange.withValues(
                                  alpha: 0.15,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: Text(
                                "Set Location",
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontWeight: FontWeight.bold,
                                  color: textColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],

                    // ── Logout ────────────────────────────────────────
                    Padding(
                      padding: const EdgeInsets.only(left: 15),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: _handleLogout,
                          icon: Icon(Icons.logout, color: textColor),
                          label: Text(
                            "Logout",
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.bold,
                              color: textColor,
                            ),
                          ),
                          style: TextButton.styleFrom(
                            backgroundColor: Colors.orange.withValues(
                              alpha: 0.3,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
      ),
      bottomNavigationBar: const AppBottomNav(currentTab: NavTab.settings),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String title,
    required String value,
    required Color textColor,
    String? fieldKey, // Firebase field key — if set, row is editable
  }) {
    Widget row = Row(
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 10),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.orange.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Colors.orange),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: textColor,
                  ),
                ),
                Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 2,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 15,
                    color: textColor,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (fieldKey != null)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Icon(Icons.edit_outlined, size: 18, color: Colors.orange),
          ),
      ],
    );

    if (fieldKey == null) return row;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        await showDialog(
          context: context,
          builder: (_) => _EditProfileDialog(
            fieldKey: fieldKey,
            fieldLabel: title,
            currentValue: value,
            isOwner: _isOwner,
          ),
        );
        _loadData(); // refresh after save
      },
      child: row,
    );
  }
}

// ──────────────────────────────────────────────────────────────
//  Create Employee Dialog  (unchanged)
// ──────────────────────────────────────────────────────────────
// ──────────────────────────────────────────────────────────────
//  Create Employee Dialog  (with Super Employee role + permissions)
// ──────────────────────────────────────────────────────────────
class CreateEmployee extends StatefulWidget {
  const CreateEmployee({super.key});

  @override
  State<CreateEmployee> createState() => _CreateEmployeeState();
}

class _CreateEmployeeState extends State<CreateEmployee> {
  final _formKey = GlobalKey<FormState>();

  final nameController = TextEditingController();
  final ageController = TextEditingController();
  final phoneController = TextEditingController();
  final addressController = TextEditingController();
  final passwordController = TextEditingController();
  final emailController = TextEditingController();

  bool _obscurePassword = true;
  bool _saving = false;

  // ── Role ──────────────────────────────────────────────────
  String _selectedRole = 'employee'; // 'employee' | 'super_employee'

  // ── Super-employee permissions ────────────────────────────
  bool _permManageEmployees = false;
  bool _permAccessDeliverySettings = false;
  bool _permManageOrders = false;

  bool get _isSuperEmployee => _selectedRole == 'super_employee';

  @override
  void dispose() {
    nameController.dispose();
    ageController.dispose();
    phoneController.dispose();
    passwordController.dispose();
    addressController.dispose();
    emailController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final ownerUid = FirebaseAuth.instance.currentUser?.uid;
    if (ownerUid == null) {
      Fluttertoast.showToast(msg: 'Not signed in');
      return;
    }

    setState(() => _saving = true);

    try {
      // ── Create Firebase Auth account via secondary app ────────
      // Owner stays signed in on the main app throughout
      final secondaryApp = await Firebase.initializeApp(
        name: 'secondaryApp_${DateTime.now().millisecondsSinceEpoch}',
        options: Firebase.app().options,
      );

      try {
        await FirebaseAuth.instanceFor(
          app: secondaryApp,
        ).createUserWithEmailAndPassword(
          email: emailController.text.trim(),
          password: passwordController.text,
        );
      } finally {
        await secondaryApp.delete();
      }

      // ── Save to Database ──────────────────────────────────────
      final employeeData = {
        'name': nameController.text.trim(),
        'email': emailController.text.trim(),
        'phone': phoneController.text.trim(),
        'age': ageController.text.trim(),
        'address': addressController.text.trim(),
        'password': passwordController.text,
        'role': _selectedRole,
        'permissions': {
          'manageEmployees': _isSuperEmployee && _permManageEmployees,
          'accessDeliverySettings':
              _isSuperEmployee && _permAccessDeliverySettings,
          'manageOrders': _isSuperEmployee && _permManageOrders,
        },
      };

      if (_isSuperEmployee) {
        await FirebaseDatabase.instance
            .ref('owners/$ownerUid/superEmployees')
            .push()
            .set(employeeData);
      } else {
        await FirebaseDatabase.instance
            .ref('owners/$ownerUid/employees')
            .push()
            .set(employeeData);
      }

      Fluttertoast.showToast(
        msg: _isSuperEmployee
            ? "Super Employee added successfully"
            : "Employee added successfully",
        toastLength: Toast.LENGTH_LONG,
        gravity: ToastGravity.BOTTOM,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      Fluttertoast.showToast(
        msg: "Failed to add employee: $e",
        toastLength: Toast.LENGTH_LONG,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDarkMode = themeProvider.isDarkMode;

    final textColor = isDarkMode ? Colors.white : Colors.black;
    final fieldFill = isDarkMode
        ? const Color(0xFF2B2929)
        : const Color(0xFFFFFFFF);
    final dialogBg = isDarkMode
        ? const Color(0xFF161515)
        : const Color(0xFFFFFFFF);
    final chipBg = isDarkMode
        ? const Color(0xFF2B2929)
        : const Color(0xFFF5F5F5);
    final subtitleColor = isDarkMode ? Colors.grey[400] : Colors.grey[600];

    return AlertDialog(
      backgroundColor: dialogBg,
      elevation: 10,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
      title: Row(
        children: [
          const CircleAvatar(
            backgroundColor: Colors.orange,
            child: Icon(Icons.person_add, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              "Create Employee",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 22,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 350,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ── Basic fields ───────────────────────────────
                _buildField(
                  controller: nameController,
                  label: "Name",
                  icon: Icons.person_outline,
                  fillColor: fieldFill,
                  textColor: textColor,
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Name required' : null,
                ),
                const SizedBox(height: 15),
                _buildField(
                  controller: emailController,
                  label: "Email",
                  icon: Icons.email_outlined,
                  fillColor: fieldFill,
                  textColor: textColor,
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) {
                    final s = v?.trim() ?? '';
                    if (s.isEmpty) return 'Email required';
                    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+').hasMatch(s)) {
                      return 'Invalid email';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 15),
                _buildField(
                  controller: ageController,
                  label: "Age",
                  icon: Icons.cake_outlined,
                  fillColor: fieldFill,
                  textColor: textColor,
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    final s = v?.trim() ?? '';
                    if (s.isEmpty) return 'Age required';
                    final n = int.tryParse(s);
                    if (n == null || n <= 0 || n > 120) return 'Invalid age';
                    return null;
                  },
                ),
                const SizedBox(height: 15),
                _buildField(
                  controller: phoneController,
                  label: "Phone",
                  icon: Icons.phone_outlined,
                  fillColor: fieldFill,
                  textColor: textColor,
                  keyboardType: TextInputType.phone,
                  validator: (v) => (v == null || v.trim().length < 7)
                      ? 'Invalid phone'
                      : null,
                ),
                const SizedBox(height: 15),
                _buildField(
                  controller: addressController,
                  label: "Address",
                  icon: Icons.location_on_outlined,
                  fillColor: fieldFill,
                  textColor: textColor,
                  maxLines: 2,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Address required'
                      : null,
                ),
                const SizedBox(height: 15),
                _buildField(
                  controller: passwordController,
                  label: "Password",
                  icon: Icons.lock_outline,
                  fillColor: fieldFill,
                  textColor: textColor,
                  obscureText: _obscurePassword,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: Colors.orange,
                    ),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                  validator: (v) {
                    final s = v ?? '';
                    if (s.length < 6) return 'Min 6 characters';
                    return null;
                  },
                ),
                const SizedBox(height: 15),

                // ── Role dropdown ──────────────────────────────
                DropdownButtonFormField<String>(
                  value: _selectedRole,
                  dropdownColor: fieldFill,
                  style: TextStyle(
                    color: textColor,
                    fontFamily: 'Poppins',
                    fontSize: 14,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Role',
                    labelStyle: TextStyle(
                      color: textColor.withValues(alpha: 0.7),
                    ),
                    prefixIcon: const Icon(
                      Icons.badge_outlined,
                      color: Colors.orange,
                    ),
                    filled: true,
                    fillColor: fieldFill,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'employee',
                      child: Text('Employee'),
                    ),
                    DropdownMenuItem(
                      value: 'super_employee',
                      child: Text('Super Employee'),
                    ),
                  ],
                  onChanged: (val) =>
                      setState(() => _selectedRole = val ?? 'employee'),
                ),

                // ── Permissions panel (super employee only) ────
                if (_isSuperEmployee) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: chipBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.orange.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.shield_outlined,
                              color: Colors.orange,
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Super Employee Permissions',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: textColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _buildPermissionTile(
                          icon: Icons.group_outlined,
                          label: 'Manage Employees',
                          subtitle: 'View & delete employee records',
                          value: _permManageEmployees,
                          textColor: textColor,
                          subtitleColor: subtitleColor,
                          onChanged: (v) =>
                              setState(() => _permManageEmployees = v),
                        ),
                        _buildPermissionTile(
                          icon: Icons.delivery_dining_outlined,
                          label: 'Access Delivery Settings',
                          subtitle: 'Edit delivery price & store location',
                          value: _permAccessDeliverySettings,
                          textColor: textColor,
                          subtitleColor: subtitleColor,
                          onChanged: (v) =>
                              setState(() => _permAccessDeliverySettings = v),
                        ),
                        _buildPermissionTile(
                          icon: Icons.receipt_long_outlined,
                          label: 'Manage Orders',
                          subtitle: 'Accept or reject incoming orders',
                          value: _permManageOrders,
                          textColor: textColor,
                          subtitleColor: subtitleColor,
                          onChanged: (v) =>
                              setState(() => _permManageOrders = v),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: Text(
            "Cancel",
            style: TextStyle(fontSize: 16, color: textColor),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.orange,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text("Save"),
        ),
      ],
    );
  }

  // ── Permission toggle tile ─────────────────────────────────
  Widget _buildPermissionTile({
    required IconData icon,
    required String label,
    required String subtitle,
    required bool value,
    required Color textColor,
    required Color? subtitleColor,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(icon, color: Colors.orange, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: textColor,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 10,
                    color: subtitleColor,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            activeColor: Colors.orange,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  // ── Text field builder (unchanged) ────────────────────────
  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required Color fillColor,
    required Color textColor,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    bool obscureText = false,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: obscureText ? 1 : maxLines,
      obscureText: obscureText,
      validator: validator,
      style: TextStyle(color: textColor),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: textColor.withValues(alpha: 0.7)),
        prefixIcon: Icon(icon, color: Colors.orange),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: fillColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────
//  Delivery Price Dialog  (owner only)
// ──────────────────────────────────────────────────────────────
class _DeliveryPriceDialog extends StatefulWidget {
  const _DeliveryPriceDialog();

  @override
  State<_DeliveryPriceDialog> createState() => _DeliveryPriceDialogState();
}

class _DeliveryPriceDialogState extends State<_DeliveryPriceDialog> {
  final _formKey = GlobalKey<FormState>();
  final _priceController = TextEditingController();
  bool _loading = true;
  bool _saving = false;

  DatabaseReference get _ref {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return FirebaseDatabase.instance.ref('owners/$uid/deliveryPricePerKm');
  }

  @override
  void initState() {
    super.initState();
    _loadCurrentPrice();
  }

  Future<void> _loadCurrentPrice() async {
    try {
      final snap = await _ref.get();
      if (snap.exists && snap.value != null) {
        _priceController.text = snap.value.toString();
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final price = double.parse(_priceController.text.trim());
      await _ref.set(price);
      Fluttertoast.showToast(
        msg: 'Delivery price updated: ₹${price.toStringAsFixed(2)}/km',
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      Fluttertoast.showToast(msg: 'Failed to save: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _priceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDarkMode = themeProvider.isDarkMode;
    final dialogBg = isDarkMode ? const Color(0xFF2B2929) : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black;
    final fillColor = isDarkMode
        ? const Color(0xFF3A3434)
        : const Color(0xFFF5F5F5);

    return AlertDialog(
      backgroundColor: dialogBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          const CircleAvatar(
            backgroundColor: Colors.orange,
            child: Icon(Icons.delivery_dining, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Delivery Price per KM',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
      content: _loading
          ? const SizedBox(
              height: 80,
              child: Center(child: CircularProgressIndicator()),
            )
          : Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Enter the charge (₹) per kilometre for delivery.',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      color: textColor.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _priceController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: TextStyle(color: textColor),
                    decoration: InputDecoration(
                      labelText: 'Price per KM (₹)',
                      labelStyle: TextStyle(
                        color: textColor.withValues(alpha: 0.7),
                      ),
                      prefixIcon: const Icon(
                        Icons.currency_rupee,
                        color: Colors.orange,
                      ),
                      filled: true,
                      fillColor: fillColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Please enter a price';
                      }
                      final n = double.tryParse(v.trim());
                      if (n == null || n <= 0) {
                        return 'Enter a valid positive number';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'e.g. entering 10 means ₹10 per km',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11,
                      color: Colors.orange,
                    ),
                  ),
                ],
              ),
            ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        if (!_loading)
          ElevatedButton(
            onPressed: _saving ? null : _save,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Text(
                    'Save',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
      ],
    );
  }
}

// ──────────────────────────────────────────────────────────────
//  View Employees Dialog  (unchanged)
// ──────────────────────────────────────────────────────────────
class ViewEmployees extends StatefulWidget {
  const ViewEmployees({super.key});

  @override
  State<ViewEmployees> createState() => _ViewEmployeesState();
}

class _ViewEmployeesState extends State<ViewEmployees> {
  Query? _db;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _error = 'Not signed in';
      return;
    }
    _db = FirebaseDatabase.instance.ref().child('owners/${user.uid}/employees');
  }

  Future<void> _deleteEmployee(String key) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete employee?'),
        content: const Text(
          'This removes the employee record. Their auth account '
          'must be removed separately from Firebase Console.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await _db!.ref.child(key).remove();
      Fluttertoast.showToast(msg: 'Employee deleted');
    } catch (e) {
      Fluttertoast.showToast(msg: 'Delete failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDarkMode = themeProvider.isDarkMode;

    final dialogBg = isDarkMode
        ? const Color(0xFF2B2929)
        : const Color(0xFFFFFFFF);
    final textColor = isDarkMode ? Colors.white : Colors.black;

    return AlertDialog(
      backgroundColor: dialogBg,
      elevation: 10,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          const CircleAvatar(
            backgroundColor: Colors.orange,
            child: Icon(Icons.person_2_outlined, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              "Show Employees",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 22,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        height: 350,
        width: 350,
        child: _error != null
            ? Center(
                child: Text(_error!, style: TextStyle(color: textColor)),
              )
            : StreamBuilder<DatabaseEvent>(
                stream: _db!.onValue,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        'Error: ${snapshot.error}',
                        style: TextStyle(color: textColor),
                      ),
                    );
                  }
                  if (!snapshot.hasData ||
                      snapshot.data!.snapshot.value == null) {
                    return Center(
                      child: Text(
                        "No employees",
                        style: TextStyle(color: textColor),
                      ),
                    );
                  }
                  final data = Map<dynamic, dynamic>.from(
                    snapshot.data!.snapshot.value as Map,
                  );
                  final entries = data.entries.toList();
                  return ListView.builder(
                    itemCount: entries.length,
                    itemBuilder: (context, index) {
                      final key = entries[index].key.toString();
                      final employee = Map<String, dynamic>.from(
                        entries[index].value as Map,
                      );
                      return _listItem(
                        rowKey: key,
                        employee: employee,
                        isDarkMode: isDarkMode,
                      );
                    },
                  );
                },
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Close"),
        ),
      ],
    );
  }

  Widget _listItem({
    required String rowKey,
    required Map employee,
    required bool isDarkMode,
  }) {
    final cardColor = isDarkMode
        ? const Color(0xFF3A3434)
        : const Color(0xFFFFFFFF);
    final textColor = isDarkMode ? Colors.white : Colors.black;
    final subtitleColor = isDarkMode ? Colors.grey[400] : Colors.grey[600];

    return Card(
      color: cardColor,
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: Colors.orange,
          child: Icon(Icons.person_2, color: Colors.white),
        ),
        title: Text(
          (employee['email'] ?? '').toString(),
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.bold,
            fontFamily: 'Poppins',
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              (employee['name'] ?? '').toString(),
              style: TextStyle(color: subtitleColor, fontFamily: 'Poppins'),
            ),
            Text(
              (employee['phone'] ?? '').toString(),
              style: TextStyle(color: subtitleColor, fontFamily: 'Poppins'),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  onPressed: () =>
                      Fluttertoast.showToast(msg: 'Edit coming soon'),
                  icon: const Icon(Icons.edit, color: Colors.blue),
                ),
                IconButton(
                  onPressed: () => _deleteEmployee(rowKey),
                  icon: const Icon(Icons.delete, color: Colors.red),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────
//  Edit Profile Field Dialog
// ──────────────────────────────────────────────────────────────
class _EditProfileDialog extends StatefulWidget {
  final String fieldKey;
  final String fieldLabel;
  final String currentValue;
  final bool isOwner;

  const _EditProfileDialog({
    required this.fieldKey,
    required this.fieldLabel,
    required this.currentValue,
    required this.isOwner,
  });

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  late TextEditingController _controller;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.currentValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final value = _controller.text.trim();
    if (value.isEmpty) return;

    setState(() => _saving = true);
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) throw Exception('Not signed in');

      final path = widget.isOwner ? 'owners/$uid' : 'employees/$uid';
      await FirebaseDatabase.instance
          .ref('$path/${widget.fieldKey}')
          .set(value);

      Fluttertoast.showToast(msg: '${widget.fieldLabel} updated');
      if (mounted) Navigator.pop(context);
    } catch (e) {
      Fluttertoast.showToast(msg: 'Failed to update: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDarkMode = themeProvider.isDarkMode;
    final dialogBg = isDarkMode ? const Color(0xFF2B2929) : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black;
    final fillColor = isDarkMode
        ? const Color(0xFF3A3434)
        : const Color(0xFFF5F5F5);

    return AlertDialog(
      backgroundColor: dialogBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          const CircleAvatar(
            backgroundColor: Colors.orange,
            child: Icon(Icons.edit, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Edit ${widget.fieldLabel}',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        style: TextStyle(color: textColor),
        keyboardType: widget.fieldKey == 'phone' || widget.fieldKey == 'age'
            ? TextInputType.phone
            : widget.fieldKey == 'email'
            ? TextInputType.emailAddress
            : TextInputType.text,
        maxLines: widget.fieldKey == 'address' ? 2 : 1,
        decoration: InputDecoration(
          labelText: widget.fieldLabel,
          labelStyle: TextStyle(color: textColor.withValues(alpha: 0.7)),
          prefixIcon: const Icon(Icons.edit_outlined, color: Colors.orange),
          filled: true,
          fillColor: fillColor,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: Text('Cancel', style: TextStyle(color: textColor)),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.orange,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : const Text(
                  'Save',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.bold,
                  ),
                ),
        ),
      ],
    );
  }
}

// ──────────────────────────────────────────────────────────────
//  Store Location Dialog  (owner only)
//  Saves to owners/{uid}/storeLatitude and storelongitude
//  Cart reads these as _storeLat / _storeLng
// ──────────────────────────────────────────────────────────────
// ──────────────────────────────────────────────────────────────
//  Store Location Dialog  (owner only)
//  Uses flutter_map + OpenStreetMap (free)
//  Saves: storeLatitude, storeLongitude, storeAddress
// ──────────────────────────────────────────────────────────────
class _StoreLocationDialog extends StatefulWidget {
  const _StoreLocationDialog();

  @override
  State<_StoreLocationDialog> createState() => _StoreLocationDialogState();
}

class _StoreLocationDialogState extends State<_StoreLocationDialog> {
  final _mapController = MapController();
  LatLng? _pickedLocation;
  String _resolvedAddress = '';
  bool _loading = true;
  bool _saving = false;
  bool _geocoding = false;

  static const _defaultCenter = LatLng(12.9716, 77.5946); // Bengaluru

  DatabaseReference get _ref {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return FirebaseDatabase.instance.ref('owner/$uid'); // ← fixed path
  }

  @override
  void initState() {
    super.initState();
    _loadCurrent();
  }

  Future<void> _loadCurrent() async {
    try {
      final snap = await _ref.get();
      if (snap.exists && snap.value is Map) {
        final data = Map<String, dynamic>.from(snap.value as Map);
        final lat = double.tryParse(data['storeLatitude']?.toString() ?? '');
        final lng = double.tryParse(data['storeLongitude']?.toString() ?? '');
        if (lat != null && lng != null) {
          _pickedLocation = LatLng(lat, lng);
        }
        _resolvedAddress = data['address']?.toString() ?? '';
      }
    } catch (_) {}
    if (mounted) {
      setState(() => _loading = false);
      if (_pickedLocation != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _mapController.move(_pickedLocation!, 15);
        });
      }
    }
  }

  Future<void> _reverseGeocode(LatLng point) async {
    setState(() => _geocoding = true);
    try {
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse'
        '?lat=${point.latitude}&lon=${point.longitude}'
        '&format=json',
      );
      final response = await http.get(
        url,
        headers: {'User-Agent': 'VmartOwnerApp/1.0'},
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final address = data['display_name'] as String?;
        if (address != null && mounted) {
          setState(() => _resolvedAddress = address);
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _geocoding = false);
  }

  Future<void> _save() async {
    if (_pickedLocation == null) {
      Fluttertoast.showToast(
        msg: 'Please tap the map to pick your store location',
      );
      return;
    }
    if (_resolvedAddress.isEmpty) {
      Fluttertoast.showToast(msg: 'Could not resolve address, try again');
      return;
    }

    setState(() => _saving = true);
    try {
      await _ref.update({
        'address': _resolvedAddress, // replaces existing address field
        'storeLatitude': _pickedLocation!.latitude,
        'storeLongitude': _pickedLocation!.longitude,
      });
      Fluttertoast.showToast(msg: 'Store location saved ✓');
      if (mounted) Navigator.pop(context);
    } catch (e) {
      Fluttertoast.showToast(msg: 'Failed to save: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDarkMode = themeProvider.isDarkMode;
    final dialogBg = isDarkMode ? const Color(0xFF2B2929) : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black;
    final subtitleColor = isDarkMode ? Colors.grey[400] : Colors.grey[600];
    final addressBg = isDarkMode
        ? const Color(0xFF3A3434)
        : const Color(0xFFF5F5F5);

    return Dialog(
      backgroundColor: dialogBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Title ──────────────────────────────────────────
            Row(
              children: [
                const CircleAvatar(
                  backgroundColor: Colors.orange,
                  child: Icon(
                    Icons.store_mall_directory_outlined,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Set Store Location',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: textColor,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close, color: textColor),
                ),
              ],
            ),
            const SizedBox(height: 8),

            Text(
              'Tap anywhere on the map to set your store location.',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                color: textColor.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 10),

            // ── Map ────────────────────────────────────────────
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                height: 280,
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: _pickedLocation ?? _defaultCenter,
                          initialZoom: 15,
                          onTap: (_, point) {
                            setState(() => _pickedLocation = point);
                            _reverseGeocode(point);
                          },
                        ),
                        children: [
                          TileLayer(
                            urlTemplate:
                                'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName: 'com.example.ownerside',
                          ),
                          if (_pickedLocation != null)
                            MarkerLayer(
                              markers: [
                                Marker(
                                  point: _pickedLocation!,
                                  width: 48,
                                  height: 48,
                                  child: const Icon(
                                    Icons.location_pin,
                                    color: Colors.orange,
                                    size: 48,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 12),

            // ── Resolved address chip (read-only, auto-filled) ─
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: addressBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  _geocoding
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.orange,
                          ),
                        )
                      : const Icon(
                          Icons.location_on_outlined,
                          color: Colors.orange,
                          size: 20,
                        ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _geocoding
                          ? 'Fetching address...'
                          : _resolvedAddress.isNotEmpty
                          ? _resolvedAddress
                          : 'Tap the map to get the address',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        color: _resolvedAddress.isEmpty && !_geocoding
                            ? subtitleColor
                            : textColor,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ── Actions ────────────────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: _saving ? null : () => Navigator.pop(context),
                  child: Text('Cancel', style: TextStyle(color: textColor)),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'Save',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.bold,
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
}
