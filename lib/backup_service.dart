import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

class BackupService {
  Future<bool> saveBackup(String json) async {
    final date = DateTime.now();
    final fileName =
        'dompetku-backup-${date.year}${date.month.toString().padLeft(2, '0')}${date.day.toString().padLeft(2, '0')}.json';
    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Simpan backup DompetKU',
      fileName: fileName,
      type: FileType.custom,
      allowedExtensions: const ['json'],
      bytes: Uint8List.fromList(utf8.encode(json)),
    );
    return path != null;
  }

  Future<String?> pickBackup() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['json'],
      allowMultiple: false,
      withData: true,
    );
    if (result == null) return null;
    final bytes = result.files.single.bytes;
    if (bytes == null) {
      throw StateError('File backup tidak dapat dibaca.');
    }
    return utf8.decode(bytes);
  }
}
