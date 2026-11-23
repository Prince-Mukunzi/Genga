import 'package:flutter/painting.dart' show VoidCallback;
import 'package:genga/core/database/database.dart';
import 'package:genga/shared/brands/account_brand.dart';
import 'package:url_launcher/url_launcher.dart';

Uri _ussdUri(String code) => Uri.parse('tel:${Uri.encodeComponent(code)}');

/// False on the simulator and on devices with no phone. Some iPhones still
/// say yes here and then refuse codes with * or #, which no API reports.
Future<bool> canDialUssd(String code) => canLaunchUrl(_ussdUri(code));

/// Returns false when the phone refused to open the dialer.
Future<bool> dialUssd(String code) async {
  if (!await canDialUssd(code)) return false;
  return launchUrl(_ussdUri(code));
}

VoidCallback? balanceDialerFor(Account account) {
  final brand = brandFor(account.accountType);
  final code = brand.balanceUssd ?? brand.ussdMenu;
  if (brand.kind != BrandKind.mobileMoney || code == null) return null;
  return () => dialUssd(code);
}

VoidCallback? mtnBalanceDialer(List<Account> accounts) {
  final mtn = accounts.where((a) => brandFor(a.accountType).id == 'mtn_momo');
  if (mtn.isEmpty) return null;
  return balanceDialerFor(mtn.first);
}

String localPhone(String phone) {
  var cleaned = phone.replaceAll(RegExp(r'[\s\-\(\)]'), '');
  if (cleaned.startsWith('+250')) {
    cleaned = '0${cleaned.substring(4)}';
  } else if (cleaned.startsWith('250') && cleaned.length == 12) {
    cleaned = '0${cleaned.substring(3)}';
  }
  return cleaned;
}

Future<void> sendMomo({required String phone, required double amount}) =>
    dialUssd('*182*1*1*${localPhone(phone)}*${amount.round()}#');
