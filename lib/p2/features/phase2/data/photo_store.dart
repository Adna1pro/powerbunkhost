import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powerbunkhost/services/api/team_api_client.dart';

/// Host photos need the team's server, which keeps them in Amazon S3. Other
/// builds have nowhere to put them, so they leave the photo step out.
const bool kHostPhotos = kUseTeamApi;

enum PhotoKind { charger, parking }

/// A photo the server has checked and stored.
class StoredPhoto {
  const StoredPhoto(this.id, this.url);

  final String id;

  /// Works for a few minutes only, so it is never kept.
  final String url;
}

/// The photo can't be used, in words for the host. Trying the same file
/// again won't help.
class PhotoRefused implements Exception {
  const PhotoRefused(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract class PhotoStore {
  /// Sends the file at [path]. Throws [PhotoRefused], or anything else when
  /// the connection failed.
  Future<StoredPhoto> upload(String path, PhotoKind kind);
}

/// Null = no photo step.
final photoStoreProvider = Provider<PhotoStore?>((_) => null);
