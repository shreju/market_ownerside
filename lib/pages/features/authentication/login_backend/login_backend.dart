import 'package:firebase_auth/firebase_auth.dart';

/// Handles all Firebase email/password authentication.
/// Keeps auth logic out of UI files.
class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Stream that emits the current user (or null when signed out).
  /// Useful for showing login vs home screen automatically.
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Currently signed-in user, or null.
  User? get currentUser => _auth.currentUser;

  /// Sign in with email and password.
  /// Returns the signed-in [User] on success.
  /// Throws [AuthFailure] with a user-friendly message on failure.
  Future<User?> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final result = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return result.user;
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapSignInError(e.code));
    } catch (_) {
      throw AuthFailure("Something went wrong. Please try again.");
    }
  }

  /// Create a new account with email and password.
  Future<User?> signUp({
    required String email,
    required String password,
  }) async {
    try {
      final result = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return result.user;
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapSignUpError(e.code));
    } catch (_) {
      throw AuthFailure("Something went wrong. Please try again.");
    }
  }

  /// Send a password reset email.
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapResetError(e.code));
    } catch (_) {
      throw AuthFailure("Could not send reset email. Try again.");
    }
  }

  /// Sign out.
  Future<void> signOut() async {
    await _auth.signOut();
  }

  // ---- Error message mapping ----

  String _mapSignInError(String code) {
    switch (code) {
      case 'invalid-email':
        return "That email address doesn't look right.";
      case 'user-disabled':
        return "This account has been disabled.";
      case 'user-not-found':
        return "No account found with this email.";
      case 'wrong-password':
      case 'invalid-credential':
        return "Incorrect email or password.";
      case 'too-many-requests':
        return "Too many attempts. Please try again later.";
      case 'network-request-failed':
        return "Network error. Check your connection.";
      default:
        return "Login failed. Please try again.";
    }
  }

  String _mapSignUpError(String code) {
    switch (code) {
      case 'email-already-in-use':
        return "An account already exists with this email.";
      case 'invalid-email':
        return "That email address doesn't look right.";
      case 'weak-password':
        return "Password is too weak (use at least 6 characters).";
      case 'operation-not-allowed':
        return "Email/password sign-up is disabled.";
      case 'network-request-failed':
        return "Network error. Check your connection.";
      default:
        return "Could not create account. Please try again.";
    }
  }

  String _mapResetError(String code) {
    switch (code) {
      case 'invalid-email':
        return "That email address doesn't look right.";
      case 'user-not-found':
        return "No account found with this email.";
      default:
        return "Could not send reset email. Try again.";
    }
  }
}

/// Thrown by [AuthService] with a user-friendly message.
class AuthFailure implements Exception {
  final String message;
  AuthFailure(this.message);

  @override
  String toString() => message;
}
