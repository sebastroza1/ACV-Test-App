import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/user_profile.dart';

class UserProfileLocalDataSource {
  UserProfileLocalDataSource(this._sharedPreferences);

  static const String _profileKey = 'user_profile_v1';
  final SharedPreferences _sharedPreferences;

  Future<UserProfile?> getProfile() async {
    final String? payload = _sharedPreferences.getString(_profileKey);
    if (payload == null || payload.isEmpty) {
      return null;
    }

    final Map<String, dynamic> json = jsonDecode(payload) as Map<String, dynamic>;
    return UserProfile.fromJson(json);
  }

  Future<void> saveProfile(UserProfile profile) async {
    final String payload = jsonEncode(profile.toJson());
    await _sharedPreferences.setString(_profileKey, payload);
  }

  Future<bool> hasProfile() async => _sharedPreferences.containsKey(_profileKey);
}
