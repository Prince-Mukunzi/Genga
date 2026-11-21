import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _channel = MethodChannel('genga/app_icon');

enum AppIconVariant {
  twilight('Twilight', null),
  midnight('Midnight', 'AppIcon-Midnight'),
  daylight('Daylight', 'AppIcon-Daylight'),
  volt('Volt', 'AppIcon-Volt'),
  ocean('Ocean', 'AppIcon-Ocean');

  final String label;
  final String? iosName;

  const AppIconVariant(this.label, this.iosName);

  String get preview => 'assets/images/app_icons/$name.png';
}

/// Null when the platform has no alternate icons (Android, for now).
Future<AppIconVariant?> readAppIcon() async {
  try {
    final raw = await _channel.invokeMethod<String>('current');
    return AppIconVariant.values.firstWhere(
      (v) => v.iosName == raw,
      orElse: () => AppIconVariant.twilight,
    );
  } on MissingPluginException {
    return null;
  }
}

Future<void> setAppIcon(AppIconVariant variant) =>
    _channel.invokeMethod<void>('set', variant.iosName);

final appIconProvider = FutureProvider.autoDispose<AppIconVariant?>(
  (ref) => readAppIcon(),
);
