import 'dart:convert';

import 'package:flutter/services.dart';

import 'app_config.dart';

class ConfigLoader {
  const ConfigLoader();

  Future<AppConfig> load() async {
    final String raw = await rootBundle.loadString('assets/config/app_config.json');
    return AppConfig.fromJson(json.decode(raw) as Map<String, dynamic>);
  }
}
