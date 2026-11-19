import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Launches the device's native Phone app directly for `tel:` numbers without
/// routing callers through the external web browser confirmation sheet.
class PhoneDialer {
  PhoneDialer._();

  /// Optional test hook to intercept outbound `tel:` launches in widget tests.
  @visibleForTesting
  static Future<bool> Function(Uri uri)? testLaunchOverride;

  /// Normalizes a raw phone number or `tel:` URI into a `tel:` [Uri].
  ///
  /// Preserves a leading `+` when present and strips spaces, hyphens, and
  /// parentheses. Returns `null` if no digits are found.
  static Uri? buildTelUri(String rawPhoneOrUri) {
    final trimmed = rawPhoneOrUri.trim();
    if (trimmed.isEmpty) return null;

    final withoutScheme = trimmed.toLowerCase().startsWith('tel:')
        ? trimmed.substring(4).trim()
        : trimmed;
    final hasLeadingPlus = withoutScheme.startsWith('+');
    final digits = withoutScheme.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return null;

    final dialString = hasLeadingPlus ? '+$digits' : digits;
    return Uri(scheme: 'tel', path: dialString);
  }

  /// Extracts a human-readable phone string for fallback copy feedback.
  static String formatDisplayNumber(String rawPhoneOrUri) {
    final trimmed = rawPhoneOrUri.trim();
    if (trimmed.toLowerCase().startsWith('tel:')) {
      return trimmed.substring(4).trim();
    }
    return trimmed;
  }

  /// Launches the device's Phone dialer directly for [rawPhoneOrUri].
  ///
  /// If the device has no dialer capability (e.g. a Wi-Fi tablet or simulator),
  /// shows a brief SnackBar with a Copy action instead of failing silently.
  static Future<bool> call(
    BuildContext context,
    String rawPhoneOrUri,
  ) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final uri = buildTelUri(rawPhoneOrUri);
    if (uri == null) return false;

    final display = formatDisplayNumber(rawPhoneOrUri);
    var launched = false;

    try {
      final override = testLaunchOverride;
      if (override != null) {
        launched = await override(uri);
      } else if (await canLaunchUrl(uri)) {
        launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {
      launched = false;
    }

    if (!launched && messenger != null) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text('Phone dialer unavailable. Copy $display to call.'),
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: 'Copy',
            onPressed: () {
              Clipboard.setData(ClipboardData(text: display));
            },
          ),
        ),
      );
    }

    return launched;
  }
}
