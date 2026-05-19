import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

class StorageRepository {
  StorageRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<String> uploadAvatar({
    required String    userId,
    required String    fileName,
    required Uint8List bytes,
    required String    contentType,
  }) async {
    final path = '$userId/${DateTime.now().millisecondsSinceEpoch}_$fileName';
    await _client.storage.from('avatars').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );
    return _client.storage.from('avatars').getPublicUrl(path);
  }

  Future<String> uploadCandidateImage({
    required String    electionId,
    required String    fileName,
    required Uint8List bytes,
    required String    contentType,
  }) async {
    final path = '$electionId/${DateTime.now().millisecondsSinceEpoch}_$fileName';
    await _client.storage.from('candidate-images').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: false),
        );
    return _client.storage.from('candidate-images').getPublicUrl(path);
  }
}
