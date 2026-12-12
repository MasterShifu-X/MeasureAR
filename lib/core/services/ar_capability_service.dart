import 'package:flutter/services.dart';
import 'package:measure_ar/features/measure/domain/measurement_models.dart';

class ArDiagnostics {
  final ArAvailabilityStatus availability;
  final String rawAvailabilityCode;
  final bool depthSupported;

  const ArDiagnostics({
    required this.availability,
    required this.rawAvailabilityCode,
    required this.depthSupported,
  });

  bool get canStartArSession =>
      availability == ArAvailabilityStatus.supportedInstalled;
}

/// Checks Google Play Services for AR availability and Depth API support
/// via the native Kotlin MethodChannel in MainActivity.
class ArCapabilityService {
  static const MethodChannel _channel =
      MethodChannel('com.measurear.measure_ar/arcore_check');

  Future<ArDiagnostics> checkDeviceCapabilities() async {
    String rawCode = 'UNKNOWN_ERROR';
    ArAvailabilityStatus status = ArAvailabilityStatus.unknown;
    bool depthSupported = false;

    try {
      rawCode =
          await _channel.invokeMethod<String>('checkArAvailability') ??
              'UNKNOWN_ERROR';
      status = _mapAvailability(rawCode);
    } on MissingPluginException {
      // Non-Android test environment fallback
      rawCode = 'TEST_UNAVAILABLE';
      status = ArAvailabilityStatus.unknown;
    } on PlatformException catch (e) {
      rawCode = e.code;
      status = ArAvailabilityStatus.unknown;
    }

    if (status == ArAvailabilityStatus.supportedInstalled) {
      try {
        depthSupported =
            await _channel.invokeMethod<bool>('checkDepthSupport') ?? false;
      } catch (_) {
        depthSupported = false;
      }
    }

    return ArDiagnostics(
      availability: status,
      rawAvailabilityCode: rawCode,
      depthSupported: depthSupported,
    );
  }

  Future<bool> requestArCoreInstall() async {
    try {
      final result = await _channel.invokeMethod<String>('requestArInstall');
      return result == 'INSTALLED';
    } catch (_) {
      return false;
    }
  }

  ArAvailabilityStatus _mapAvailability(String raw) {
    switch (raw) {
      case 'SUPPORTED_INSTALLED':
        return ArAvailabilityStatus.supportedInstalled;
      case 'SUPPORTED_NOT_INSTALLED':
        return ArAvailabilityStatus.supportedNeedsInstall;
      case 'SUPPORTED_APK_TOO_OLD':
        return ArAvailabilityStatus.supportedNeedsUpdate;
      case 'UNSUPPORTED_DEVICE_NOT_CAPABLE':
        return ArAvailabilityStatus.unsupported;
      default:
        return ArAvailabilityStatus.unknown;
    }
  }
}

