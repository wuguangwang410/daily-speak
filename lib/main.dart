import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/app_theme.dart';
import 'pages/main_scaffold.dart';
import 'services/favorite_service.dart';
import 'services/profile_service.dart';
import 'services/tts_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 阅读/练习类 App 锁定竖屏，避免横屏布局错乱
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await FavoriteService.instance.init();
  await ProfileService.instance.init();
  await TtsService.instance.initPreference();
  runApp(const AISpeechMasterApp());
}

class AISpeechMasterApp extends StatelessWidget {
  const AISpeechMasterApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '每日一说',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const MainScaffold(),
    );
  }
}
