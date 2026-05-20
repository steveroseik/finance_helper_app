import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:uuid/uuid.dart';

final storageManagerProvider = Provider((ref) => StorageManagerService());

class StorageManagerService {
  Future<String> get _localPath async {
    final directory = await getApplicationDocumentsDirectory();
    final receiptDir = Directory('${directory.path}/receipts');
    if (!await receiptDir.exists()) {
      await receiptDir.create(recursive: true);
    }
    return receiptDir.path;
  }

  Future<String> compressAndSaveImage(String originalFilePath) async {
    final path = await _localPath;
    final filename = '${const Uuid().v4()}.jpg';
    final targetPath = '$path/$filename';

    final result = await FlutterImageCompress.compressAndGetFile(
      originalFilePath,
      targetPath,
      quality: 70,
      minWidth: 1200,
      minHeight: 1200,
    );

    if (result == null) {
      throw Exception('Image compression failed');
    }

    return targetPath;
  }

  Future<int> getDirectorySize() async {
    final path = await _localPath;
    final dir = Directory(path);
    int totalSize = 0;
    if (dir.existsSync()) {
      dir.listSync(recursive: true, followLinks: false).forEach((entity) {
        if (entity is File) {
          totalSize += entity.lengthSync();
        }
      });
    }
    return totalSize;
  }

  Future<void> clearAllReceipts() async {
    final path = await _localPath;
    final dir = Directory(path);
    if (dir.existsSync()) {
      for (var f in dir.listSync()) {
        f.deleteSync(recursive: true);
      }
    }
  }
}
