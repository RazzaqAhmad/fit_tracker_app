import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';

class ApiService {
  static const String baseUrl = 'http://192.168.1.14:3000';

  Future<String?> saveProfileWithImage({
    String? userId,
    required String name,
    required String age,
    required String weight,
    required String height,
    required String goal,
    XFile? image,
  }) async {
    try {
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/save-profile'),
      );

      if (userId != null && userId.isNotEmpty) {
        request.fields['userId'] = userId;
      }

      request.fields['fullName'] = name;
      request.fields['age'] = age;
      request.fields['weight'] = weight;
      request.fields['height'] = height;
      request.fields['fitnessGoal'] = goal;

      if (image != null) {
        final bytes = await image.readAsBytes();
        request.files.add(
          http.MultipartFile.fromBytes(
            'profileImage',
            bytes,
            filename: image.name,
            contentType: MediaType('image', 'jpeg'),
          ),
        );
      }

      var streamedResponse = await request.send().timeout(
        const Duration(seconds: 20),
      );
      var response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['userId'];
      }
    } catch (e) {
      debugPrint("Save Profile Error: $e");
    }
    return null;
  }

  Future<bool> updateProfileText({
    required String userId,
    required String name,
    required String age,
    required String weight,
    required String height,
    required String goal,
  }) async {
    try {
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/save-profile'),
      );

      request.fields['userId'] = userId;
      request.fields['fullName'] = name;
      request.fields['age'] = age;
      request.fields['weight'] = weight;
      request.fields['height'] = height;
      request.fields['fitnessGoal'] = goal;

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      print("Status Code: ${response.statusCode}");
      print("Response Body: ${response.body}");

      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Update Profile Error: $e");
      return false;
    }
  }

  Future<List<dynamic>> fetchWorkouts(String userId) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/workouts?userId=$userId'),
      );
      if (response.statusCode == 200) return jsonDecode(response.body);
    } catch (e) {
      debugPrint("Fetch Workouts Error: $e");
    }
    return [];
  }

  Future<bool> sendWorkout({
    required String userId,
    required String exercise,
    required int sets,
    required int reps,
    required int weight,
    required int duration,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/add-workout'),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "userId": userId,
          "exercise": exercise,
          "sets": sets,
          "reps": reps,
          "weight": weight,
          "duration": duration,
        }),
      );

      debugPrint("Status Code: ${response.statusCode}");
      debugPrint("Server Response: ${response.body}");

      return response.statusCode == 201 || response.statusCode == 200;
    } catch (e) {
      debugPrint("Send Workout Error: $e");
      return false;
    }
  }

  Future<String?> uploadProfileImage(XFile imageFile) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? userId = prefs.getString('user_id');
      if (userId == null) return null;

      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/save-profile'),
      );
      request.fields['userId'] = userId;

      final bytes = await imageFile.readAsBytes();
      request.files.add(
        http.MultipartFile.fromBytes(
          'profileImage',
          bytes,
          filename: imageFile.name,
          contentType: MediaType('image', 'jpeg'),
        ),
      );

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data['profile'] != null &&
            data['profile']['profileImage'] != null) {
          String imageName = data['profile']['profileImage'];
          print("Success! Image saved as: $imageName");
          return imageName;
        }
      } else {
        print("Server Error: ${response.body}");
      }
    } catch (e) {
      print("Upload Exception: $e");
    }
    return null;
  }

  Future<Map<String, dynamic>?> fetchUserProfile() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? userId = prefs.getString('user_id');

      if (userId == null) return null;

      final response = await http.get(
        Uri.parse('$baseUrl/get-profile?userId=$userId'),
      );
      print(response.statusCode);
      print(response.body);
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
    } catch (e) {
      debugPrint("Fetch Profile Error: $e");
    }
    return null;
  }
}
