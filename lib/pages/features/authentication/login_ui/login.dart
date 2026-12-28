import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:ownerside/pages/features/Order_page/order_backend/orders_backend.dart';
import 'package:ownerside/pages/features/Order_page/order_frontend/orderspage.dart';
import 'package:ownerside/pages/features/authentication/login_backend/login_backend.dart'
    show AuthService, AuthFailure;
import 'package:ownerside/pages/features/dashboardPage/dashBoard_front/dashboard.dart';
import 'package:ownerside/pages/features/profile_pages/settings_back_end/settings_back.dart'
    show UserSessionSingleton;
import 'package:ownerside/pages/sessions/user_session_provider.dart';
import 'package:ownerside/pages/themes/design_tokens.dart';
import 'package:provider/provider.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _authService = AuthService();
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool isOwnerSelected = true;
  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      final email = _emailController.text.trim();
      final password = _passwordController.text;

      bool allowed = false;
      bool employeeFree = true;
      String? foundOwnerUid;
      String? employeeUid;
      String detectedRole = 'employee';
      SuperEmployeePermissions permissions = SuperEmployeePermissions.none();

      if (isOwnerSelected) {
        // ── Owner login ──
        final snapshot = await FirebaseDatabase.instance.ref("owner").get();
        if (snapshot.exists) {
          Map owners = Map<String, dynamic>.from(snapshot.value as Map);
          for (var entry in owners.entries) {
            Map ownerData = Map<String, dynamic>.from(entry.value);
            if (ownerData["email"] == email) {
              allowed = true;
              foundOwnerUid = entry.key;
              detectedRole = 'owner';
              break;
            }
          }
        }
      } else {
        // ── Employee / Super Employee login ──
        final snapshot = await FirebaseDatabase.instance.ref("owners").get();
        if (snapshot.exists) {
          Map owners = Map<String, dynamic>.from(snapshot.value as Map);

          for (var ownerEntry in owners.entries) {
            String ownerUid = ownerEntry.key;
            Map ownerData = Map<String, dynamic>.from(ownerEntry.value);

            // 1️⃣ Check superEmployees FIRST
            if (ownerData["superEmployees"] != null) {
              Map superEmps = Map<String, dynamic>.from(
                ownerData["superEmployees"],
              );
              for (var emp in superEmps.entries) {
                Map employee = Map<String, dynamic>.from(emp.value);
                if (employee["email"] == email) {
                  allowed = true;
                  foundOwnerUid = ownerUid;
                  employeeUid = emp.key;
                  detectedRole = 'super_employee';
                  employeeFree = employee["isFree"] != false;

                  if (employee["permissions"] != null) {
                    permissions = SuperEmployeePermissions.fromMap(
                      Map<dynamic, dynamic>.from(employee["permissions"]),
                    );
                  }
                  break;
                }
              }
            }
            if (allowed) break;

            // 2️⃣ Check regular employees second
            if (ownerData["employees"] != null) {
              Map employees = Map<String, dynamic>.from(ownerData["employees"]);
              for (var emp in employees.entries) {
                Map employee = Map<String, dynamic>.from(emp.value);
                if (employee["email"] == email) {
                  allowed = true;
                  foundOwnerUid = ownerUid;
                  employeeUid = emp.key;
                  detectedRole = 'employee';
                  employeeFree = employee["isFree"] != false;
                  break;
                }
              }
            }
            if (allowed) break;
          }
        }
      }

      if (!allowed) throw AuthFailure("Selected role does not match account");

      final user = await _authService.signIn(email: email, password: password);

      if (user != null) {
        final providerSession = context.read<UserSession>();

        if (detectedRole == 'owner') {
          // ── Owner session ──
          UserSessionSingleton.instance.setOwner(user.uid);
          providerSession.setSession(
            role: UserRole.owner,
            isEmployeeFree: false,
            ownerUid: user.uid,
            detectedRole: 'owner',
          );
        } else {
          // ── Employee / Super Employee session ──
          UserSessionSingleton.instance.setEmployee(
            ownerUid: foundOwnerUid!,
            employeeKey: employeeUid!,
          );
          providerSession.setSession(
            role:
                detectedRole ==
                    'super_employee' // ← fixed
                ? UserRole.superEmployee
                : UserRole.employee,
            isEmployeeFree: employeeFree,
            ownerUid: foundOwnerUid,
            employeeKey: employeeUid,
            detectedRole: detectedRole,
            superPermissions: permissions,
          );
        }

        UserSessionSingleton.instance.role = detectedRole;

        debugPrint('✅ Logged in as: $detectedRole');
        debugPrint('   manageOrders: ${permissions.manageOrders}');
        debugPrint('   manageEmployees: ${permissions.manageEmployees}');

        if (!mounted) return;

        // ── Navigate based on role ──
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) {
              if (detectedRole == 'owner') {
                return const DashBoard_page();
              } else if (detectedRole == 'super_employee') {
                return OrderPage(
                  userRole: UserRole.superEmployee, // ← fixed
                  isEmployeeFree: employeeFree,
                );
              } else {
                return OrderPage(
                  userRole: UserRole.employee,
                  isEmployeeFree: employeeFree,
                );
              }
            },
          ),
        );
      }
    } on AuthFailure catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleForgotPassword() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Enter your email above first, then tap Forgot password.",
          ),
        ),
      );
      return;
    }
    try {
      await _authService.sendPasswordResetEmail(email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Password reset email sent. Check your inbox."),
          backgroundColor: Colors.green,
        ),
      );
    } on AuthFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: Colors.redAccent),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final tt = theme.textTheme;
    final isDark = theme.brightness == Brightness.dark;

    final primary = cs.primary;
    final accent = cs.secondary;

    final bgColor = theme.scaffoldBackgroundColor;
    final cardBg = theme.cardColor;
    final fieldFill = isDark ? const Color(0xFF2B2929) : Colors.white;
    final borderColor = isDark
        ? const Color(0xFF3A3A3A)
        : const Color(0xFFE5E7F0);

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Container(
                width: 380,
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 36,
                ),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: isDark
                          ? Colors.black.withOpacity(0.4)
                          : primary.withOpacity(0.08),
                      blurRadius: 40,
                      offset: const Offset(0, 15),
                    ),
                    BoxShadow(
                      color: Colors.black.withOpacity(isDark ? 0.2 : 0.04),
                      blurRadius: 20,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ── Logo ──
                      Center(
                        child: Container(
                          width: 78,
                          height: 78,
                          decoration: BoxDecoration(
                            color: kPrimary,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: accent.withOpacity(0.35),
                                blurRadius: 18,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.storefront_outlined,
                            size: 40,
                            color: Colors.white,
                          ),
                        ),
                      ),

                      const SizedBox(height: 22),

                      Center(
                        child: Text(
                          "Devi Krupa Mart",
                          style: tt.titleLarge?.copyWith(fontSize: 26),
                        ),
                      ),

                      const SizedBox(height: 4),

                      Center(
                        child: Text(
                          "Store Admin Panel",
                          style: tt.titleMedium?.copyWith(
                            color: primary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),

                      const SizedBox(height: 18),

                      Center(
                        child: Text(
                          "Welcome back! Please login to your account",
                          style: tt.bodySmall?.copyWith(fontSize: 13),
                          textAlign: TextAlign.center,
                        ),
                      ),

                      const SizedBox(height: 28),

                      // ── Owner / Employee toggle ──
                      Container(
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF2B2929)
                              : accent.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.all(4),
                        child: Row(
                          children: [
                            _buildToggleButton(
                              label: "Owner",
                              isSelected: isOwnerSelected,
                              primary: primary,
                              accent: accent,
                              isDark: isDark,
                              tt: tt,
                              onTap: () =>
                                  setState(() => isOwnerSelected = true),
                            ),
                            _buildToggleButton(
                              label: "Employee",
                              isSelected: !isOwnerSelected,
                              primary: primary,
                              accent: accent,
                              isDark: isDark,
                              tt: tt,
                              onTap: () =>
                                  setState(() => isOwnerSelected = false),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      _buildTextField(
                        controller: _emailController,
                        hint: "Email address",
                        icon: Icons.email_outlined,
                        keyboardType: TextInputType.emailAddress,
                        isDark: isDark,
                        fieldFill: fieldFill,
                        borderColor: borderColor,
                        accent: accent,
                        tt: tt,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty)
                            return "Please enter your email";
                          final emailRegex = RegExp(
                            r'^[\w.+-]+@[\w-]+\.[\w.-]+$',
                          );
                          if (!emailRegex.hasMatch(value.trim()))
                            return "Enter a valid email";
                          return null;
                        },
                      ),

                      const SizedBox(height: 14),

                      _buildTextField(
                        controller: _passwordController,
                        hint: "Password",
                        icon: Icons.lock_outline,
                        isPassword: true,
                        isDark: isDark,
                        fieldFill: fieldFill,
                        borderColor: borderColor,
                        accent: accent,
                        tt: tt,
                        validator: (value) {
                          if (value == null || value.isEmpty)
                            return "Please enter your password";
                          if (value.length < 6)
                            return "Password must be at least 6 characters";
                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      Align(
                        alignment: Alignment.centerRight,
                        child: GestureDetector(
                          onTap: _isLoading ? null : _handleForgotPassword,
                          child: Text(
                            "Forgot password?",
                            style: tt.bodySmall?.copyWith(
                              color: primary,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 22),

                      // ── Login button ──
                      SizedBox(
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _handleLogin,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primary,
                            foregroundColor: cs.onPrimary,
                            disabledBackgroundColor: primary.withOpacity(0.6),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2.5,
                                  ),
                                )
                              : Text(
                                  "Login",
                                  style: tt.titleMedium?.copyWith(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                        ),
                      ),

                      const SizedBox(height: 22),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToggleButton({
    required String label,
    required bool isSelected,
    required Color primary,
    required Color accent,
    required bool isDark,
    required TextTheme tt,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? primary : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: tt.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: isSelected
                  ? Colors.white
                  : (isDark ? Colors.grey[400] : Colors.grey[600]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    required bool isDark,
    required Color fieldFill,
    required Color borderColor,
    required Color accent,
    required TextTheme tt,
    bool isPassword = false,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: isPassword ? _obscurePassword : false,
      keyboardType: keyboardType,
      validator: validator,
      style: tt.bodyLarge?.copyWith(fontSize: 14),
      decoration: InputDecoration(
        prefixIcon: Icon(icon, color: Colors.grey[500], size: 20),
        suffixIcon: isPassword
            ? IconButton(
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: Colors.grey[500],
                  size: 20,
                ),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              )
            : null,
        hintText: hint,
        hintStyle: tt.bodySmall?.copyWith(fontSize: 14),
        filled: true,
        fillColor: fieldFill,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: borderColor, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Colors.redAccent, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
        ),
      ),
    );
  }
}
