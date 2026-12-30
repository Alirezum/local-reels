import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../data/media/media_item.dart';
import '../../data/media/media_repository.dart';
import '../../data/media/photo_manager_source.dart';
import '../../theme/app_theme.dart';
import '../../widgets/local_reels_ui.dart';
import 'hidden_preview_screen.dart';

class HiddenScreen extends StatefulWidget {
  const HiddenScreen({
    super.key,
    required this.mediaRepository,
    required this.photoSource,
    this.muted = true,
  });

  final MediaRepository mediaRepository;
  final PhotoManagerSource photoSource;
  final bool muted;

  @override
  State<HiddenScreen> createState() => _HiddenScreenState();
}

class _HiddenScreenState extends State<HiddenScreen> {
  late Future<List<MediaItem>> _future;
  final Set<String> _restoring = <String>{};

  @override
  void initState() {
    super.initState();
    _future = widget.mediaRepository.hiddenItems();
  }

  void _reload() {
    setState(() {
      _future = widget.mediaRepository.hiddenItems();
    });
  }

  Future<void> _restore(MediaItem item) async {
    if (_restoring.contains(item.assetId)) {
      return;
    }
    setState(() => _restoring.add(item.assetId));
    try {
      await widget.mediaRepository.setHidden(item.assetId, false);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Restored "${item.displayName}"')));
      _reload();
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not restore "${item.displayName}": $error'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _restoring.remove(item.assetId));
      }
    }
  }

  Future<void> _watch(MediaItem item) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => HiddenPreviewScreen(
          item: item,
          photoSource: widget.photoSource,
          muted: widget.muted,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Row(
                children: [
                  CircleIconButton(
                    icon: Icons.arrow_back,
                    semanticLabel: 'Back',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const Expanded(child: Center(child: LocalReelsWordmark())),
                  const SizedBox(width: 44),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hidden items',
                    style: Theme.of(context).textTheme.displaySmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Restore anything you cut from the feed.',
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<List<MediaItem>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.gold,
                        ),
                      ),
                    );
                  }
                  if (snapshot.hasError) {
                    return StatusPanel(
                      icon: Icons.error_outline,
                      title: 'Could not load hidden items',
                      body: snapshot.error.toString(),
                      actions: [
                        FilledButton(
                          onPressed: _reload,
                          child: const Text('Try again'),
                        ),
                      ],
                    );
                  }
                  final items = snapshot.data ?? const <MediaItem>[];
                  if (items.isEmpty) {
                    return const StatusPanel(
                      icon: Icons.visibility_outlined,
                      title: 'No hidden items',
                      body: 'Items you hide from the feed appear here so you can restore them later.',
                    );
                  }
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                    children: [
                      AppCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 4,
                        ),
                        child: Column(
                          children: [
                            for (var i = 0; i < items.length; i++) ...[
                              _HiddenTile(
                                item: items[i],
                                photoSource: widget.photoSource,
                                restoring: _restoring.contains(
                                  items[i].assetId,
                                ),
                                onWatch: () => unawaited(_watch(items[i])),
                                onRestore: () => unawaited(_restore(items[i])),
                              ),
                              if (i != items.length - 1)
                                const Divider(height: 1, indent: 76),
                            ],
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HiddenTile extends StatelessWidget {
  const _HiddenTile({
    required this.item,
    required this.photoSource,
    required this.restoring,
    required this.onWatch,
    required this.onRestore,
  });

  final MediaItem item;
  final PhotoManagerSource photoSource;
  final bool restoring;
  final VoidCallback onWatch;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      onTap: onWatch,
      leading: _Thumb(item: item, photoSource: photoSource),
      title: Text(
        item.displayName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${item.mediaType.label}${item.albumPath.isEmpty ? '' : '  ·  ${item.albumPath}'}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: TextButton(
        onPressed: restoring ? null : onRestore,
        child: const Text('Restore', style: TextStyle(color: AppColors.gold)),
      ),
    );
  }
}

class _Thumb extends StatefulWidget {
  const _Thumb({required this.item, required this.photoSource});

  final MediaItem item;
  final PhotoManagerSource photoSource;

  @override
  State<_Thumb> createState() => _ThumbState();
}

class _ThumbState extends State<_Thumb> {
  late Future<Uint8List?> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant _Thumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.assetId != widget.item.assetId ||
        oldWidget.photoSource != widget.photoSource) {
      _future = _load();
    }
  }

  Future<Uint8List?> _load() async {
    try {
      return await widget.photoSource.thumbnailFor(
        widget.item.assetId,
        width: 160,
        height: 160,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 52,
        height: 52,
        child: FutureBuilder<Uint8List?>(
          future: _future,
          builder: (context, snapshot) {
            final bytes = snapshot.data;
            if (snapshot.hasError || bytes == null) {
              return const ColoredBox(
                color: AppColors.chromeStrong,
                child: Icon(
                  Icons.image_outlined,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
              );
            }
            return Image.memory(bytes, fit: BoxFit.cover);
          },
        ),
      ),
    );
  }
}
