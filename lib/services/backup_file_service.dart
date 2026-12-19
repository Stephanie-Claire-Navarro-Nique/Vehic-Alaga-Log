import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../utils/app_exception.dart';

/// One file ready to be shared.
class ExportFile {
  const ExportFile(this.bytes, this.fileName, this.mimeType);
  final Uint8List bytes;
  final String fileName;
  final String mimeType;
}

/// Saving a file (through the phone's share sheet) and picking a file.
/// This is the only file that uses the share_plus and file_picker packages.
class BackupFileService {
  /// Opens the share sheet, where the owner can save the file to Google Drive,
  /// send it by email, or keep it in Downloads.
  Future<void> shareFile({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    String? subject,
  }) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: mimeType, name: fileName)],
          fileNameOverrides: [fileName],
          subject: subject,
        ),
      );
    } catch (_) {
      throw const AppException(
          'Could not open the share sheet. Please try again.');
    }
  }

  /// Shares several files in one share sheet.
  Future<void> shareFiles(List<ExportFile> files, {String? subject}) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [
            for (final f in files)
              XFile.fromData(f.bytes, mimeType: f.mimeType, name: f.fileName),
          ],
          fileNameOverrides: [for (final f in files) f.fileName],
          subject: subject,
        ),
      );
    } catch (_) {
      throw const AppException(
          'Could not open the share sheet. Please try again.');
    }
  }

  /// Lets the owner pick a file and returns its text, or null if cancelled.
  Future<String?> pickText() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return null;

      final bytes = result.files.single.bytes;
      if (bytes == null) {
        throw const AppException('Could not read that file.');
      }
      if (bytes.length > 20 * 1024 * 1024) {
        throw const AppException('That file is too big to be a backup.');
      }
      return utf8.decode(bytes);
    } on AppException {
      rethrow;
    } on FormatException {
      throw const AppException(
          'This is not a backup file. Choose a .json backup made by this app.');
    } catch (_) {
      throw const AppException(
          'Could not open the file picker. Please try again.');
    }
  }
}
