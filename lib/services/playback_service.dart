/// 本地录音回放服务：封装 audioplayers
/// 用途：录完试听自己的声音（对齐 PRD「录完可回听」）
///
/// 加固（懒加载）：AudioPlayer 实例改为首次真正使用时创建。
/// 原因：单例首次被触达（朗读页 initState）即在主线程创建 ExoPlayer，
/// 模拟器音频子系统不健全时会拖慢首帧。
library;

import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

class PlaybackService {
  PlaybackService._();
  static final PlaybackService instance = PlaybackService._();

  /// 懒加载：未真正播放/查询前不创建平台播放器
  AudioPlayer? _player;
  AudioPlayer get _p => _player ??= AudioPlayer();
  bool _inited = false;
  bool _listening = false;

  /// 当前播放进度
  final StreamController<Duration> _posCtrl = StreamController<Duration>.broadcast();
  Stream<Duration> get onPosition => _posCtrl.stream;

  /// 播放结束
  final StreamController<void> _doneCtrl = StreamController<void>.broadcast();
  Stream<void> get onComplete => _doneCtrl.stream;

  Future<void> _ensureInit() async {
    if (_inited) return;
    final p = _p;
    await p.setReleaseMode(ReleaseMode.stop);
    // 初始化平台调用成功后再置位；失败保持可重试，且监听只挂载一次。
    if (!_listening) {
      p.onPositionChanged.listen((d) {
        if (!_posCtrl.isClosed) _posCtrl.add(d);
      });
      p.onPlayerComplete.listen((_) {
        if (!_doneCtrl.isClosed) _doneCtrl.add(null);
      });
      _listening = true;
    }
    _inited = true;
  }

  Future<bool> playFile(String path) async {
    try {
      final p = _p;
      await _ensureInit();
      await p.stop();
      await p.play(DeviceFileSource(path));
      return true;
    } catch (e) {
      debugPrint('[PlaybackService] play failed: $e');
      return false;
    }
  }

  Future<void> pause() async {
    try {
      await _p.pause();
    } catch (_) {}
  }

  Future<void> resume() async {
    try {
      await _p.resume();
    } catch (_) {}
  }

  Future<void> stop() async {
    try {
      await _p.stop();
    } catch (_) {}
  }

  Future<Duration?> duration() async {
    try {
      return await _p.getDuration();
    } catch (_) {
      return null;
    }
  }

  Future<void> dispose() async {
    await _posCtrl.close();
    await _doneCtrl.close();
    // 关键：这里必须用 _player?，用 _p 会在销毁时反向创建实例
    await _player?.dispose();
    _player = null;
    _inited = false;
  }
}
