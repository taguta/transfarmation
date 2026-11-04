import 'package:geolocator/geolocator.dart';

/// A position read from the phone, or the reason it could not be read.
class DeviceLocationResult {
  final double? latitude;
  final double? longitude;
  final double? accuracyMetres;
  final String? problem;

  const DeviceLocationResult.found(this.latitude, this.longitude, this.accuracyMetres)
      : problem = null;
  const DeviceLocationResult.failed(this.problem)
      : latitude = null,
        longitude = null,
        accuracyMetres = null;

  bool get isFound => problem == null;
}

/// Reads the phone's current position once, asking for permission if needed.
/// Never throws: a problem comes back as plain words the farmer can act on.
Future<DeviceLocationResult> readDeviceLocation() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return const DeviceLocationResult.failed(
        'Location is switched off on this phone. Turn it on and try again.',
      );
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      return const DeviceLocationResult.failed(
        'Location permission was not given, so the farm location was not saved.',
      );
    }
    if (permission == LocationPermission.deniedForever) {
      return const DeviceLocationResult.failed(
        'Location is blocked for this app. Allow it in the phone settings to save the farm location.',
      );
    }
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
    return DeviceLocationResult.found(p.latitude, p.longitude, p.accuracy);
  } catch (_) {
    return const DeviceLocationResult.failed(
      'Could not read the location. Move to an open area and try again.',
    );
  }
}
