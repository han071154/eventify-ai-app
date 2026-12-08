import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';
import '../models/user_model.dart';
import 'api_client.dart';

class AuthService {
  final _dio = ApiClient.instance.dio;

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
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('jwt_token');
  }
}
