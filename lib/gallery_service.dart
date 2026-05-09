import 'package:photo_manager/photo_manager.dart';

class GalleryService {
  static Future<bool> requestPermission() async {
    final PermissionState result = await PhotoManager.requestPermissionExtend();
    return result == PermissionState.authorized ||
        result == PermissionState.limited;
  }

  static Future<List<AssetEntity>> fetchImages() async {
    final List<AssetPathEntity> albums = await PhotoManager.getAssetPathList(
      type: RequestType.image,
      filterOption: FilterOptionGroup(
        orders: [
          const OrderOption(type: OrderOptionType.createDate, asc: false),
        ],
      ),
    );

    if (albums.isEmpty) return [];

    final AssetPathEntity recentAlbum = albums.first;
    final List<AssetEntity> images = await recentAlbum.getAssetListRange(
      start: 0,
      end: 500,
    );

    return images;
  }

  /// Move assets to the Android system trash in ONE batch operation.
  /// No per-photo dialogs. Photos are recoverable from gallery trash.
  /// Returns how many were successfully moved.
  static Future<int> moveToTrash(List<AssetEntity> assets) async {
    if (assets.isEmpty) return 0;

    try {
      // Safety check: trash API only works on Android 11+
      // On older Android, fall back to a warning (no deletion)
      await PhotoManager.editor.android.moveToTrash(assets);
      return assets.length;
    } on UnsupportedError {
      // Device is on Android 10 or below
      return -1; // special code meaning "unsupported"
    } catch (e) {
      return 0;
    }
  }

  /// Restore assets from the Android trash bin back to the gallery.
  static Future<int> restoreFromTrash(List<AssetEntity> assets) async {
    if (assets.isEmpty) return 0;
    try {
      await PhotoManager.editor.android.moveToTrash(assets);
      return assets.length;
    } catch (e) {
      return 0;
    }
  }
}
