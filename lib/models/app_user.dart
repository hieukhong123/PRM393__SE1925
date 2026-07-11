class AppUser {
  final String uid;
  final String email;
  final String username;
  final String? photoUrl;
  final String role; // 'user' | 'artist' | 'admin'
  final DateTime createdAt;

  AppUser({
    required this.uid,
    required this.email,
    required this.username,
    this.photoUrl,
    this.role = 'user',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'username': username,
      'photoUrl': photoUrl,
      'role': role,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory AppUser.fromMap(Map<String, dynamic> map) {
    return AppUser(
      uid: map['uid'] as String,
      email: map['email'] as String,
      username: map['username'] as String,
      photoUrl: map['photoUrl'] as String?,
      role: (map['role'] as String?) ?? 'user',
      createdAt: DateTime.tryParse(map['createdAt'] ?? '') ?? DateTime.now(),
    );
  }
}
