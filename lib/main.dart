import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/app_theme.dart';
import 'pages/main_scaffold.dart';
import 'services/auth_service.dart';
import 'services/favorite_service.dart';
import 'services/iap_service.dart';
import 'services/profile_service.dart';
import 'services/quota_service.dart';
import 'services/sync_service.dart';
import 'services/tts_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 阅读/练习类 App 锁定竖屏，避免横屏布局错乱
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await FavoriteService.instance.init();
  await ProfileService.instance.init();
  await AuthService.instance.init();
  // iOS 内购：尽早订阅交易流，避免漏掉上次未完成的交易（Android 内部自动跳过）
  await IapService.instance.init();
  // 本地偏好先就绪，再启动远端读取；远端响应仅在会话一致且本地未再变更时应用。
  await TtsService.instance.initPreference();
  if (AuthService.instance.isLoggedIn) {
    // 会话恢复：后台拉取云端合并与账号偏好，不阻塞首屏
    SyncService.pull();
    AuthService.instance.pullPreference();
  }
  // 后台拉取权威会员态与当日额度（游客按设备标识），不阻塞首屏；失败保留本地兜底值
  QuotaService.refresh();
  runApp(const AISpeechMasterApp());
}

class AISpeechMasterApp extends StatelessWidget {
  const AISpeechMasterApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '禾风每日一说',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const MainScaffold(),
    );
  }
}
