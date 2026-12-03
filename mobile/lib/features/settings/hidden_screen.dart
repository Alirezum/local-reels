import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../data/media/media_item.dart';
import '../../data/media/media_repository.dart';
import '../../data/media/photo_manager_source.dart';
import '../../theme/app_theme.dart';

class HiddenScreen extends StatefulWidget {
  const HiddenScreen({
    super.key,
    required this.mediaRepository,
    required this.photoSource,
  });

  final MediaRepository mediaRepository;
  final PhotoManagerSource photoSource;

  @override
  State<HiddenScreen> createState() => _HiddenScreenState();
}

class _HiddenScreenState extends State<HiddenScreen> {
  late Future<List<MediaItem>> _future;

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
    await widget.mediaRepository.setHidden(item.assetId, false);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Restored "${item.displayName}"')));
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Hidden items')),
      body: FutureBuilder<List<MediaItem>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              ),
            );
          }
          if (snapshot.hasError) {
            return _message(
              icon: Icons.error_outline,
              title: 'Could not load hidden items',
              body: snapshot.error.toString(),
              action: TextButton(
                onPressed: _reload,
                child: const Text('Try again'),
              ),
            );
          }
          final items = snapshot.data ?? const <MediaItem>[];
          if (items.isEmpty) {
            return _message(
              icon: Icons.visibility_outlined,
              title: 'No hidden items',
              body: 'Items you hide from the feed appear here so you can restore them later.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: items.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final item = items[index];
              return ListTile(
                leading: _Thumb(item: item, photoSource: widget.photoSource),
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
                  onPressed: () => unawaited(_restore(item)),
                  child: const Text('Restore'),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _message({
    required IconData icon,
    required String title,
    required String body,
    Widget? action,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: AppColors.textSecondary),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.textSecondary, height: 1.4),
            ),
            if (action != null) ...[const SizedBox(height: 16), action],
          ],
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.item, required this.photoSource});

  final MediaItem item;
  final PhotoManagerSource photoSource;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: 48,
        height: 48,
        child: FutureBuilder<Uint8List?>(
          future: photoSource.thumbnailFor(
            item.assetId,
            width: 160,
            height: 160,
          ),
          builder: (context, snapshot) {
            final bytes = snapshot.data;
            if (bytes == null) {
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
