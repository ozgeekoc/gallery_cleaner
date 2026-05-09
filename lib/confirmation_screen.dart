import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'gallery_service.dart';

class ConfirmationScreen extends StatefulWidget {
  final List<AssetEntity> deleteQueue;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  const ConfirmationScreen({
    super.key,
    required this.deleteQueue,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  State<ConfirmationScreen> createState() => _ConfirmationScreenState();
}

class _ConfirmationScreenState extends State<ConfirmationScreen> {
  bool _isDeleting = false;
  bool _isDone = false; // true after deletion is complete

  // Tracks which items the user removed from the queue before confirming
  late List<AssetEntity> _queue;

  // After deletion, keeps the assets so we can restore them
  List<AssetEntity> _deletedAssets = [];
  final Set<String> _restoredIds = {}; // IDs already restored

  @override
  void initState() {
    super.initState();
    _queue = List.from(widget.deleteQueue);
  }

  // Remove a single photo from the queue before confirming
  void _removeFromQueue(AssetEntity asset) {
    setState(() => _queue.removeWhere((a) => a.id == asset.id));
  }

  Future<void> _handleConfirm() async {
    setState(() => _isDeleting = true);

    final int count = await GalleryService.moveToTrash(_queue);

    setState(() {
      _isDeleting = false;
      _isDone = true;
      _deletedAssets = List.from(_queue);
    });

    if (!mounted) return;

    final String title = count == 0 ? '❌ Error' : '✅ Done!';
    final String message = count == 0
        ? 'Something went wrong. No photos were moved.'
        : '$count photo${count == 1 ? '' : 's'} moved to trash.\n'
              'Restore them from below or from your gallery trash within 30 days.';

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(message, style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(
              'OK',
              style: TextStyle(color: Colors.greenAccent, fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _restoreSingle(AssetEntity asset) async {
    final count = await GalleryService.restoreFromTrash([asset]);
    if (!mounted) return;
    if (count > 0) {
      setState(() => _restoredIds.add(asset.id));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          backgroundColor: Color(0xFF2A2A4A),
          content: Row(
            children: [
              Icon(Icons.restore, color: Colors.greenAccent, size: 16),
              SizedBox(width: 8),
              Text(
                'Photo restored to gallery',
                style: TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
      );
    }
  }

  Future<void> _restoreAll() async {
    final remaining = _deletedAssets
        .where((a) => !_restoredIds.contains(a.id))
        .toList();
    final count = await GalleryService.restoreFromTrash(remaining);
    if (!mounted) return;
    if (count > 0) {
      setState(() {
        for (final a in remaining) {
          _restoredIds.add(a.id);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          backgroundColor: const Color(0xFF2A2A4A),
          content: Row(
            children: [
              const Icon(Icons.restore, color: Colors.greenAccent, size: 16),
              const SizedBox(width: 8),
              Text(
                '$count photo${count == 1 ? '' : 's'} restored',
                style: const TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      backgroundColor: const Color(0xFF1A1A2E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A1A2E),
        automaticallyImplyLeading: false,
        title: Text(
          _isDone ? '✅ Deletion Complete' : '🗑️ Review Deletion',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Column(
        children: [
          // ── Summary banner ──────────────────────────────────────
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _isDone
                  ? Colors.green.withValues(alpha: 0.1)
                  : Colors.redAccent.withValues(alpha: 0.15),
              border: Border.all(
                color: _isDone ? Colors.greenAccent : Colors.redAccent,
                width: 1.5,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Text(
                  _isDone ? '✅ Moved to trash' : '⚠️ Ready to delete',
                  style: TextStyle(
                    color: _isDone ? Colors.greenAccent : Colors.redAccent,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _isDone
                      ? '${_deletedAssets.length} photo${_deletedAssets.length == 1 ? '' : 's'} in trash.\nTap a photo below to restore it.'
                      : '${_queue.length} photo${_queue.length == 1 ? '' : 's'} will be moved to trash.\nTap a photo to remove it from this list.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (!_isDone) ...[
                  const SizedBox(height: 6),
                  const Text(
                    'You can restore them from your gallery trash within 30 days.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white54, fontSize: 13),
                  ),
                ],
              ],
            ),
          ),

          // ── Photo grid ──────────────────────────────────────────
          Expanded(
            child: _queue.isEmpty && !_isDone
                ? const Center(
                    child: Text(
                      'No photos marked for deletion.',
                      style: TextStyle(color: Colors.white54),
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 6,
                          mainAxisSpacing: 6,
                        ),
                    itemCount: _isDone ? _deletedAssets.length : _queue.length,
                    itemBuilder: (context, index) {
                      final asset = _isDone
                          ? _deletedAssets[index]
                          : _queue[index];
                      final isRestored = _restoredIds.contains(asset.id);

                      return _isDone
                          ? _RestorableTile(
                              asset: asset,
                              isRestored: isRestored,
                              onRestore: () => _restoreSingle(asset),
                            )
                          : _RemovableTile(
                              asset: asset,
                              onRemove: () => _removeFromQueue(asset),
                            );
                    },
                  ),
          ),

          // ── Action buttons ──────────────────────────────────────
          Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, bottomPadding + 16),
            child: _isDeleting
                ? _buildLoadingState()
                : _isDone
                ? _buildPostDeleteButtons()
                : _buildPreDeleteButtons(),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return Column(
      children: [
        const CircularProgressIndicator(color: Colors.redAccent),
        const SizedBox(height: 16),
        Text(
          'Moving ${_queue.length} photos to trash...',
          style: const TextStyle(color: Colors.white70, fontSize: 15),
        ),
      ],
    );
  }

  Widget _buildPreDeleteButtons() {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton.icon(
            onPressed: _queue.isEmpty ? null : _handleConfirm,
            icon: const Icon(Icons.delete_forever, color: Colors.white),
            label: const Text(
              'Move to Trash',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              disabledBackgroundColor: Colors.grey,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 54,
          child: OutlinedButton.icon(
            onPressed: widget.onCancel,
            icon: const Icon(Icons.arrow_back, color: Colors.white70),
            label: const Text(
              'Go Back & Keep Swiping',
              style: TextStyle(fontSize: 16, color: Colors.white70),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Colors.white30),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPostDeleteButtons() {
    final allRestored = _deletedAssets.every(
      (a) => _restoredIds.contains(a.id),
    );

    return Column(
      children: [
        // Restore all button
        if (!allRestored)
          SizedBox(
            width: double.infinity,
            height: 54,
            child: OutlinedButton.icon(
              onPressed: _restoreAll,
              icon: const Icon(Icons.restore, color: Colors.greenAccent),
              label: const Text(
                'Restore All',
                style: TextStyle(fontSize: 16, color: Colors.greenAccent),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.greenAccent),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        if (!allRestored) const SizedBox(height: 12),
        // Done button
        SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton.icon(
            onPressed: widget.onConfirm,
            icon: const Icon(Icons.check, color: Colors.white),
            label: const Text(
              'Done',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.deepPurple,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Tile shown BEFORE deletion — tap to remove from queue ───────────────────

class _RemovableTile extends StatelessWidget {
  final AssetEntity asset;
  final VoidCallback onRemove;
  const _RemovableTile({required this.asset, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: asset.thumbnailDataWithSize(const ThumbnailSize(200, 200)),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            snapshot.data != null) {
          return GestureDetector(
            onTap: onRemove,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(snapshot.data!, fit: BoxFit.cover),
                ),
                // Red trash badge — tap to remove
                Positioned(
                  top: 4,
                  right: 4,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      color: Colors.redAccent,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 12,
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        return Container(
          decoration: BoxDecoration(
            color: Colors.white10,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Center(
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white30,
            ),
          ),
        );
      },
    );
  }
}

// ─── Tile shown AFTER deletion — tap to restore ───────────────────────────────

class _RestorableTile extends StatelessWidget {
  final AssetEntity asset;
  final bool isRestored;
  final VoidCallback onRestore;
  const _RestorableTile({
    required this.asset,
    required this.isRestored,
    required this.onRestore,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: asset.thumbnailDataWithSize(const ThumbnailSize(200, 200)),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            snapshot.data != null) {
          return GestureDetector(
            onTap: isRestored ? null : onRestore,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: ColorFiltered(
                    // Greyed out if already restored
                    colorFilter: isRestored
                        ? const ColorFilter.matrix([
                            0.2126,
                            0.7152,
                            0.0722,
                            0,
                            0,
                            0.2126,
                            0.7152,
                            0.0722,
                            0,
                            0,
                            0.2126,
                            0.7152,
                            0.0722,
                            0,
                            0,
                            0,
                            0,
                            0,
                            1,
                            0,
                          ])
                        : const ColorFilter.mode(
                            Colors.transparent,
                            BlendMode.multiply,
                          ),
                    child: Image.memory(snapshot.data!, fit: BoxFit.cover),
                  ),
                ),
                // Restore badge or "restored" label
                Positioned(
                  top: 4,
                  right: 4,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: isRestored
                          ? Colors.grey
                          : Colors.greenAccent.withValues(alpha: 0.9),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isRestored ? Icons.check : Icons.restore,
                      color: Colors.white,
                      size: 12,
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        return Container(
          decoration: BoxDecoration(
            color: Colors.white10,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Center(
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white30,
            ),
          ),
        );
      },
    );
  }
}
