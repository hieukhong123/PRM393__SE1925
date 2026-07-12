import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/app_user.dart';

/// Auth đơn giản: chỉ đăng nhập/đăng ký bằng Google.
/// Lần đầu đăng nhập = tự tạo tài khoản + hồ sơ Firestore (đăng ký).
/// Những lần sau = đăng nhập thẳng vào tài khoản đã có.
class AuthService {
  AuthService._internal();
  static final AuthService instance = AuthService._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Trả về null nếu người dùng bấm hủy hộp thoại chọn tài khoản Google.
  Future<UserCredential?> signInWithGoogle() async {
    final googleUser = await _googleSignIn.signIn();
    if (googleUser == null) return null;

    final googleAuth = await googleUser.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );

    final userCredential = await _auth.signInWithCredential(credential);
    final user = userCredential.user!;

    // Kiểm tra đã có hồ sơ Firestore chưa — nếu chưa thì đây là lần đăng ký đầu tiên
    final docRef = _db.collection('users').doc(user.uid);
    final doc = await docRef.get();
    if (!doc.exists) {
      final appUser = AppUser(
        uid: user.uid,
        email: user.email ?? '',
        username: user.displayName ?? 'NovaUser',
        photoUrl: user.photoURL,
        createdAt: DateTime.now(),
      );
      await docRef.set(appUser.toMap());
    }

    return userCredential;
  }

  Future<void> signOut() async {
    await _googleSignIn.signOut();
    await _auth.signOut();
  }

  // ---------------------------------------------------------------------
  // ĐĂNG KÝ bằng email/password (không OTP)
  // ---------------------------------------------------------------------
  Future<UserCredential> registerWithEmail({
    required String email,
    required String password,
    required String username,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final user = credential.user!;
    await user.updateDisplayName(username.trim());

    await _db.collection('users').doc(user.uid).set(
      AppUser(
        uid: user.uid,
        email: user.email ?? email.trim(),
        username: username.trim(),
        photoUrl: user.photoURL,
        createdAt: DateTime.now(),
      ).toMap(),
    );

    return credential;
  }

  // ---------------------------------------------------------------------
  // ĐĂNG NHẬP bằng email/password
  // ---------------------------------------------------------------------
  Future<UserCredential> loginWithEmail({
    required String email,
    required String password,
  }) {
    return _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
  }

  // ---------------------------------------------------------------------
  // QUÊN MẬT KHẨU — dùng cơ chế có sẵn của Firebase (gửi link đặt lại mật
  // khẩu qua email), KHÔNG cần OTP tự viết / Cloud Function.
  // ---------------------------------------------------------------------
  Future<void> sendPasswordResetEmail({required String email}) {
    return _auth.sendPasswordResetEmail(email: email.trim());
  }

  // ---------------------------------------------------------------------
  // HỒ SƠ NGƯỜI DÙNG — dùng cho Profile/Account Screen
  // ---------------------------------------------------------------------

  /// Đổi tên hiển thị: cập nhật cả FirebaseAuth và document Firestore
  /// `users/{uid}` để 2 nguồn dữ liệu luôn đồng bộ.
  Future<void> updateDisplayName(String newName) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Chưa đăng nhập.');

    final trimmedName = newName.trim();
    if (trimmedName.isEmpty) throw Exception('Tên hiển thị không được để trống.');

    await user.updateDisplayName(trimmedName);
    await _db.collection('users').doc(user.uid).update({'username': trimmedName});
  }

  /// Đổi mật khẩu an toàn: Firebase yêu cầu xác thực lại (reauthenticate)
  /// bằng mật khẩu hiện tại trước khi cho phép đổi sang mật khẩu mới,
  /// tránh trường hợp phiên đăng nhập cũ bị lợi dụng để chiếm tài khoản.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) {
      throw Exception('Chưa đăng nhập hoặc tài khoản không dùng email/mật khẩu.');
    }

    final credential = EmailAuthProvider.credential(
      email: user.email!,
      password: currentPassword,
    );
    await user.reauthenticateWithCredential(credential);
    await user.updatePassword(newPassword);
  }

  /// Dịch mã lỗi FirebaseAuthException sang tiếng Việt dễ hiểu cho UI.
  String mapAuthErrorCode(String code) {
    switch (code) {
      case 'email-already-in-use':
        return 'Email này đã được đăng ký.';
      case 'invalid-email':
        return 'Email không hợp lệ.';
      case 'weak-password':
        return 'Mật khẩu quá yếu (tối thiểu 6 ký tự).';
      case 'user-not-found':
        return 'Tài khoản không tồn tại.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email hoặc mật khẩu không đúng.';
      case 'user-disabled':
        return 'Tài khoản đã bị khóa.';
      case 'too-many-requests':
        return 'Bạn thử quá nhiều lần, vui lòng thử lại sau.';
      default:
        return 'Đã có lỗi xảy ra. Vui lòng thử lại.';
    }
  }
}
