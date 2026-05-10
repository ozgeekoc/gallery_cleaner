import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'gallery_service.dart';

class ConfirmationScreen extends StatefulWidget {
  final List<AssetEntity> deleteQueue;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;
  final void Function(AssetEntity asset) onRescue;

  const ConfirmationScreen({
    super.key,
    required this.deleteQueue,
    required this.onConfirm,
    required this.onCancel,
    required this.onRescue,
  });

  @override
  State<ConfirmationScreen> createState() => _ConfirmationScreenState();
}

class _ConfirmationScreenState extends State<ConfirmationScreen> {
  bool _isDeleting = false;
  bool _isDone = false;
  int _deletedCount = 0;
  late List<AssetEntity> _queue;

  @override
  void initState() {
    super.initState();
    _queue = List.from(widget.deleteQueue);
  }

  // Tap a photo to rescue it from the queue — it stays in gallery untouched
  void _removeFromQueue(AssetEntity asset) {
    setState(() => _queue.removeWhere((a) => a.id == asset.id));
    widget.onRescue(asset); // ← tell the parent
    _showTopSnackbar('📸 Photo rescued from delete queue');
  }

  Future<void> _handleConfirm() async {
    setState(() => _isDeleting = true);

    final int count = await GalleryService.moveToTrash(_queue);

    if (!mounted) return;

    if (count <= 0) {
      // Denied or failed — stay on screen, queue intact
      setState(() => _isDeleting = false);

      final String msg = count == -1
          ? 'Requires Android 11 or higher.'
          : 'Permission was denied or something went wrong.\nNo photos were moved.';

      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          backgroundColor: const Color(0xFF1A1A2E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            count == -1 ? '⚠️ Unsupported' : '❌ Not moved',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(msg, style: const TextStyle(color: Colors.white70)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'OK',
                style: TextStyle(color: Colors.white70, fontSize: 16),
              ),
            ),
          ],
        ),
      );
      return;
    }

    // Success
    setState(() {
      _isDeleting = false;
      _isDone = true;
      _deletedCount = count;
    });
  }

  void _showTopSnackbar(String message) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.only(
          bottom: MediaQuery.of(context).size.height - 160,
          left: 16,
          right: 16,
        ),
        duration: const Duration(seconds: 2),
        backgroundColor: const Color(0xFF2A2A4A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Text(
          message,
          style: const TextStyle(color: Colors.white, fontSize: 14),
          textAlign: TextAlign.center,
        ),
      ),
    );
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
          _isDone ? '✅ Done' : '🗑️ Review Deletion',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: _isDone ? _buildDoneBody() : _buildReviewBody(bottomPadding),
    );
  }

  // ── Review screen — shown before deletion ─────────────────────────────────

  Widget _buildReviewBody(double bottomPadding) {
    return Column(
      children: [
        // Summary banner
        Container(
          width: double.infinity,
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.redAccent.withValues(alpha: 0.15),
            border: Border.all(color: Colors.redAccent, width: 1.5),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              const Text(
                '⚠️ Ready to delete',
                style: TextStyle(
                  color: Colors.redAccent,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${_queue.length} photo${_queue.length == 1 ? '' : 's'} will be moved to trash.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Tap any photo to remove it from this list.\nPhotos go to Android trash — restorable for 30 days.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white54, fontSize: 13),
              ),
            ],
          ),
        ),

        // Photo grid
        Expanded(
          child: _queue.isEmpty
              ? const Center(
                  child: Text(
                    'No photos in delete queue.',
                    style: TextStyle(color: Colors.white54),
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 6,
                    mainAxisSpacing: 6,
                  ),
                  itemCount: _queue.length,
                  itemBuilder: (context, index) => _RemovableTile(
                    asset: _queue[index],
                    onRemove: () => _removeFromQueue(_queue[index]),
                  ),
                ),
        ),

        // Buttons
        Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, bottomPadding + 16),
          child: _isDeleting
              ? Column(
                  children: [
                    const CircularProgressIndicator(color: Colors.redAccent),
                    const SizedBox(height: 16),
                    Text(
                      'Moving ${_queue.length} photos to trash...',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 15,
                      ),
                    ),
                  ],
                )
              : Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton.icon(
                        onPressed: _queue.isEmpty ? null : _handleConfirm,
                        icon: const Icon(
                          Icons.delete_forever,
                          color: Colors.white,
                        ),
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
                        icon: const Icon(
                          Icons.arrow_back,
                          color: Colors.white70,
                        ),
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
                ),
        ),
      ],
    );
  }

  // ── Done screen — shown after successful deletion ─────────────────────────

  Widget _buildDoneBody() {
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(
          Icons.check_circle_outline,
          color: Colors.greenAccent,
          size: 80,
        ),
        const SizedBox(height: 20),
        Text(
          '$_deletedCount photo${_deletedCount == 1 ? '' : 's'} moved to trash.',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 40),
          child: Text(
            'You can restore them from your gallery\'s trash folder within 30 days.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white54, fontSize: 14),
          ),
        ),
        const SizedBox(height: 40),
        Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, bottomPadding + 16),
          child: SizedBox(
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
        ),
      ],
    );
  }
}

// ─── Removable tile — tap the ❌ to rescue a photo from the queue ─────────────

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
                // ❌ badge — tap to rescue from queue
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
