class UserModel {
  final String id;
  final String? email;
  final String? name;
  final String? phone;
  final String? avatarUrl;

  const UserModel({
    required this.id,
    this.email,
    this.name,
    this.phone,
    this.avatarUrl,
  });

  factory UserModel.fromProfile({
    required String id,
    String? email,
    Map<String, dynamic>? profile,
  }) {
    return UserModel(
      id:        id,
      email:     email,
      name:      profile?['name']       as String?,
      phone:     profile?['phone']      as String?,
      avatarUrl: profile?['avatar_url'] as String?,
    );
  }

  static const UserModel empty = UserModel(id: '');
  bool get isEmpty => id.isEmpty;
  bool get isNotEmpty => id.isNotEmpty;

  UserModel copyWith({
    String? email,
    String? name,
    String? phone,
    String? avatarUrl,
  }) {
    return UserModel(
      id:        id,
      email:     email     ?? this.email,
      name:      name      ?? this.name,
      phone:     phone     ?? this.phone,
      avatarUrl: avatarUrl ?? this.avatarUrl,
    );
  }
}
