import 'package:blockcoop_mezo/core/app_config.dart';
import 'package:blockcoop_mezo/mobile/member_app.dart';
import 'package:blockcoop_mezo/web/admin_portal.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppConfig.load();

  if (kIsWeb) {
    runApp(const AdminPortal());
    return;
  }

  runApp(const MemberApp());
}
