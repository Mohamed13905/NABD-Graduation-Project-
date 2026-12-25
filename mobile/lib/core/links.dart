import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'l10n/generated/app_localizations.dart';

/// Opens the phone's dialer. The number is always on the screen too, for devices without one.
Future<void> dial(String number) async {
  try {
    await launchUrl(Uri(scheme: 'tel', path: number.replaceAll(RegExp(r'[^+\d]'), '')));
  } on PlatformException {
    // No dialer.
  }
}

/// Opens an address in its own app, such as WhatsApp or Maps, or in the browser.
Future<void> openLink(BuildContext context, Uri link) async {
  final messenger = ScaffoldMessenger.of(context);
  final failed = L10n.of(context).linkFailed;
  var isOpen = false;
  try {
    isOpen = await launchUrl(link, mode: LaunchMode.externalApplication);
  } on PlatformException {
    // Nothing can open it.
  }
  if (!isOpen) messenger.showSnackBar(SnackBar(content: Text(failed)));
}

/// A WhatsApp chat with [phone]. WhatsApp needs the country code, so a local number is taken as Egyptian.
Uri whatsAppLink(String phone, String text) {
  final digits = phone.replaceAll(RegExp(r'\D'), '');
  final number = phone.trim().startsWith('+')
      ? digits
      : digits.startsWith('00')
      ? digits.substring(2)
      : digits.startsWith('0')
      ? '20${digits.substring(1)}'
      : digits;
  return Uri.https('wa.me', '/$number', {'text': text});
}

Uri mapLink(String place) => Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': place});
