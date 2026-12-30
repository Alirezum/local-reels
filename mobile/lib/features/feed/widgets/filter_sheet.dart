import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/folder_paths.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/local_reels_ui.dart';
import '../../feed/feed_controller.dart';

/// Bottom sheet for the persisted folder and favorites feed filters.
class FilterSheet extends StatelessWidget {
  const FilterSheet({super.key, required this.controller});

  final FeedController controller;

  static Future<void> show(BuildContext context, FeedController controller) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.chrome,
      barrierColor: AppColors.scrim,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.sheet),
        ),
        side: BorderSide(color: AppColors.hairline),
      ),
      builder: (_) => FilterSheet(controller: controller),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final theme = Theme.of(context);
        final options = controller.folderOptions;
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.84,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.hairline,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 10, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Feed filters',
                              style: theme.textTheme.titleLarge,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              controller.filterActive
                                  ? 'Only matching media appears in the feed.'
                                  : 'Everything in this source appears in the feed.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close filters',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                  secondary: Icon(
                    controller.filter.favoritesOnly
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: controller.filter.favoritesOnly
                        ? AppColors.rose
                        : AppColors.textSecondary,
                  ),
                  title: const Text('Favorites only'),
                  subtitle: const Text(
                    'Show only media you marked as a favorite.',
                  ),
                  value: controller.filter.favoritesOnly,
                  onChanged: (value) =>
                      unawaited(controller.setFavoritesOnly(value)),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
                  child: AppSectionLabel(
                    'Folders',
                    trailing: Text(
                      '${controller.eligibleCount} eligible',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.textSecondary,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ),
                Flexible(
                  child: options.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'No folders are available in this source yet.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        )
                      : ListView.builder(
                          shrinkWrap: true,
                          padding: EdgeInsets.zero,
                          itemCount: options.length,
                          itemBuilder: (context, index) {
                            final option = options[index];
                            final selected = controller.filter.folders.contains(
                              option.name,
                            );
                            final label = option.name == rootFolder
                                ? 'Root folder'
                                : option.name;
                            return CheckboxListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 20,
                              ),
                              value: selected,
                              onChanged: (_) => unawaited(
                                controller.toggleFolder(option.name),
                              ),
                              secondary: Icon(
                                selected
                                    ? Icons.folder_rounded
                                    : Icons.folder_outlined,
                                color: selected
                                    ? AppColors.gold
                                    : AppColors.textSecondary,
                              ),
                              title: Text(label),
                              subtitle: Text(
                                [
                                  '${option.count} ${option.count == 1 ? 'item' : 'items'}',
                                  if (option.includesSubfolders)
                                    'includes subfolders',
                                ].join('  ·  '),
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              controlAffinity: ListTileControlAffinity.trailing,
                            );
                          },
                        ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Row(
                    children: [
                      TextButton(
                        onPressed: controller.filterActive
                            ? () => unawaited(controller.clearFilters())
                            : null,
                        child: const Text('Clear all'),
                      ),
                      const Spacer(),
                      FilledButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Done'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
