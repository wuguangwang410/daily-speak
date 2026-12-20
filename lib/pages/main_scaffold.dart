/// 主框架：5 Tab 导航（首页/训练/诊断/成长/我的）
/// 对齐 PRD V3.0 §9.1 信息架构。
library;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import 'diagnosis_page.dart';
import 'growth_page.dart';
import 'home_page.dart';
import 'profile_page.dart';
import 'training_page.dart';

class MainScaffold extends StatefulWidget {
  const MainScaffold({super.key});

  @override
  State<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold> {
  int _index = 0;

  /// 训练页句柄：切入训练 Tab 时拉一次后端真实额度
  final GlobalKey<TrainingPageState> _trainingKey = GlobalKey<TrainingPageState>();

  /// 诊断页句柄：切入诊断 Tab 时重读归档刷新列表（IndexedStack 保活不重建）
  final GlobalKey<DiagnosisPageState> _diagKey = GlobalKey<DiagnosisPageState>();

  /// 首页句柄：切回首页 Tab 时重新拉取后端素材
  final GlobalKey<HomePageState> _homeKey = GlobalKey<HomePageState>();

  /// V3.1：页面内跳转 Tab 用（如诊断空态「去临场模拟」→ 训练 Tab）
  late final List<Widget> _pages = [
    HomePage(key: _homeKey),
    TrainingPage(key: _trainingKey),
    DiagnosisPage(key: _diagKey, onGoTraining: () => _setIndex(1), onGoGrowth: () => _setIndex(3)),
    const GrowthPage(),
    const ProfilePage(),
  ];

  void _setIndex(int i) {
    if (!mounted) return;
    if (i != _index) setState(() => _index = i);
    // 首页：切回时重新拉取后端素材，避免后台新增后停留在旧缓存
    if (i == 0) _homeKey.currentState?.refreshMaterials();
    // 训练 Tab：拉一次后端真实额度（不在 App 启动时就发请求）
    if (i == 1) _trainingKey.currentState?.refreshQuota();
    // 诊断 Tab：重读归档刷新列表，避免新归档停留在旧缓存
    if (i == 2) _diagKey.currentState?.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
        currentIndex: _index,
        onTap: _setIndex,
        iconSize: 21,
        selectedItemColor: AppColors.primaryDeep,
        unselectedItemColor: AppColors.textHint,
        selectedLabelStyle: const TextStyle(
            fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primaryDeep),
        unselectedLabelStyle:
            const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        showUnselectedLabels: true,
        items: const [
          BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home),
              label: '首页'),
          BottomNavigationBarItem(
              icon: Icon(Icons.mic_none),
              activeIcon: Icon(Icons.mic),
              label: '训练'),
          BottomNavigationBarItem(
              icon: Icon(Icons.radar_outlined),
              activeIcon: Icon(Icons.radar),
              label: '诊断'),
          BottomNavigationBarItem(
              icon: Icon(Icons.show_chart),
              activeIcon: Icon(Icons.insights),
              label: '成长'),
          BottomNavigationBarItem(
              icon: Icon(Icons.person_outline),
              activeIcon: Icon(Icons.person),
              label: '我的'),
        ],
      ),
    );
  }
}

