import 'dart:io';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import '../../core/errors/app_exceptions.dart';

class MediaProcessor {
  /// Merges a video stream with a companion audio stream into a final MP4 file.
  /// Uses argument arrays (safe against special characters) and lossless stream copy where compatible.
  Future<File> mergeVideoAudio({
    required String videoPath,
    required String audioPath,
    required String outputPath,
  }) async {
    final videoFile = File(videoPath);
    final audioFile = File(audioPath);

    if (!await videoFile.exists()) {
      throw MediaProcessingException('Video file not found at: $videoPath');
    }
    if (!await audioFile.exists()) {
      throw MediaProcessingException('Audio file not found at: $audioPath');
    }

    final outputFile = File(outputPath);
    if (await outputFile.exists()) {
      await outputFile.delete();
    }

    final isMp4Output = outputPath.toLowerCase().endsWith('.mp4') ||
        outputPath.toLowerCase().endsWith('.m4v');
    final isAudioCopyCompatible = audioPath.toLowerCase().endsWith('.m4a') ||
        audioPath.toLowerCase().endsWith('.aac') ||
        (!isMp4Output && audioPath.toLowerCase().endsWith('.opus'));

    final args = <String>[
      '-y',
      '-i',
      videoPath,
      '-i',
      audioPath,
      '-c:v',
      'copy',
      '-c:a',
      isAudioCopyCompatible ? 'copy' : (isMp4Output ? 'aac' : 'copy'),
      if (isMp4Output) ...['-movflags', '+faststart'],
      outputPath,
    ];

    try {
      final session = await FFmpegKit.executeWithArguments(args);
      final returnCode = await session.getReturnCode();

      if (ReturnCode.isSuccess(returnCode)) {
        try {
          if (await videoFile.exists()) await videoFile.delete();
          if (await audioFile.exists()) await audioFile.delete();
        } catch (_) {}

        return outputFile;
      } else {
        final logs = await session.getAllLogsAsString();
        throw MediaProcessingException(
          'FFmpeg merge failed with code: ${returnCode?.getValue()}',
          logs,
        );
      }
    } catch (e) {
      if (e is MediaProcessingException) rethrow;
      throw MediaProcessingException('FFmpeg execution error: $e');
    }
  }

  /// Converts an audio or video file to MP3 with specified bitrate.
  Future<File> convertToAudio({
    required String inputPath,
    required String outputPath,
    int bitrateKbps = 320,
  }) async {
    final inputFile = File(inputPath);
    if (!await inputFile.exists()) {
      throw MediaProcessingException('Source file not found at: $inputPath');
    }

    final outputFile = File(outputPath);
    if (await outputFile.exists()) {
      await outputFile.delete();
    }

    final args = <String>[
      '-y',
      '-i',
      inputPath,
      '-vn',
      '-b:a',
      '${bitrateKbps}k',
      outputPath,
    ];

    try {
      final session = await FFmpegKit.executeWithArguments(args);
      final returnCode = await session.getReturnCode();

      if (ReturnCode.isSuccess(returnCode)) {
        return outputFile;
      } else {
        final logs = await session.getAllLogsAsString();
        throw MediaProcessingException(
          'Audio conversion failed with code: ${returnCode?.getValue()}',
          logs,
        );
      }
    } catch (e) {
      if (e is MediaProcessingException) rethrow;
      throw MediaProcessingException('FFmpeg execution error: $e');
    }
  }

  /// Validates that a media file exists and has non-zero size.
  Future<bool> validateMediaFile(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) return false;
    final length = await file.length();
    return length > 1024;
  }
}
