import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'gallery_service.dart';
import 'confirmation_screen.dart';

void main() {
  runApp(const GalleryCleanerApp());
}

class GalleryCleanerApp extends StatelessWidget {
  const GalleryCleanerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gallery Cleaner',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const SwipeScreen(),
    );
  }
}

// ─── Swipe History Entry ──────────────────────────────────────────────────────

class _SwipeRecord {
  final AssetEntity asset;
  final SwipeDirection direction;
  const _SwipeRecord(this.asset, this.direction);
}

// ─── Swipe Screen ─────────────────────────────────────────────────────────────

class SwipeScreen extends StatefulWidget {
  const SwipeScreen({super.key});

  @override
  State<SwipeScreen> createState() => _SwipeScreenState();
}

class _SwipeScreenState extends State<SwipeScreen> {
  List<AssetEntity> _images = [];
  final Set<String> _seenIds = {};
  int _currentIndex = 0;
  final List<AssetEntity> _deleteQueue = [];
  final List<_SwipeRecord> _history = []; // ← undo stack
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadImages();
  }

  Future<void> _loadImages() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final bool granted = await GalleryService.requestPermission();

    if (!granted) {
      setState(() {
        _isLoading = false;
        _errorMessage =
            'Gallery permission denied.\nPlease allow access in phone Settings.';
      });
      return;
    }

    final images = await GalleryService.fetchImages();
    setState(() {
      _images = images;
      _isLoading = false;
    });
  }

  void _onSwipe(AssetEntity asset, SwipeDirection direction) {
    setState(() {
      _seenIds.add(asset.id);
      _history.add(_SwipeRecord(asset, direction)); // push to stack
      if (direction == SwipeDirection.left) {
        _deleteQueue.add(asset);
      }
      _currentIndex++;
    });

    if (_currentIndex >= _unseen.length && _deleteQueue.isNotEmpty) {
      Future.delayed(const Duration(milliseconds: 400), _goToConfirmation);
    }
  }

  void _undoLastSwipe() {
    if (_history.isEmpty) return;

    setState(() {
      final last = _history.removeLast(); // pop from stack
      _seenIds.remove(last.asset.id); // un-mark as seen
      if (last.direction == SwipeDirection.left) {
        _deleteQueue.remove(last.asset); // remove from delete queue
      }
      _currentIndex--;
    });

    // Brief haptic-style feedback via snackbar
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 1),
        backgroundColor: const Color(0xFF2A2A4A),
        content: const Row(
          children: [
            Icon(Icons.undo, color: Colors.white70, size: 16),
            SizedBox(width: 8),
            Text(
              'Last decision undone',
              style: TextStyle(color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }

  List<AssetEntity> get _unseen =>
      _images.where((img) => !_seenIds.contains(img.id)).toList();

  void _rescueFromQueue(AssetEntity asset) {
    setState(() {
      _deleteQueue.removeWhere((a) => a.id == asset.id);
      // Also un-mark as seen so it reappears in the swipe stack
      _seenIds.remove(asset.id);
      // Adjust index so the deck doesn't skip
      if (_currentIndex > 0) _currentIndex--;
    });
  }

  void _goToConfirmation() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ConfirmationScreen(
          deleteQueue: List.from(_deleteQueue),
          onConfirm: _handleConfirm,
          onCancel: () => Navigator.of(context).pop(),
          onRescue: _rescueFromQueue,
        ),
      ),
    );
  }

  void _handleConfirm() {
    Navigator.of(context).pop();
    final deletedIds = _deleteQueue.map((a) => a.id).toSet();
    setState(() {
      _images.removeWhere((a) => deletedIds.contains(a.id));
      _seenIds.removeAll(deletedIds);
      _deleteQueue.clear();
      _history.clear();
      _currentIndex = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final unseen = _unseen;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      backgroundColor: const Color(0xFF1A1A2E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A1A2E),
        title: const Text(
          '🧹 Gallery Cleaner',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        actions: [
          // Undo button — only visible when there's history
          if (_deleteQueue.isNotEmpty)
            GestureDetector(
              onTap: _goToConfirmation,
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Chip(
                  backgroundColor: Colors.redAccent,
                  label: Text(
                    '🗑️ ${_deleteQueue.length}',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ),
          if (!_isLoading && _images.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton(
                onPressed: _goToConfirmation,
                child: const Text(
                  'Finish',
                  style: TextStyle(color: Colors.white70, fontSize: 15),
                ),
              ),
            ),
        ],
      ),
      body: _buildBody(unseen),
      bottomNavigationBar: Container(
        color: const Color(0xFF1A1A2E),
        padding: EdgeInsets.fromLTRB(24, 12, 24, bottomPadding + 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // ── Delete hint ──────────────────────────────────────
            const Row(
              children: [
                Icon(Icons.arrow_back, color: Colors.redAccent),
                SizedBox(width: 8),
                Text(
                  'Delete',
                  style: TextStyle(color: Colors.redAccent, fontSize: 16),
                ),
              ],
            ),

            // ── Undo button — center ─────────────────────────────
            GestureDetector(
              onTap: _history.isEmpty ? null : _undoLastSwipe,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: _history.isEmpty ? 0.0 : 1.0,
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.2),
                      width: 1.5,
                    ),
                  ),
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.replay,
                        color: Colors.lightBlueAccent,
                        size: 26,
                      ),
                      SizedBox(height: 2),
                      Text(
                        'undo',
                        style: TextStyle(
                          color: Colors.lightBlueAccent,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ── Keep hint ────────────────────────────────────────
            const Row(
              children: [
                Text(
                  'Keep',
                  style: TextStyle(color: Colors.greenAccent, fontSize: 16),
                ),
                SizedBox(width: 8),
                Icon(Icons.arrow_forward, color: Colors.greenAccent),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(List<AssetEntity> unseen) {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Colors.white),
            SizedBox(height: 16),
            Text('Loading gallery...', style: TextStyle(color: Colors.white70)),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            _errorMessage!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.redAccent, fontSize: 16),
          ),
        ),
      );
    }

    if (_images.isEmpty) {
      return const Center(
        child: Text(
          'No images found on device.',
          style: TextStyle(color: Colors.white70),
        ),
      );
    }

    if (unseen.isEmpty) {
      return _buildDoneScreen();
    }

    return Center(
      child: SwipeCard(
        key: ValueKey(unseen.first.id),
        asset: unseen.first,
        onSwiped: _onSwipe,
      ),
    );
  }

  Widget _buildDoneScreen() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            '✅ All done!',
            style: TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '${_deleteQueue.length} images marked for deletion.',
            style: const TextStyle(color: Colors.white70, fontSize: 16),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _goToConfirmation,
            icon: const Icon(Icons.delete_forever),
            label: const Text('Review & Delete'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Swipe Direction Enum ─────────────────────────────────────────────────────

enum SwipeDirection { left, right }

// ─── Swipe Card ───────────────────────────────────────────────────────────────

class SwipeCard extends StatefulWidget {
  final AssetEntity asset;
  final void Function(AssetEntity asset, SwipeDirection direction) onSwiped;

  const SwipeCard({super.key, required this.asset, required this.onSwiped});

  @override
  State<SwipeCard> createState() => _SwipeCardState();
}

class _SwipeCardState extends State<SwipeCard>
    with SingleTickerProviderStateMixin {
  Offset _dragOffset = Offset.zero;
  bool _isFlying = false;
  late AnimationController _flyController;
  late Animation<Offset> _flyAnimation;
  double _screenWidth = 0;

  Uint8List? _thumbBytes;
  String _dateLabel = '';
  String _timeLabel = '';
  String _sourceLabel = '';
  String _folderLabel = '';
  bool _thumbLoaded = false;

  @override
  void initState() {
    super.initState();
    _flyController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _loadThumbnailAndMeta();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _screenWidth = MediaQuery.of(context).size.width;
  }

  @override
  void dispose() {
    _flyController.dispose();
    super.dispose();
  }

  Future<void> _loadThumbnailAndMeta() async {
    final bytes = await widget.asset.thumbnailDataWithSize(
      const ThumbnailSize(600, 800),
    );

    final DateTime? dt = widget.asset.createDateTime;
    final String date = dt != null
        ? '${dt.day.toString().padLeft(2, '0')}/'
              '${dt.month.toString().padLeft(2, '0')}/'
              '${dt.year}'
        : 'Unknown date';
    final String time = dt != null
        ? '${dt.hour.toString().padLeft(2, '0')}:'
              '${dt.minute.toString().padLeft(2, '0')}'
        : '';

    final String raw = widget.asset.title ?? 'Unknown';
    final String source = raw.contains('.')
        ? raw.substring(0, raw.lastIndexOf('.'))
        : raw;

    String folder = 'Unknown folder';
    try {
      final file = await widget.asset.file;
      if (file != null) {
        final parts = file.path.split('/');
        if (parts.length >= 2) {
          folder = parts[parts.length - 2];
        }
      }
    } catch (_) {}

    if (mounted) {
      setState(() {
        _thumbBytes = bytes;
        _dateLabel = date;
        _timeLabel = time;
        _sourceLabel = source;
        _folderLabel = folder;
        _thumbLoaded = true;
      });
    }
  }

  double get _tiltAngle => (_dragOffset.dx / _screenWidth) * 0.6;
  double get _swipeProgress => _dragOffset.dx / (_screenWidth * 0.5);

  void _onPanUpdate(DragUpdateDetails details) {
    if (_isFlying) return;
    setState(() => _dragOffset += details.delta);
  }

  void _onPanEnd(DragEndDetails details) {
    if (_isFlying) return;
    final double threshold = _screenWidth * 0.35;
    final double velocityX = details.velocity.pixelsPerSecond.dx;

    if (_dragOffset.dx < -threshold || velocityX < -800) {
      _flyOff(SwipeDirection.left);
    } else if (_dragOffset.dx > threshold || velocityX > 800) {
      _flyOff(SwipeDirection.right);
    } else {
      _snapBack();
    }
  }

  void _flyOff(SwipeDirection direction) {
    _isFlying = true;
    final double targetX = direction == SwipeDirection.left
        ? -_screenWidth * 1.5
        : _screenWidth * 1.5;

    _flyAnimation =
        Tween<Offset>(
          begin: _dragOffset,
          end: Offset(targetX, _dragOffset.dy + 100),
        ).animate(
          CurvedAnimation(parent: _flyController, curve: Curves.easeInCubic),
        );

    _flyController.forward().then((_) {
      widget.onSwiped(widget.asset, direction);
    });

    setState(() {});
  }

  void _snapBack() {
    final snapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    final snapAnimation = Tween<Offset>(begin: _dragOffset, end: Offset.zero)
        .animate(
          CurvedAnimation(parent: snapController, curve: Curves.elasticOut),
        );

    snapAnimation.addListener(() {
      setState(() => _dragOffset = snapAnimation.value);
    });

    snapController.forward().then((_) => snapController.dispose());
  }

  void _openFullScreen(BuildContext context) {
    if (_thumbBytes == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FullScreenImageViewer(
          imageBytes: _thumbBytes!,
          asset: widget.asset,
          dateLabel: _dateLabel,
          timeLabel: _timeLabel,
          sourceLabel: _sourceLabel,
          folderLabel: _folderLabel,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isFlying) {
      return AnimatedBuilder(
        animation: _flyController,
        builder: (context, child) => _buildCardWithMeta(_flyAnimation.value),
      );
    }

    return GestureDetector(
      onPanUpdate: _onPanUpdate,
      onPanEnd: _onPanEnd,
      onTap: () => _openFullScreen(context),
      child: _buildCardWithMeta(_dragOffset),
    );
  }

  Widget _buildCardWithMeta(Offset offset) {
    return Transform.translate(
      offset: offset,
      child: Transform.rotate(
        angle: _tiltAngle,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Metadata tooltip above card, left-aligned ───────────
            SizedBox(
              width: 320,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _thumbLoaded
                    ? Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF2A2A4A,
                          ).withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Date & time row
                            Row(
                              children: [
                                const Icon(
                                  Icons.calendar_today,
                                  color: Colors.white54,
                                  size: 12,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '$_dateLabel  $_timeLabel',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            // Folder row
                            Row(
                              children: [
                                const Icon(
                                  Icons.folder_outlined,
                                  color: Colors.white54,
                                  size: 12,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    _folderLabel,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      )
                    : const SizedBox(height: 8),
              ),
            ),

            // ── The card ────────────────────────────────────────────
            _buildCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildCard() {
    final double progress = _swipeProgress.clamp(-1.0, 1.0);

    return Container(
      width: 320,
      height: 460,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _thumbLoaded && _thumbBytes != null
                ? Image.memory(_thumbBytes!, fit: BoxFit.cover)
                : const Center(
                    child: CircularProgressIndicator(color: Colors.white54),
                  ),

            if (_thumbLoaded)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 24, 14, 12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.55),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.fullscreen, color: Colors.white54, size: 15),
                      SizedBox(width: 4),
                      Text(
                        'Tap to view full screen',
                        style: TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),

            if (progress < 0)
              Opacity(
                opacity: (-progress).clamp(0.0, 0.85),
                child: Container(
                  color: Colors.red.withValues(alpha: 0.6),
                  child: const Center(
                    child: Text(
                      '🗑️ DELETE',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                ),
              ),

            if (progress > 0)
              Opacity(
                opacity: progress.clamp(0.0, 0.85),
                child: Container(
                  color: Colors.green.withValues(alpha: 0.6),
                  child: const Center(
                    child: Text(
                      '✅ KEEP',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ─── Full Screen Image Viewer ─────────────────────────────────────────────────

class FullScreenImageViewer extends StatelessWidget {
  final Uint8List imageBytes;
  final AssetEntity asset;
  final String dateLabel;
  final String timeLabel;
  final String sourceLabel;
  final String folderLabel;

  const FullScreenImageViewer({
    super.key,
    required this.imageBytes,
    required this.asset,
    required this.dateLabel,
    required this.timeLabel,
    required this.sourceLabel,
    required this.folderLabel,
  });

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final topPadding = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onVerticalDragEnd: (details) {
          if (details.primaryVelocity != null &&
              details.primaryVelocity! > 400) {
            Navigator.of(context).pop();
          }
        },
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Image.memory(imageBytes, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: EdgeInsets.fromLTRB(8, topPadding + 8, 16, 20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.8),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 4),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$dateLabel  $timeLabel',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            const Icon(
                              Icons.folder_outlined,
                              color: Colors.white60,
                              size: 13,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              folderLabel,
                              style: const TextStyle(
                                color: Colors.white60,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const Spacer(),
                    const Column(
                      children: [
                        Icon(
                          Icons.keyboard_arrow_down,
                          color: Colors.white38,
                          size: 20,
                        ),
                        Text(
                          'swipe down',
                          style: TextStyle(color: Colors.white38, fontSize: 10),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: EdgeInsets.fromLTRB(20, 24, 20, bottomPadding + 16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.8),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.photo_size_select_actual_outlined,
                          color: Colors.white60,
                          size: 14,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${asset.width} × ${asset.height}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                    const Row(
                      children: [
                        Icon(Icons.pinch, color: Colors.white38, size: 14),
                        SizedBox(width: 4),
                        Text(
                          'Pinch to zoom',
                          style: TextStyle(color: Colors.white38, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
