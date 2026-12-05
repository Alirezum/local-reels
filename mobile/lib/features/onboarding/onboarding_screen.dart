import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../data/media/media_source.dart';
import '../../data/media/photo_manager_source.dart';
import '../../theme/app_theme.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.photoSource,
    required this.onSourceSelected,
  });

  final PhotoManagerSource photoSource;
  final ValueChanged<MediaSource> onSourceSelected;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  PermissionScope? _permission;
  List<MediaAlbum>? _albums;
  bool _loading = false;
  bool _requested = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_loadExistingPermission());
  }

  Future<void> _loadExistingPermission() async {
    try {
      final scope = await widget.photoSource.currentPermission();
      if (!mounted) {
        return;
      }
      if (scope == PermissionScope.full || scope == PermissionScope.limited) {
        setState(() => _permission = scope);
        await _loadAlbums();
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString());
      }
    }
  }

  Future<void> _requestAccess() async {
    setState(() {
      _loading = true;
      _requested = true;
      _error = null;
    });
    try {
      final scope = await widget.photoSource.requestPermission();
      if (!mounted) {
        return;
      }
      setState(() {
        _permission = scope;
        _loading = false;
      });
      if (scope == PermissionScope.denied) {
        setState(() {
          _error = 'Media access is off. You can enable it in system settings, then try again.';
        });
        return;
      }
      await _loadAlbums();
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = error.toString();
        });
      }
    }
  }

  Future<void> _loadAlbums() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final albums = await widget.photoSource.albums();
      if (!mounted) {
        return;
      }
      setState(() {
        _albums = albums;
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = error.toString();
        });
      }
    }
  }

  Future<void> _openSettings() async {
    await widget.photoSource.openSystemSettings();
    await _loadExistingPermission();
  }

  void _select(MediaAlbum album) {
    final scope = _permission ?? PermissionScope.denied;
    final source = album.isAll
        ? MediaSource.library(permissionScope: scope)
        : album.isFolder
        ? MediaSource.folder(
            platformId: album.id,
            displayName: album.name,
            permissionScope: scope,
          )
        : MediaSource.album(
            platformId: album.id,
            displayName: album.name,
            permissionScope: scope,
          );
    widget.onSourceSelected(source);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final albums = _albums;
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 36),
          children: [
            const _BrandRow(),
            const SizedBox(height: 36),
            Text(
              'Your library.\nYour feed. No cloud.',
              style: theme.textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.w800,
                height: 1.02,
                letterSpacing: -1.2,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Local Reels turns the videos and photos already on this phone into a full-screen feed. Everything stays on this device.',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 28),
            const _Feature(
              icon: Icons.lock_outline,
              title: 'Private by default',
              body: 'No account, no server, and no network requests.',
            ),
            const _Feature(
              icon: Icons.visibility_outlined,
              title: 'Read-only access',
              body: 'Your media is never moved, renamed, or deleted.',
            ),
            const _Feature(
              icon: Icons.photo_library_outlined,
              title: 'Your choice of source',
              body: 'Use the whole library, a folder, or a single album.',
            ),
            const SizedBox(height: 28),
            if (_permission == PermissionScope.limited)
              _LimitedBanner(onManage: _openSettings),
            if (_error != null) ...[
              const SizedBox(height: 12),
              _ErrorBanner(message: _error!),
            ],
            if (albums == null) ...[
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _loading ? null : _requestAccess,
                child: _loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        _permission == null
                            ? 'Allow media access'
                            : 'Try again',
                      ),
              ),
              if (_requested && _permission == PermissionScope.denied) ...[
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: _openSettings,
                  child: const Text('Open system settings'),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                'Access is requested through the standard system prompt. You can change it later in system settings.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
            ] else ...[
              Row(
                children: [
                  Text(
                    'CHOOSE A SOURCE',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppColors.textSecondary,
                      letterSpacing: 1.6,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: _loading ? null : _loadAlbums,
                    child: const Text('Refresh'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              if (albums.isEmpty)
                _EmptyAlbums(onRetry: _loadAlbums)
              else
                ...albums.map(
                  (album) =>
                      _AlbumTile(album: album, onTap: () => _select(album)),
                ),
            ],
            const SizedBox(height: 24),
            Text(
              'Local Reels never uploads, moves, or deletes your media.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BrandRow extends StatelessWidget {
  const _BrandRow();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: const BoxDecoration(
            gradient: accentGradient,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 9),
        Text(
          'LOCAL REELS',
          style: Theme.of(context).textTheme.labelLarge
              ?.copyWith(letterSpacing: 2.4, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.chrome,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.chromeStrong),
            ),
            child: Icon(icon, size: 19, color: AppColors.textSecondary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.textSecondary, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AlbumTile extends StatelessWidget {
  const _AlbumTile({required this.album, required this.onTap});

  final MediaAlbum album;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: AppColors.chrome,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.chromeStrong),
        ),
        child: Icon(
          album.isAll
              ? Icons.photo_library_outlined
              : album.isFolder
              ? Icons.folder_outlined
              : Icons.photo_album_outlined,
          size: 20,
          color: AppColors.textSecondary,
        ),
      ),
      title: Text(album.name),
      subtitle: Text(
        album.isFolder
            ? 'Folder + subfolders  ·  ${album.count} ${album.count == 1 ? 'item' : 'items'}'
            : '${album.count} ${album.count == 1 ? 'item' : 'items'}',
        style: const TextStyle(color: AppColors.textSecondary),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

class _LimitedBanner extends StatelessWidget {
  const _LimitedBanner({required this.onManage});

  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.chrome,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.chromeStrong),
      ),
      child: Row(
        children: [
          const Icon(Icons.lock_clock_outlined, color: AppColors.gold),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Limited access: only the photos and videos you approved are visible.',
              style: TextStyle(color: AppColors.textSecondary, height: 1.35),
            ),
          ),
          TextButton(onPressed: onManage, child: const Text('Manage')),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
      ),
      child: Text(
        message,
        style: const TextStyle(color: AppColors.danger, height: 1.35),
      ),
    );
  }
}

class _EmptyAlbums extends StatelessWidget {
  const _EmptyAlbums({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Column(
        children: [
          const Icon(
            Icons.photo_library_outlined,
            size: 38,
            color: AppColors.textSecondary,
          ),
          const SizedBox(height: 12),
          const Text(
            'No videos or photos were found in this library.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => unawaited(onRetry()),
            child: const Text('Refresh albums'),
          ),
        ],
      ),
    );
  }
}

/// Shown when a saved source exists but the platform permission is denied.
class PermissionGateScreen extends StatefulWidget {
  const PermissionGateScreen({
    super.key,
    required this.source,
    required this.photoSource,
    required this.onGranted,
    required this.onChangeSource,
  });

  final MediaSource source;
  final PhotoManagerSource photoSource;
  final ValueChanged<PermissionScope> onGranted;
  final VoidCallback onChangeSource;

  @override
  State<PermissionGateScreen> createState() => _PermissionGateScreenState();
}

class _PermissionGateScreenState extends State<PermissionGateScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _retry() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final scope = await widget.photoSource.requestPermission();
      if (!mounted) {
        return;
      }
      if (scope == PermissionScope.denied) {
        setState(() {
          _busy = false;
          _error = 'Access is still off. Enable it in system settings and try again.';
        });
        return;
      }
      widget.onGranted(scope);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppColors.chrome,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.chromeStrong),
                  ),
                  child: const Icon(
                    Icons.lock_outline,
                    size: 30,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  'Media access needed',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Text(
                  'Local Reels needs access to your photos and videos to build the feed for "${widget.source.displayName}". Nothing leaves this device.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: AppColors.textSecondary, height: 1.45),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  _ErrorBanner(message: _error!),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _busy ? null : _retry,
                  child: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Try again'),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () async {
                    await widget.photoSource.openSystemSettings();
                  },
                  child: const Text('Open system settings'),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: widget.onChangeSource,
                  child: const Text('Choose another source'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
