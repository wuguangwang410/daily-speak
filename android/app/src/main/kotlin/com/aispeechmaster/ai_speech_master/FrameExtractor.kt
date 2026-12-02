package com.aispeechmaster.ai_speech_master

import android.content.Context
import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

/**
 * 视频抽帧（决策 D1：甲-1 原生 MediaMetadataRetriever，禁 ffmpeg / video_thumbnail）。
 * 通道名与 Dart 侧 VideoFrameExtractor 对应：daily_speak/frame_extractor。
 * 抽帧产物写 cacheDir/pose_frames/，分析后由 Dart 调 deleteFrames 删除（决策 D3）。
 */
class FrameExtractor(private val context: Context) {

    fun register(engine: FlutterEngine) {
        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, "daily_speak/frame_extractor")
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "extractFrames" -> {
                    val path = call.argument<String>("path")
                    val intervalMs = call.argument<Int>("intervalMs") ?: 200
                    if (path == null) {
                        result.error("BAD_ARGS", "path required", null)
                        return@setMethodCallHandler
                    }
                    // 抽帧（视频解码 + Bitmap 缩放 + JPEG 压缩写盘）是重负载，
                    // 必须放后台线程执行；留在主线程会阻塞 UI 线程触发 ANR（isn't responding）。
                    Thread {
                        try {
                            result.success(extractFrames(path, intervalMs))
                        } catch (e: Exception) {
                            result.error("EXTRACT_FAIL", e.message ?: "extract failed", null)
                        }
                    }.start()
                }
                "deleteFrames" -> {
                    val paths = call.argument<List<String>>("paths") ?: emptyList()
                    var deleted = 0
                    for (p in paths) {
                        val f = File(p)
                        if (f.exists() && f.delete()) deleted++
                    }
                    result.success(deleted)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun extractFrames(videoPath: String, intervalMs: Int): List<String> {
        val retriever = MediaMetadataRetriever()
        val outDir = File(context.cacheDir, "pose_frames").apply { if (!exists()) mkdirs() }
        val outPaths = mutableListOf<String>()
        try {
            retriever.setDataSource(videoPath)
            val durationMs =
                retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLong() ?: 0L
            if (durationMs <= 0) return emptyList()
            var t = 0L
            var index = 0
            while (t <= durationMs) {
                val frame: Bitmap? = retriever.getFrameAtTime(t * 1000, MediaMetadataRetriever.OPTION_CLOSEST)
                if (frame != null) {
                    // 长边缩到 640px 再写，精度足够且推理更快（文档 4.5 甲-1）
                    val scaled = scaleToMaxSide(frame, 640)
                    val f = File(outDir, "f${index++}.jpg")
                    FileOutputStream(f).use { scaled.compress(Bitmap.CompressFormat.JPEG, 85, it) }
                    outPaths.add(f.absolutePath)
                    if (scaled !== frame) scaled.recycle()
                    if (!frame.isRecycled) frame.recycle()
                }
                t += intervalMs.toLong()
            }
        } catch (e: Exception) {
            // 抽帧中断：返回已抽到的帧
        } finally {
            retriever.release()
        }
        return outPaths
    }

    private fun scaleToMaxSide(bmp: Bitmap, max: Int): Bitmap {
        val w = bmp.width
        val h = bmp.height
        val longSide = if (w > h) w else h
        if (longSide <= max) return bmp
        val scale = max.toFloat() / longSide
        val nw = (w * scale).toInt().coerceAtLeast(1)
        val nh = (h * scale).toInt().coerceAtLeast(1)
        return Bitmap.createScaledBitmap(bmp, nw, nh, true)
    }
}
