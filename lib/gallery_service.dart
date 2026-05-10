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

    final images = await albums.first.getAssetListRange(start: 0, end: 500);
    return images;
  }

  /// Move assets to Android system trash. Safe, reversible from gallery.
  /// Returns  n = success count
  /// Returns -1 = Android version too old
  /// Returns  0 = denied or failed
  static Future<int> moveToTrash(List<AssetEntity> assets) async {
    if (assets.isEmpty) return 0;
    try {
      await PhotoManager.editor.android.moveToTrash(assets);
      return assets.length;
    } on UnsupportedError {
      return -1;
    } catch (_) {
      return 0;
    }
  }
}
