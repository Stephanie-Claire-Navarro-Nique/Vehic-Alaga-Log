import 'dart:async';
import 'dart:io';

import 'package:cloudinary_public/cloudinary_public.dart';
import 'package:image_picker/image_picker.dart';

import '../utils/app_constants.dart';
import '../utils/app_exception.dart';

/// Photo picking and uploading to Cloudinary (unsigned upload preset).
/// Firestore only stores the returned link in the `imageUrl` field.
class CloudinaryService {
  CloudinaryService({ImagePicker? picker, CloudinaryPublic? cloudinary})
      : _picker = picker ?? ImagePicker(),
        _cloudinary = cloudinary ??
            CloudinaryPublic(
              AppConstants.cloudinaryCloudName,
              AppConstants.cloudinaryUploadPreset,
              cache: false,
            );

  final ImagePicker _picker;
  final CloudinaryPublic _cloudinary;

  /// Opens the camera or gallery. Returns null if the owner cancels.
  Future<File?> pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 80,
      );
      if (picked == null) return null;
      return File(picked.path);
    } catch (_) {
      throw const AppException(
          'Could not open the photo picker. Please try again.');
    }
  }

  /// True when the phone can reach Cloudinary right now. Used to decide at
  /// once whether a photo can go up now or has to wait for the internet,
  /// instead of making the owner wait for an upload to time out.
  Future<bool> canReach() async {
    try {
      final found = await InternetAddress.lookup('api.cloudinary.com')
          .timeout(const Duration(seconds: 4));
      return found.isNotEmpty && found.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Uploads the photo and returns its secure link.
  Future<String> upload(File file) async {
    if (!AppConstants.cloudinaryConfigured) {
      throw const AppException(
        'Photos are not set up yet. Add your Cloudinary cloud name and '
        'upload preset in app_constants.dart.',
      );
    }
    try {
      final response = await _cloudinary
          .uploadFile(
            CloudinaryFile.fromFile(
              file.path,
              resourceType: CloudinaryResourceType.Image,
            ),
          )
          .timeout(const Duration(seconds: 30));
      return response.secureUrl;
    } on TimeoutException {
      throw const AppException(
          'The photo upload took too long. Check your internet and try again.');
    } catch (_) {
      throw const AppException(
        'Photo upload failed. Check your internet, cloud name and upload preset.',
      );
    }
  }
}
