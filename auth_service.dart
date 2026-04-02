import 'package:shared_preferences/shared_preferences.dart';

class AuthService {
  static const String _emailKey = 'user_email';
  static const String _isLoggedInKey = 'is_logged_in';
  static const String _nameKey = 'user_name';
  static const String _passwordKey = 'user_password';
  static const String _phoneKey = 'user_phone';
  static const String _dateOfBirthKey = 'user_dob';
  static const String _genderKey = 'user_gender';
  static const String _addressKey = 'user_address';

  static Future<void> saveLogin(String email) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_isLoggedInKey, true);
    await prefs.setString(_emailKey, email);
  }

  static Future<void> saveUserProfile({
    required String name,
    required String email,
    required String password,
    String? phone,
    String? dateOfBirth,
    String? gender,
    String? address,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_nameKey, name);
    await prefs.setString(_emailKey, email);
    await prefs.setString(_passwordKey, password);
    if (phone != null) await prefs.setString(_phoneKey, phone);
    if (dateOfBirth != null) {
      await prefs.setString(_dateOfBirthKey, dateOfBirth);
    }
    if (gender != null) await prefs.setString(_genderKey, gender);
    if (address != null) await prefs.setString(_addressKey, address);
    await prefs.setBool(_isLoggedInKey, true);
  }

  static Future<Map<String, String?>> getUserProfile() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'name': prefs.getString(_nameKey),
      'email': prefs.getString(_emailKey),
      'password': prefs.getString(_passwordKey),
      'phone': prefs.getString(_phoneKey),
      'dateOfBirth': prefs.getString(_dateOfBirthKey),
      'gender': prefs.getString(_genderKey),
      'address': prefs.getString(_addressKey),
    };
  }

  static Future<void> updateUserProfile({
    String? name,
    String? phone,
    String? dateOfBirth,
    String? gender,
    String? address,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (name != null) await prefs.setString(_nameKey, name);
    if (phone != null) await prefs.setString(_phoneKey, phone);
    if (dateOfBirth != null) {
      await prefs.setString(_dateOfBirthKey, dateOfBirth);
    }
    if (gender != null) await prefs.setString(_genderKey, gender);
    if (address != null) await prefs.setString(_addressKey, address);
  }

  static Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_isLoggedInKey) ?? false;
  }

  static Future<String?> getEmail() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_emailKey);
  }

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_isLoggedInKey, false);
    await prefs.remove(_emailKey);
    await prefs.remove(_nameKey);
    await prefs.remove(_passwordKey);
    await prefs.remove(_phoneKey);
    await prefs.remove(_dateOfBirthKey);
    await prefs.remove(_genderKey);
    await prefs.remove(_addressKey);
  }
}
