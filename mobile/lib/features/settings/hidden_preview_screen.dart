import 'package:material_ui/material_ui.dart';

import '../../data/media/media_item.dart';
import '../../data/media/photo_manager_source.dart';
import '../../services/playback/playback_progress.dart';
import '../../theme/app_theme.dart';
import '../../widgets/local_reels_ui.dart';
import '../feed/widgets/media_caption.dart';
import '../feed/widgets/playback_scrubber.dart';
import '../feed/widgets/reel_page.dart';

/// Single-item full-screen viewer for media that was hidden from the feed.
///
/// The viewer is read-only: it never restores or edits the item. Restore stays
/// on the hidden list behind it.
class HiddenPreviewScreen extends StatefulWidget {
  const HiddenPreviewScreen({
    super.key,
    required this.item,
    required this.photoSource,
    required this.muted,
  });

  final MediaItem item;
  final PhotoManagerSource photoSource;
  final bool muted;

  @override
  State<HiddenPreviewScreen> createState() => _HiddenPreviewScreenState();
}

class _HiddenPreviewScreenState extends State<HiddenPreviewScreen>
    with WidgetsBindingObserver {
  final ValueNotifier<PlaybackProgress?> _progress =
      ValueNotifier<PlaybackProgress?>(null);
  final ValueNotifier<Duration?> _seekRequests = ValueNotifier<Duration?>(null);
  bool _appActive = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (active != _appActive) {
      setState(() => _appActive = active);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _progress.dispose();
    _seekRequests.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('hidden-preview'),
      backgroundColor: AppColors.canvas,
      body: Stack(
        fit: StackFit.expand,
        children: [
          ReelPage(
            item: widget.item,
            active: true,
            appActive: _appActive,
            muted: widget.muted,
            photoSource: widget.photoSource,
            progress: _progress,
            seekRequests: _seekRequests,
            onPlayingChanged: (_, _) {},
            onError: (_) {},
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(
                  children: [
                    CircleIconButton(
                      key: const Key('hidden-preview-back'),
                      icon: Icons.arrow_back,
                      semanticLabel: 'Back',
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    const Expanded(child: Center(child: LocalReelsWordmark())),
                    const SizedBox(width: 44),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 20,
            child: SafeArea(
              top: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  MediaTitle(item: widget.item, progress: _progress),
                  const SizedBox(height: 12),
                  PlaybackScrubber(
                    progress: _progress,
                    onSeek: (target) => _seekRequests.value = target,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
