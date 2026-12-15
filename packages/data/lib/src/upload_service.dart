import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// Photo uploads (CNIC, driving licence) to Cloudinary's free tier, with an unsigned upload preset.
///
/// One-time setup (see README):
/// 1. Make a free account at cloudinary.com and copy the **cloud name** from the dashboard.
/// 2. Settings → Upload → Upload presets → Add preset: Signing mode **Unsigned**, folder `cargolink`,
///    and leave "Use filename" off, so each photo gets a random name that cannot be guessed.
/// 3. Put the cloud name and the preset name below.
///
/// The link to each photo is saved only on the user's own profile, which Firestore lets
/// nobody read except that user and the admin.
class UploadService {
  UploadService._();
  static final instance = UploadService._();

  /// Your Cloudinary cloud name, e.g. 'dxyz123ab'.
  static const cloudName = 'qhjmjlhn';

  /// Your unsigned upload preset, e.g. 'cargolink_unsigned'.
  static const uploadPreset = 'cargolink';

  bool get configured => cloudName.isNotEmpty && uploadPreset.isNotEmpty;

  /// Uploads a JPEG/PNG and returns its https link. Throws [UploadException] with a readable message.
  Future<String> uploadImage(Uint8List bytes, {required String folder, String filename = 'photo.jpg'}) async {
    if (!configured) {
      throw const UploadException('Photo upload is not set up yet. Ask the admin to add the Cloudinary settings.');
    }
    final req = http.MultipartRequest('POST', Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/image/upload'))
      ..fields['upload_preset'] = uploadPreset
      ..fields['folder'] = 'cargolink/$folder'
      ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: filename));
    final http.Response res;
    try {
      res = await http.Response.fromStream(await req.send().timeout(const Duration(seconds: 60)));
    } catch (_) {
      throw const UploadException('Upload failed. Check your internet connection and try again.');
    }
    return parseResponse(res.statusCode, res.body);
  }

  /// The photo link from Cloudinary's reply. Public for tests.
  static String parseResponse(int status, String body) {
    Map<String, dynamic>? json;
    try {
      json = jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {}
    if (status == 200 && json?['secure_url'] is String) return json!['secure_url'] as String;
    final message = (json?['error'] as Map?)?['message'];
    throw UploadException(message is String ? 'Upload refused: $message' : 'Upload failed ($status).');
  }
}

class UploadException implements Exception {
  const UploadException(this.message);
  final String message;

  @override
  String toString() => message;
}
