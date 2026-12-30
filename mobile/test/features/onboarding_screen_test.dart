import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/data/media/media_source.dart';
import 'package:local_reels/data/media/photo_manager_source.dart';
import 'package:local_reels/features/onboarding/onboarding_screen.dart';
import 'package:local_reels/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

class _FakePhotoSource extends PhotoManagerSource {
  _FakePhotoSource({
    this.permission = PermissionScope.denied,
    this.albumsToReturn = const [],
  });

  PermissionScope permission;
  List<MediaAlbum> albumsToReturn;
  int permissionQueries = 0;
  int permissionRequests = 0;
  int albumCalls = 0;
  int settingsOpens = 0;

  @override
  Future<PermissionScope> currentPermission() async {
    permissionQueries++;
    return permission;
  }

  @override
  Future<PermissionScope> requestPermission() async {
    permissionRequests++;
    return permission;
  }

  @override
  Future<List<MediaAlbum>> albums() async {
    albumCalls++;
    return albumsToReturn;
  }

  @override
  Future<void> openSystemSettings() async {
    settingsOpens++;
  }
}

void main() {
  testWidgets('onboarding resumes with newly granted permission', (
    tester,
  ) async {
    final source = _FakePhotoSource(
      permission: PermissionScope.denied,
      albumsToReturn: const [
        MediaAlbum(id: 'all', name: 'All media', count: 2, isAll: true),
        MediaAlbum(id: 'camera', name: 'Camera', count: 1, isAll: false),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: OnboardingScreen(photoSource: source, onSourceSelected: (_) {}),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Allow access to photos and videos'), findsOneWidget);
    expect(source.albumCalls, 0);
    final initialQueries = source.permissionQueries;

    source.permission = PermissionScope.full;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(source.permissionQueries, greaterThan(initialQueries));
    expect(source.permissionRequests, 0);
    expect(source.albumCalls, 1);
    expect(find.text('Camera'), findsOneWidget);
  });

  testWidgets('onboarding resumes after permission is revoked', (tester) async {
    final source = _FakePhotoSource(
      permission: PermissionScope.full,
      albumsToReturn: const [
        MediaAlbum(id: 'all', name: 'All media', count: 2, isAll: true),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: OnboardingScreen(photoSource: source, onSourceSelected: (_) {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('All media'), findsOneWidget);

    source.permission = PermissionScope.denied;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(source.permissionRequests, 0);
    expect(find.text('All media'), findsNothing);
    expect(find.text('Try again'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(
        'Media access is off. You can enable it in system settings, then try again.',
      ),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.text(
        'Media access is off. You can enable it in system settings, then try again.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('folder rows only mention subfolders when nested', (
    tester,
  ) async {
    final source = _FakePhotoSource(
      permission: PermissionScope.full,
      albumsToReturn: const [
        MediaAlbum(
          id: 'DCIM',
          name: 'DCIM',
          count: 3,
          isAll: false,
          isFolder: true,
          includesSubfolders: true,
        ),
        MediaAlbum(
          id: 'Download',
          name: 'Download',
          count: 1,
          isAll: false,
          isFolder: true,
          includesSubfolders: false,
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: OnboardingScreen(photoSource: source, onSourceSelected: (_) {}),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Folder + subfolders  ·  3 items'), findsOneWidget);
    expect(find.text('Folder  ·  1 item'), findsOneWidget);
  });

  testWidgets('permission gate resumes and reports granted access', (
    tester,
  ) async {
    final source = _FakePhotoSource(permission: PermissionScope.denied);
    final granted = <PermissionScope>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: PermissionGateScreen(
          source: MediaSource.library(permissionScope: PermissionScope.denied),
          photoSource: source,
          onGranted: granted.add,
          onChangeSource: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(granted, isEmpty);
    expect(source.permissionRequests, 0);

    source.permission = PermissionScope.limited;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(granted, [PermissionScope.limited]);
    expect(source.permissionRequests, 0);
  });

  testWidgets('permission gate refreshes after returning from settings', (
    tester,
  ) async {
    final source = _FakePhotoSource(permission: PermissionScope.denied);
    final granted = <PermissionScope>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: PermissionGateScreen(
          source: MediaSource.library(permissionScope: PermissionScope.denied),
          photoSource: source,
          onGranted: granted.add,
          onChangeSource: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    source.permission = PermissionScope.full;
    await tester.tap(find.text('Open system settings'));
    await tester.pumpAndSettle();

    expect(source.settingsOpens, 1);
    expect(granted, [PermissionScope.full]);
    expect(source.permissionRequests, 0);
  });
}
