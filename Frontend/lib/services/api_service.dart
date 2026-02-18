import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const String baseUrl = String.fromEnvironment(
  "BASE_URL",
  defaultValue: "http://127.0.0.1:8000/api/v1",
);

  static bool _isSuccessResponse(Map<String, dynamic> body) {
    return body['status'] == 'success';
  }

  static Map<String, dynamic>? _getData(Map<String, dynamic> body) {
    return body['data'] as Map<String, dynamic>?;
  }

  static String _getErrorMessage(Map<String, dynamic> body) {
    final error = body['error'];
    if (error is Map<String, dynamic>) {
      return error['message'] as String? ?? 'An error occurred';
    }
    return 'An error occurred';
  }

  /// Request OTP for phone number. Role: 'rider' or 'driver'.
  static Future<Map<String, dynamic>> requestOtp({
    required String phoneNumber,
    String role = 'rider',
  }) async {
    final url = Uri.parse("$baseUrl/auth/otp/");
    final response = await http.post(
      url,
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "phone_number": phoneNumber,
        "role": role,
      }),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode == 200 && _isSuccessResponse(body)) {
      return {"statusCode": response.statusCode, "body": body, "success": true};
    }
    return {
      "statusCode": response.statusCode,
      "body": body,
      "success": false,
      "message": _getErrorMessage(body),
    };
  }

  /// Login with phone number and OTP. Creates user if new.
  static Future<Map<String, dynamic>> login({
    required String phoneNumber,
    required String otp,
    String? deviceToken,
    String? password,
  }) async {
    final url = Uri.parse("$baseUrl/auth/login/");
    final payload = <String, dynamic>{
      "phone_number": phoneNumber,
      "otp": otp,
    };
    if (deviceToken != null) payload["device_token"] = deviceToken;
    if (password != null) payload["password"] = password;

    final response = await http.post(
      url,
      headers: {"Content-Type": "application/json"},
      body: jsonEncode(payload),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;

    if (response.statusCode == 200 && _isSuccessResponse(body)) {
      final data = _getData(body);
      if (data != null) {
        final token = data["token"] as String?;
        final refreshToken = data["refresh_token"] as String?;
        final user = data["user"];
        final prefs = await SharedPreferences.getInstance();
        if (token != null) await prefs.setString("token", token);
        if (refreshToken != null) await prefs.setString("refresh_token", refreshToken);
        if (user != null) await prefs.setString("user", jsonEncode(user));
      }
      return {"statusCode": response.statusCode, "body": body, "success": true};
    }
    return {
      "statusCode": response.statusCode,
      "body": body,
      "success": false,
      "message": _getErrorMessage(body),
    };
  }

  /// Refresh access token.
  static Future<Map<String, dynamic>> refreshToken() async {
    final prefs = await SharedPreferences.getInstance();
    final refreshToken = prefs.getString("refresh_token");
    if (refreshToken == null) {
      return {"statusCode": 400, "success": false, "message": "No refresh token"};
    }
    final url = Uri.parse("$baseUrl/auth/refresh/");
    final response = await http.post(
      url,
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"refresh_token": refreshToken}),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode == 200 && _isSuccessResponse(body)) {
      final data = _getData(body);
      if (data != null) {
        final token = data["token"] as String?;
        final newRefresh = data["refresh_token"] as String?;
        if (token != null) await prefs.setString("token", token);
        if (newRefresh != null) await prefs.setString("refresh_token", newRefresh);
      }
      return {"statusCode": response.statusCode, "body": body, "success": true};
    }
    return {
      "statusCode": response.statusCode,
      "body": body,
      "success": false,
      "message": _getErrorMessage(body),
    };
  }

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString("token");
  }

  static Future<Map<String, dynamic>?> getStoredUser() async {
    final prefs = await SharedPreferences.getInstance();
    final userJson = prefs.getString("user");
    if (userJson == null) return null;
    try {
      return jsonDecode(userJson) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// Update user profile (PATCH). Backend returns updated user in response data.
  static Future<Map<String, dynamic>> updateUser(Map<String, dynamic> updateData) async {
    final token = await getToken();
    if (token == null) {
      return {"statusCode": 401, "success": false, "message": "Not authenticated"};
    }
    final url = Uri.parse("$baseUrl/auth/update/");
    final response = await http.patch(
      url,
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: jsonEncode(updateData),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode == 200 && _isSuccessResponse(body)) {
      final data = body["data"];
      if (data != null && data is Map<String, dynamic>) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString("user", jsonEncode(data));
      }
      return {"statusCode": response.statusCode, "body": body, "success": true};
    }
    return {
      "statusCode": response.statusCode,
      "body": body,
      "success": false,
      "message": _getErrorMessage(body),
    };
  }

  /// Get profile: returns stored user (backend has no GET profile endpoint).
  static Future<Map<String, dynamic>> getProfile() async {
    final token = await getToken();
    if (token == null) {
      return {"statusCode": 401, "body": null, "message": "No token found"};
    }
    final user = await getStoredUser();
    return {"statusCode": 200, "body": user, "success": user != null};
  }

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove("token");
    await prefs.remove("refresh_token");
    await prefs.remove("user");
  }

  // --- Rider ---
  /// POST rider/locations/ — save favorite location.
  static Future<Map<String, dynamic>> saveFavoriteLocation({
    required String addressText,
    required double latitude,
    required double longitude,
  }) async {
    final token = await getToken();
    if (token == null) return {"statusCode": 401, "success": false, "message": "Not authenticated"};
    final url = Uri.parse("$baseUrl/rider/locations/");
    final response = await http.post(
      url,
      headers: {"Content-Type": "application/json", "Authorization": "Bearer $token"},
      body: jsonEncode({
        "address_text": addressText,
        "latitude": latitude,
        "longitude": longitude,
      }),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode == 201 && _isSuccessResponse(body)) {
      return {"statusCode": response.statusCode, "body": body, "success": true};
    }
    return {"statusCode": response.statusCode, "body": body, "success": false, "message": _getErrorMessage(body)};
  }

  /// GET rider/locations/all/
  static Future<Map<String, dynamic>> getFavoriteLocations() async {
    final token = await getToken();
    if (token == null) return {"statusCode": 401, "success": false, "message": "Not authenticated"};
    final url = Uri.parse("$baseUrl/rider/locations/all/");
    final response = await http.get(
      url,
      headers: {"Content-Type": "application/json", "Authorization": "Bearer $token"},
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode == 200 && _isSuccessResponse(body)) {
      return {"statusCode": response.statusCode, "body": body["data"], "success": true};
    }
    return {"statusCode": response.statusCode, "success": false, "message": _getErrorMessage(body)};
  }

  /// GET rider/nearby/ — query params: lng, lat, radius?, count?
  static Future<Map<String, dynamic>> getNearbyDrivers({
    required double lng,
    required double lat,
    int radius = 1000,
    int count = 10,
  }) async {
    final token = await getToken();
    if (token == null) return {"statusCode": 401, "success": false, "message": "Not authenticated"};
    final url = Uri.parse("$baseUrl/rider/nearby/").replace(queryParameters: {
      "lng": lng.toString(),
      "lat": lat.toString(),
      "radius": radius.toString(),
      "count": count.toString(),
    });
    final response = await http.get(
      url,
      headers: {"Content-Type": "application/json", "Authorization": "Bearer $token"},
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode == 200 && _isSuccessResponse(body)) {
      return {"statusCode": response.statusCode, "body": body["data"], "success": true};
    }
    return {"statusCode": response.statusCode, "success": false, "message": _getErrorMessage(body)};
  }

  // --- Driver ---
  /// POST driver/add/ — add/update driver location (lng, lat).
  static Future<Map<String, dynamic>> addDriverLocation({required double lng, required double lat}) async {
    final token = await getToken();
    if (token == null) return {"statusCode": 401, "success": false, "message": "Not authenticated"};
    final url = Uri.parse("$baseUrl/driver/add/");
    final response = await http.post(
      url,
      headers: {"Content-Type": "application/json", "Authorization": "Bearer $token"},
      body: jsonEncode({"lng": lng, "lat": lat}),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode == 200 && _isSuccessResponse(body)) {
      return {"statusCode": response.statusCode, "body": body, "success": true};
    }
    return {"statusCode": response.statusCode, "success": false, "message": _getErrorMessage(body)};
  }

  /// POST driver/update_location/
  static Future<Map<String, dynamic>> updateDriverLocation({required double lng, required double lat}) async {
    final token = await getToken();
    if (token == null) return {"statusCode": 401, "success": false, "message": "Not authenticated"};
    final url = Uri.parse("$baseUrl/driver/update_location/");
    final response = await http.post(
      url,
      headers: {"Content-Type": "application/json", "Authorization": "Bearer $token"},
      body: jsonEncode({"lng": lng, "lat": lat}),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode == 200 && _isSuccessResponse(body)) {
      return {"statusCode": response.statusCode, "body": body, "success": true};
    }
    return {"statusCode": response.statusCode, "success": false, "message": _getErrorMessage(body)};
  }

  /// DELETE driver/remove_driver/
  static Future<Map<String, dynamic>> removeDriver() async {
    final token = await getToken();
    if (token == null) return {"statusCode": 401, "success": false, "message": "Not authenticated"};
    final url = Uri.parse("$baseUrl/driver/remove_driver/");
    final response = await http.delete(
      url,
      headers: {"Content-Type": "application/json", "Authorization": "Bearer $token"},
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode == 200 && _isSuccessResponse(body)) {
      return {"statusCode": response.statusCode, "body": body, "success": true};
    }
    return {"statusCode": response.statusCode, "success": false, "message": _getErrorMessage(body)};
  }

  // --- Ride ---
  /// POST ride/ride-request/
  static Future<Map<String, dynamic>> rideRequest({
    required double pickupLat,
    required double pickupLong,
    required double destinationLat,
    required double destinationLong,
    String pickupAddress = '',
    String destinationAddress = '',
  }) async {
    final token = await getToken();
    if (token == null) return {"statusCode": 401, "success": false, "message": "Not authenticated"};
    final url = Uri.parse("$baseUrl/ride/ride-request/");
    final response = await http.post(
      url,
      headers: {"Content-Type": "application/json", "Authorization": "Bearer $token"},
      body: jsonEncode({
        "pickup_lat": pickupLat,
        "pickup_long": pickupLong,
        "destination_lat": destinationLat,
        "destination_long": destinationLong,
        "pickup_address": pickupAddress,
        "destination_address": destinationAddress,
      }),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode == 201 && _isSuccessResponse(body)) {
      return {"statusCode": response.statusCode, "body": body["data"], "success": true};
    }
    return {"statusCode": response.statusCode, "success": false, "message": _getErrorMessage(body)};
  }
}
