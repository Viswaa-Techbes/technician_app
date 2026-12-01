import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'api_service.dart';

class ShiftGpsData {
  final double lat;
  final double lng;
  final String address;
  final String timestamp;

  ShiftGpsData({
    required this.lat,
    required this.lng,
    required this.address,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'lat': lat,
        'lng': lng,
        'address': address,
        'timestamp': timestamp,
      };
}

class ShiftAttendanceHelper {
  static Future<ShiftGpsData> fetchCurrentGpsAndAddress() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Location services are disabled. Please enable GPS.');
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw Exception('Location permission denied.');
      }
    }
    if (permission == LocationPermission.deniedForever) {
      throw Exception('Location permissions are permanently denied.');
    }

    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 12),
      ),
    );

    String address = '${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}';
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=${pos.latitude}&lon=${pos.longitude}',
      );
      final res = await http
          .get(uri, headers: {'User-Agent': 'TechBesTechnicianApp/1.0'})
          .timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        final displayName = json['display_name']?.toString();
        if (displayName != null && displayName.isNotEmpty) {
          address = displayName;
        }
      }
    } catch (_) {
      // Fallback to lat/lng string
    }

    return ShiftGpsData(
      lat: pos.latitude,
      lng: pos.longitude,
      address: address,
      timestamp: DateTime.now().toIso8601String(),
    );
  }

  static Future<bool> captureAndSubmitShift({
    required BuildContext context,
    required WidgetRef ref,
    required bool isStarting,
  }) async {
    final picker = ImagePicker();
    final XFile? photo = await picker.pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.front,
      imageQuality: 75,
      maxWidth: 1024,
    );

    if (photo == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Live selfie is required to ${isStarting ? 'start' : 'end'} your shift.',
            ),
            backgroundColor: Colors.orange.shade800,
          ),
        );
      }
      return false;
    }

    if (!context.mounted) return false;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          content: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 20),
              Expanded(
                child: Text(
                  isStarting
                      ? 'Capturing GPS & starting shift...'
                      : 'Capturing GPS & ending shift...',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    try {
      final bytes = await photo.readAsBytes();
      final gps = await fetchCurrentGpsAndAddress();
      final api = ref.read(apiServiceProvider);

      final uploadedUrls = await api.uploadFiles([
        {
          'bytes': bytes,
          'name': 'shift_${isStarting ? 'login' : 'logout'}_${DateTime.now().millisecondsSinceEpoch}.jpg',
        }
      ]);

      if (uploadedUrls.isEmpty) {
        throw Exception('Selfie upload returned empty URL');
      }

      if (isStarting) {
        await api.markShiftLogin(
          selfieUrl: uploadedUrls.first,
          location: gps.toJson(),
        );
      } else {
        await api.markShiftLogout(
          selfieUrl: uploadedUrls.first,
          location: gps.toJson(),
        );
      }

      if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
      return true;
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Shift verification failed: $e'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
      return false;
    }
  }
}
