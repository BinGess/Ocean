import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Local WAV container. The ASR protocol still receives headerless PCM16.
class VoiceWav {
  // Only remove recordings produced by this app in its own Documents directory.
  // Stored absolute paths may still contain the previous iOS container UUID.
  static Future<void> removeLocal(String? path) async {
    if (path == null || path.isEmpty) {
      return;
    }
    final name = path.split('/').last;
    if (!RegExp(r'^audio_(stream_)?[0-9]+[.]wav$').hasMatch(name)) {
      return;
    }
    try {
      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/$name');
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Storage may already have been reclaimed.
    }
  }

  static const bytesPerSecond = 32000;
  static Uint8List header(int length) {
    final data = ByteData(44);
    void tag(int offset, String name) =>
        data.buffer.asUint8List().setAll(offset, name.codeUnits);
    void word(int offset, int value) =>
        data.setUint32(offset, value, Endian.little);
    tag(0, 'RIFF');
    word(4, length + 36);
    tag(8, 'WAVEfmt ');
    word(16, 16);
    data.setUint16(20, 1, Endian.little);
    data.setUint16(22, 1, Endian.little);
    word(24, 16000);
    word(28, bytesPerSecond);
    data.setUint16(32, 2, Endian.little);
    data.setUint16(34, 16, Endian.little);
    tag(36, 'data');
    word(40, length);
    return data.buffer.asUint8List();
  }

  static Future<void> finish(File file) async {
    final writer = await file.open(mode: FileMode.writeOnlyAppend);
    try {
      final size = await writer.length();
      await writer.setPosition(0);
      await writer.writeFrom(header(size - 44));
    } finally {
      await writer.close();
    }
  }

  static Uint8List pcm(Uint8List bytes) {
    final data = ByteData.sublistView(bytes);
    if (bytes.length < 12 || data.getUint32(0) != 0x52494646) return bytes;
    for (int i = 12; i + 8 <= bytes.length;) {
      final size = data.getUint32(i + 4, Endian.little);
      if (data.getUint32(i) == 0x64617461 &&
          size > 0 &&
          i + 8 + size <= bytes.length) {
        return Uint8List.sublistView(bytes, i + 8, i + 8 + size);
      }
      i += 8 + size + (size % 2);
    }
    throw const FormatException('Invalid WAV');
  }

  static Future<bool> canTranscribe(String path) async {
    try {
      return await File(path).length() >= 44 + bytesPerSecond * 0.8;
    } on FileSystemException {
      return false;
    }
  }
}
