import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';
import '../models/user_model.dart';
import 'api_client.dart';

class AuthService {
  static const String _webGoogleClientId =
      '945642887266-r8svuer0s20m4isd4jjgu6m44jfnt55d.apps.googleusercontent.com';

  final _dio = ApiClient.instance.dio;
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    clientId: kIsWeb ? _webGoogleClientId : null,
    scopes: ['email', 'profile'],
  );

  Future<({String token, UserModel user})> login({
    required String email,
    required String password,
  }) async {
    final res = await _dio.post(ApiConfig.login, data: {
      'email': email,
      'password': password,
    });
    final token = res.data['token'] as String;
    final user = UserModel.fromJson(res.data['user'] as Map<String, dynamic>);
    await _saveToken(token);
    return (token: token, user: user);
  }

  Future<({String token, UserModel user})> loginWithGoogle() async {
    final account = await _googleSignIn.signIn();
    if (account == null) {
      throw Exception('Bạn đã hủy đăng nhập Google.');
    }
    final auth = await account.authentication;
    final res = await _dio.post(ApiConfig.googleLogin, data: {
      'idToken': auth.idToken,
      'email': account.email,
      'full_name': account.displayName ?? account.email.split('@').first,
      'avatar_url': account.photoUrl,
    });
    final token = res.data['token'] as String;
    final user = UserModel.fromJson(res.data['user'] as Map<String, dynamic>);
    await _saveToken(token);
    return (token: token, user: user);
  }

  Future<({String token, UserModel user})> register({
    required String fullName,
    required String email,
    required String password,
    String? phone,
  }) async {
    final res = await _dio.post(ApiConfig.register, data: {
      'full_name': fullName,
      'email': email,
      'password': password,
      if (phone != null && phone.isNotEmpty) 'phone': phone,
    });
    final token = res.data['token'] as String;
    final user = UserModel.fromJson(res.data['user'] as Map<String, dynamic>);
    await _saveToken(token);
    return (token: token, user: user);
  }

  Future<UserModel> getProfile() async {
    final res = await _dio.get(ApiConfig.profile);
    return UserModel.fromJson(res.data['user'] as Map<String, dynamic>);
  }

  Future<UserModel> updateProfile({
    required String fullName,
    String? phone,
    String? avatarPath,
  }) async {
    final formData = FormData.fromMap({
      'full_name': fullName,
      if (phone != null) 'phone': phone,
      if (avatarPath != null && avatarPath.isNotEmpty)
        'avatar': await MultipartFile.fromFile(avatarPath),
    });
    final res = await _dio.put(ApiConfig.profile, data: formData);
    return UserModel.fromJson(res.data['user'] as Map<String, dynamic>);
  }

  Future<void> _saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('jwt_token', token);
  }

  Future<String?> getSavedToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('jwt_token');
  }

  Future<void> logout() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('jwt_token');
  }
}
