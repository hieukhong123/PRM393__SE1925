import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/app_user.dart';
import '../utils/profile_validators.dart';

/// Auth đơn giản: chỉ đăng nhập/đăng ký bằng Google.
/// Lần đầu đăng nhập = tự tạo tài khoản + hồ sơ Firestore (đăng ký).
/// Những lần sau = đăng nhập thẳng vào tài khoản đã có.
class AuthService {
  AuthService._internal();
  static final AuthService instance = AuthService._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Loads the Firestore profile for [uid], or the current signed-in user.
  Future<AppUser?> fetchAppUser([String? uid]) async {
    final id = uid ?? _auth.currentUser?.uid;
    if (id == null) return null;

    final doc = await _db.collection('users').doc(id).get();
    if (!doc.exists || doc.data() == null) return null;

    final data = doc.data()!;
    // Ensure uid is present even if older docs omit it.
    data.putIfAbsent('uid', () => id);
    return AppUser.fromMap(data);
  }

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
      final now = DateTime.now();
      final appUser = AppUser(
        uid: user.uid,
        email: user.email ?? '',
        username: user.displayName ?? 'NovaUser',
        photoUrl: user.photoURL,
        createdAt: now,
        lastLoginAt: now,
      );
      await docRef.set(appUser.toMap());
    } else {
      await touchLastLogin(user.uid);
    }

    return userCredential;
  }

  Future<void> signOut() async {
    await _googleSignIn.signOut();
    await _auth.signOut();
  }

  /// Updates [lastLoginAt] on the signed-in user's Firestore profile.
  Future<void> touchLastLogin([String? uid]) async {
    final id = uid ?? _auth.currentUser?.uid;
    if (id == null) return;
    try {
      await _db.collection('users').doc(id).update({
        'lastLoginAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Doc may be missing on edge cases; ignore to not block login.
    }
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

    final now = DateTime.now();
    await _db.collection('users').doc(user.uid).set(
      AppUser(
        uid: user.uid,
        email: user.email ?? email.trim(),
        username: username.trim(),
        photoUrl: user.photoURL,
        createdAt: now,
        lastLoginAt: now,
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
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await touchLastLogin(credential.user?.uid);
    return credential;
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
    await updateProfile(displayName: newName);
  }

  /// Cập nhật hồ sơ: tên hiển thị + PII (không đụng role / isBanned).
  Future<void> updateProfile({
    required String displayName,
    String? gender,
    String? phone,
    DateTime? dateOfBirth,
    String? country,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Chưa đăng nhập.');

    final errors = ProfileValidators.validate(
      displayName: displayName,
      gender: gender,
      phone: phone,
      dateOfBirth: dateOfBirth,
      country: country,
      requireDisplayName: true,
    );
    if (errors.isNotEmpty) {
      throw Exception(errors.first.message);
    }

    final trimmedName = displayName.trim();
    final g = gender?.trim() ?? '';
    final p = ProfileValidators.normalizePhone(phone);
    final c = country?.trim() ?? '';

    await user.updateDisplayName(trimmedName);
    await _db.collection('users').doc(user.uid).update({
      'username': trimmedName,
      'gender': g.isEmpty ? FieldValue.delete() : g,
      'phone': (p == null || p.isEmpty) ? FieldValue.delete() : p,
      'dateOfBirth': dateOfBirth == null
          ? FieldValue.delete()
          : dateOfBirth.toIso8601String(),
      'country': c.isEmpty ? FieldValue.delete() : c,
    });
  }

  /// Upload avatar lên Storage rồi đồng bộ Auth + Firestore `photoUrl`.
  Future<String> updateAvatar(
    File file, {
    String? mimeType,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Chưa đăng nhập.');

    late final List<int> bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (_) {
      throw Exception('Không đọc được ảnh từ máy. Thử chọn lại ảnh.');
    }

    final avatarError = ProfileValidators.validateAvatar(
      path: file.path,
      sizeBytes: bytes.length,
      mimeType: mimeType,
    );
    if (avatarError != null) throw Exception(avatarError.message);

    final ext = ProfileValidators.avatarExtension(
      path: file.path,
      mimeType: mimeType,
    );
    final contentType = ProfileValidators.avatarContentType(ext);

    final ref = _storage.ref().child('users/${user.uid}/avatar.$ext');
    try {
      final snapshot = await ref.putData(
        Uint8List.fromList(bytes),
        SettableMetadata(contentType: contentType),
      );
      final url = await snapshot.ref.getDownloadURL();

      await user.updatePhotoURL(url);
      await _db.collection('users').doc(user.uid).update({'photoUrl': url});
      return url;
    } on FirebaseException catch (e) {
      if (e.code == 'object-not-found' ||
          e.code == 'unauthorized' ||
          e.code == 'retry-limit-exceeded' ||
          e.code == 'bucket-not-found') {
        throw Exception(
          'Chưa bật Firebase Storage trên project. '
          'Vào Firebase Console → Storage → Get Started, '
          'rồi chạy: firebase deploy --only storage',
        );
      }
      throw Exception('Upload ảnh thất bại: ${e.message ?? e.code}');
    }
  }

  /// Cập nhật thông tin cá nhân trên Firestore (không đụng role / isBanned).
  Future<void> updatePersonalInfo({
    String? gender,
    String? phone,
    DateTime? dateOfBirth,
    String? country,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Chưa đăng nhập.');

    final g = gender?.trim() ?? '';
    final p = ProfileValidators.normalizePhone(phone);
    final c = country?.trim() ?? '';

    await _db.collection('users').doc(user.uid).update({
      'gender': g.isEmpty ? FieldValue.delete() : g,
      'phone': (p == null || p.isEmpty) ? FieldValue.delete() : p,
      'dateOfBirth': dateOfBirth == null
          ? FieldValue.delete()
          : dateOfBirth.toIso8601String(),
      'country': c.isEmpty ? FieldValue.delete() : c,
    });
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
