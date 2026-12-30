import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../data/media/media_source.dart';
import '../../data/media/photo_manager_source.dart';
import '../../theme/app_theme.dart';
import '../../widgets/local_reels_ui.dart';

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

class _OnboardingScreenState extends State<OnboardingScreen>
    with WidgetsBindingObserver {
  PermissionScope? _permission;
  List<MediaAlbum>? _albums;
  bool _loading = false;
  bool _requested = false;
  String? _error;
  int _permissionVersion = 0;
  int _albumVersion = 0;

  static const _deniedMessage =
      'Media access is off. You can enable it in system settings, then try again.';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadExistingPermission());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_loadExistingPermission());
    }
  }

  Future<void> _loadExistingPermission() async {
    final version = ++_permissionVersion;
    try {
      final scope = await widget.photoSource.currentPermission();
      if (!mounted || version != _permissionVersion) {
        return;
      }
      if (scope == PermissionScope.full || scope == PermissionScope.limited) {
        setState(() {
          _permission = scope;
          _error = null;
        });
        await _loadAlbums();
        return;
      }
      final hadAccess =
          _permission == PermissionScope.full ||
          _permission == PermissionScope.limited ||
          _albums != null;
      _albumVersion++;
      if (hadAccess) {
        setState(() {
          _permission = PermissionScope.denied;
          _requested = true;
          _albums = null;
          _loading = false;
          _error = _deniedMessage;
        });
      }
    } catch (error) {
      if (mounted && version == _permissionVersion) {
        setState(() => _error = error.toString());
      }
    }
  }

  Future<void> _requestAccess() async {
    final version = ++_permissionVersion;
    setState(() {
      _loading = true;
      _requested = true;
      _error = null;
    });
    try {
      final scope = await widget.photoSource.requestPermission();
      if (!mounted || version != _permissionVersion) {
        return;
      }
      if (scope == PermissionScope.denied) {
        _albumVersion++;
        setState(() {
          _permission = scope;
          _albums = null;
          _loading = false;
          _error = _deniedMessage;
        });
        return;
      }
      setState(() {
        _permission = scope;
        _loading = false;
      });
      await _loadAlbums();
    } catch (error) {
      if (mounted && version == _permissionVersion) {
        setState(() {
          _loading = false;
          _error = error.toString();
        });
      }
    }
  }

  Future<void> _loadAlbums() async {
    final version = ++_albumVersion;
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final albums = await widget.photoSource.albums();
      if (!mounted || version != _albumVersion) {
        return;
      }
      setState(() {
        _albums = albums;
        _loading = false;
      });
    } catch (error) {
      if (mounted && version == _albumVersion) {
        setState(() {
          _loading = false;
          _error = error.toString();
        });
      }
    }
  }

  Future<void> _openSettings() async {
    await widget.photoSource.openSystemSettings();
    if (!mounted) {
      return;
    }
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

  void _showPrivacy() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.chrome,
      barrierColor: AppColors.scrim,
      builder: (context) {
        final maxHeight = MediaQuery.sizeOf(context).height * 0.85;
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.hairline,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Offline and private',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Local Reels never needs a connection. It reads the media you choose, stores its small local database, and nothing else.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const _PrivacyRow(
                    icon: Icons.wifi_off_rounded,
                    title: 'No network requests',
                    body: 'There is no account, no server, and no analytics. The app ships without the INTERNET permission.',
                  ),
                  const _PrivacyRow(
                    icon: Icons.folder_open_rounded,
                    title: 'Read-only access',
                    body: 'Your photos and videos are never moved, renamed, edited, or deleted.',
                  ),
                  const _PrivacyRow(
                    icon: Icons.shield_outlined,
                    title: 'Yours to revoke',
                    body: 'Photo and video access can be changed at any time in system settings.',
                    last: true,
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Got it'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final albums = _albums;
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Stack(
        children: [
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AmbientBeam(height: 340),
          ),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
              children: [
                const LocalReelsWordmark(),
                const SizedBox(height: 22),
                const Center(
                  child: CustomPaint(
                    size: Size.square(184),
                    painter: _LensPainter(),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Your library. Your screen.\nNothing leaves this device.',
                  style: theme.textTheme.displaySmall,
                ),
                const SizedBox(height: 14),
                Text(
                  'Local Reels plays the photos and videos already on your phone as one full-screen reel. No account, no upload, no network.',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 26),
                if (albums == null) ...[
                  FilledButton(
                    onPressed: _loading ? null : _requestAccess,
                    child: _loading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.canvas,
                            ),
                          )
                        : Text(
                            _permission == null
                                ? 'Allow access to photos and videos'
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
                  const SizedBox(height: 10),
                  Center(
                    child: TextButton(
                      onPressed: _showPrivacy,
                      child: const Text('How offline and privacy work'),
                    ),
                  ),
                  if (_permission == PermissionScope.limited) ...[
                    const SizedBox(height: 8),
                    _LimitedBanner(onManage: _openSettings),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    _ErrorBanner(message: _error!),
                  ],
                  const SizedBox(height: 20),
                  const _PrivacyCard(),
                ] else ...[
                  Row(
                    children: [
                      const Expanded(child: AppSectionLabel('Choose a source')),
                      TextButton(
                        onPressed: _loading ? null : _loadAlbums,
                        child: const Text('Refresh'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_permission == PermissionScope.limited) ...[
                    _LimitedBanner(onManage: _openSettings),
                    const SizedBox(height: 10),
                  ],
                  if (_error != null) ...[
                    _ErrorBanner(message: _error!),
                    const SizedBox(height: 10),
                  ],
                  if (albums.isEmpty)
                    _EmptyAlbums(onRetry: _loadAlbums)
                  else
                    AppCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < albums.length; i++) ...[
                            _AlbumTile(
                              album: albums[i],
                              onTap: () => _select(albums[i]),
                            ),
                            if (i != albums.length - 1)
                              const Divider(height: 1, indent: 66),
                          ],
                        ],
                      ),
                    ),
                  const SizedBox(height: 18),
                  Center(
                    child: TextButton(
                      onPressed: _showPrivacy,
                      child: const Text('How offline and privacy work'),
                    ),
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
        ],
      ),
    );
  }
}

class _LensPainter extends CustomPainter {
  const _LensPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final hairline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = AppColors.hairline;
    final lacquer = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = AppColors.chromeStrong;
    final dust = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = AppColors.textSecondary;
    final amber = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = AppColors.gold;

    canvas.drawCircle(center, 84, hairline);
    canvas.drawCircle(center, 58, lacquer);
    canvas.drawCircle(center, 22, hairline);

    final r = 84.0;
    for (final angle in [0.0, math.pi / 2, math.pi, 3 * math.pi / 2]) {
      final inner = Offset(
        center.dx + 26 * math.cos(angle),
        center.dy + 26 * math.sin(angle),
      );
      final outer = Offset(
        center.dx + r * math.cos(angle),
        center.dy + r * math.sin(angle),
      );
      canvas.drawLine(inner, outer, dust);
    }

    canvas.drawLine(center, Offset(center.dx, center.dy - 84), amber);
    canvas.drawLine(
      center,
      Offset(
        center.dx + 58 * math.cos(-0.72),
        center.dy + 58 * math.sin(-0.72),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = AppColors.gold.withValues(alpha: 0.5),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PrivacyCard extends StatelessWidget {
  const _PrivacyCard();

  @override
  Widget build(BuildContext context) {
    return const AppCard(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          _PrivacyRow(
            icon: Icons.wifi_off_rounded,
            title: 'Works offline',
            body:
                'Nothing is fetched or sent. The app never needs a connection.',
          ),
          _PrivacyRow(
            icon: Icons.person_off_outlined,
            title: 'No account, no upload',
            body: 'There is no sign-in and no social graph. Your files stay where they are.',
          ),
          _PrivacyRow(
            icon: Icons.shield_outlined,
            title: 'Access you can take back',
            body:
                'Revoke photo and video access in system settings at any time.',
            last: true,
          ),
        ],
      ),
    );
  }
}

class _PrivacyRow extends StatelessWidget {
  const _PrivacyRow({
    required this.icon,
    required this.title,
    required this.body,
    this.last = false,
  });

  final IconData icon;
  final String title;
  final String body;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: AppColors.hairline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.gold),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall),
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: AppColors.chromeStrong,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.hairline),
        ),
        child: Icon(
          album.isAll
              ? Icons.photo_library_outlined
              : album.isFolder
              ? Icons.folder_outlined
              : Icons.photo_album_outlined,
          size: 19,
          color: AppColors.gold,
        ),
      ),
      title: Text(album.name),
      subtitle: Text(
        [
          if (album.isFolder)
            album.includesSubfolders ? 'Folder + subfolders' : 'Folder',
          '${album.count} ${album.count == 1 ? 'item' : 'items'}',
        ].join('  ·  '),
        style: const TextStyle(color: AppColors.textSecondary),
      ),
      trailing: const Icon(
        Icons.chevron_right,
        size: 20,
        color: AppColors.textSecondary,
      ),
      onTap: onTap,
    );
  }
}

class _LimitedBanner extends StatelessWidget {
  const _LimitedBanner({required this.onManage});

  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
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
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.roseSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.roseLine),
      ),
      child: Text(
        message,
        style: const TextStyle(color: AppColors.rose, height: 1.35),
      ),
    );
  }
}

class _EmptyAlbums extends StatelessWidget {
  const _EmptyAlbums({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.chromeStrong,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.hairline),
            ),
            child: const Icon(
              Icons.video_library_outlined,
              size: 24,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'No photos or videos yet',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          const Text(
            'Take a clip or save a photo to this phone, then rescan the library.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => unawaited(onRetry()),
            child: const Text('Rescan library'),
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

class _PermissionGateScreenState extends State<PermissionGateScreen>
    with WidgetsBindingObserver {
  bool _busy = false;
  String? _error;
  int _permissionVersion = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshPermission());
    }
  }

  Future<void> _refreshPermission() async {
    final version = ++_permissionVersion;
    try {
      final scope = await widget.photoSource.currentPermission();
      if (!mounted || version != _permissionVersion) {
        return;
      }
      if (scope != PermissionScope.denied) {
        widget.onGranted(scope);
      }
    } catch (_) {
      // Keep the current prompt when a non-prompting check fails.
    }
  }

  Future<void> _retry() async {
    final version = ++_permissionVersion;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final scope = await widget.photoSource.requestPermission();
      if (!mounted || version != _permissionVersion) {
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
      if (mounted && version == _permissionVersion) {
        setState(() {
          _busy = false;
          _error = error.toString();
        });
      }
    }
  }

  Future<void> _openSettings() async {
    await widget.photoSource.openSystemSettings();
    if (!mounted) {
      return;
    }
    await _refreshPermission();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Stack(
        children: [
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AmbientBeam(height: 320),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const LocalReelsWordmark(),
                  const SizedBox(height: 36),
                  Center(
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: AppColors.chrome,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.hairline),
                      ),
                      child: const Icon(
                        Icons.lock_outline,
                        size: 28,
                        color: AppColors.gold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Media access needed',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Local Reels needs access to your photos and videos to build the feed for "${widget.source.displayName}". Nothing leaves this device.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                      height: 1.45,
                    ),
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
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.canvas,
                            ),
                          )
                        : const Text('Try again'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: _busy ? null : () => unawaited(_openSettings()),
                    child: const Text('Open system settings'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: widget.onChangeSource,
                    child: const Text('Choose another source'),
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
