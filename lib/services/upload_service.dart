/// 上传服务：统一文件上传入口
/// MVP：直传后端接口；大并发阶段替换为「先传对象存储(OSS/COS/S3)再提交 key」，
/// 前端调用方签名不变，后端扩容无需改 App。
library;

import 'package:dio/dio.dart';

import '../api/api_client.dart';

class UploadService {
  UploadService._();

  /// 上传录音文件，返回后端保存的 key（文件标识）
  static Future<String> uploadAudio(String path) async {
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(path, filename: 'record.m4a'),
    });
    final res = await ApiClient.dio.post('/upload/audio', data: formData);
    final data = ApiClient.decode(res) as Map<String, dynamic>;
    return data['key'] as String;
  }

  /// ⚠️ 旧链路残留，当前无调用方：视频在端侧本地分析、不上传服务器。保留仅作历史参考，勿新接入。
  static Future<String> uploadVideo(String path) async {
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(path, filename: 'record.mp4'),
    });
    final res = await ApiClient.dio.post('/upload/video', data: formData);
    final data = ApiClient.decode(res) as Map<String, dynamic>;
    return data['key'] as String;
  }
}
