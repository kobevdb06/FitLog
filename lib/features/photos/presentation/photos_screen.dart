import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/database.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/util/paths.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/messages.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/step_page.dart';
import '../../../routing/routes.dart';
import '../../../core/photos/photo_store.dart';
import '../domain/photo_grouping.dart';
import 'photo_detail_sheet.dart';
import 'photo_providers.dart';
import '../../../core/widgets/photo_image.dart';
import '../../../core/widgets/fit_camera_view.dart';
import '../../../core/widgets/appear.dart';

/// Progress photos, grouped by month and day.
class PhotosScreen extends ConsumerStatefulWidget {
  const PhotosScreen({super.key});

  @override
  ConsumerState<PhotosScreen> createState() => _PhotosScreenState();
}

class _PhotosScreenState extends ConsumerState<PhotosScreen> {
  /// Which photographs are ticked, or null when you are not choosing.
  ///
  /// A set rather than a flag plus a list: the tiles ask "am I in it" far more
  /// often than anything asks for the order, and the order is the order they
  /// were taken, which the comparison works out for itself.
  Set<String>? _chosen;

  bool get _choosing => _chosen != null;

  void _startChoosing(List<ProgressPhotoRow> newestFirst) {
    // Not from nothing: the two most recent of the pose you have most of is
    // the comparison people are after, and it is the one this screen used to
    // make for you. You can still untick either.
    setState(() => _chosen = defaultComparison(newestFirst).toSet());
  }

  void _toggle(String id) {
    final chosen = _chosen;
    if (chosen == null) return;

    if (chosen.contains(id)) {
      setState(() => chosen.remove(id));
      return;
    }
    if (chosen.length >= kMaxComparedPhotos) {
      showMessage(
        context,
        MessageKind.info,
        'Hoogstens $kMaxComparedPhotos foto\'s tegelijk',
      );
      return;
    }
    setState(() => chosen.add(id));
  }

  @override
  Widget build(BuildContext context) {
    final photos = ref.watch(progressPhotosProvider);
    final paths = ref.watch(appPathsProvider).value;
    final list = photos.value ?? const [];
    final chosen = _chosen;

    return Scaffold(
      appBar: AppBar(
        title: Text(_choosing ? 'Kies foto\'s' : 'Foto\'s'),
        leading: _choosing
            ? IconButton(
                tooltip: 'Stoppen met kiezen',
                onPressed: () => setState(() => _chosen = null),
                icon: const Icon(Icons.close),
              )
            : null,
        actions: [
          if (!_choosing && list.isNotEmpty)
            IconButton(
              tooltip: 'Foto toevoegen',
              onPressed: () => _add(context, ref),
              icon: const Icon(Icons.add),
            ),
        ],
      ),
      bottomNavigationBar: chosen == null
          ? list.length < 2 || paths == null
                ? null
                : BottomButtons(
                    children: [
                      OutlinedButton(
                        onPressed: () => _startChoosing(list),
                        child: const Text('Foto\'s vergelijken'),
                      ),
                    ],
                  )
          : BottomButtons(
              children: [
                FilledButton(
                  // Below two there is nothing to compare, and a button that
                  // explains why it did nothing is worse than one you can see
                  // is not ready.
                  onPressed: chosen.length < 2
                      ? null
                      : () {
                          setState(() => _chosen = null);
                          context.push(Routes.photoCompareOf(chosen));
                        },
                  child: Text(
                    chosen.length < 2
                        ? 'Vergelijk foto\'s'
                        : 'Vergelijk ${chosen.length} foto\'s',
                  ),
                ),
              ],
            ),
      body: Arriving(
        child: photos.when(
          loading: () => const PageLoading(),
          error: (error, _) => ErrorState(
            error: error,
            onRetry: () => ref.invalidate(progressPhotosProvider),
          ),
          data: (list) {
            // The documents directory is still being resolved; showing the
            // empty state here would claim there are no photos when there are.
            if (paths == null) {
              return const PageLoading();
            }
            if (list.isEmpty) {
              return EmptyState(
                icon: Icons.photo_camera_outlined,
                title: 'Nog geen foto\'s',
                message:
                    'Een foto om de paar weken laat verandering zien die de '
                    'weegschaal mist.',
                actionLabel: 'Foto toevoegen',
                onAction: () => _add(context, ref),
              );
            }

            return ListView(
              padding: EdgeInsets.only(
                bottom: AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: kPageInset),
                  child: Text(
                    _choosing
                        ? 'Twee of meer, om naast elkaar te zetten'
                        : _howMany(list),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 14,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                for (final month in groupPhotos(list)) ...[
                  // One day in a month is said beside the month; more than one
                  // each get their own line.
                  SectionHeader(
                    Formatters.monthYear(month.month),
                    note: month.days.length == 1
                        ? Formatters.weekdayDayMonthShort(month.days.single.day)
                        : null,
                  ),
                  for (final day in month.days) ...[
                    if (month.days.length > 1) _DayHeader(day: day.day),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                      child: GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: day.photos.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              mainAxisSpacing: AppSpacing.sm,
                              crossAxisSpacing: AppSpacing.sm,
                              childAspectRatio: 0.72,
                            ),
                        itemBuilder: (context, index) {
                          final photo = day.photos[index];
                          return _PhotoTile(
                            photo: photo,
                            paths: paths,
                            chosen: chosen?.contains(photo.id),
                            onChoose: () => _toggle(photo.id),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  /// `12 foto's sinds september`, the year with it when it is another one.
  static String _howMany(List<ProgressPhotoRow> newestFirst) {
    final first = DateTime.fromMillisecondsSinceEpoch(newestFirst.last.takenAt);
    final month = Formatters.monthName(first);
    final since = first.year == DateTime.now().year
        ? month
        : '$month ${first.year}';
    return newestFirst.length == 1
        ? 'Eén foto, van $since'
        : '${newestFirst.length} foto\'s sinds $since';
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final pose = await pickPose(context);
    if (pose == null || !context.mounted) return;

    final source = await showAppSheet<ImageSource>(
      context: context,
      title: 'Waar komt de foto vandaan?',
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Nu een foto maken'),
            onTap: () => Navigator.of(context).pop(ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Uit de galerij kiezen'),
            onTap: () => Navigator.of(context).pop(ImageSource.gallery),
          ),
        ],
      ),
    );
    if (source == null || !context.mounted) return;
    // The camera is FitLog's own, with the one at the front a tap away
    // (DECISIONS 341).
    String? taken;
    if (source == ImageSource.camera) {
      taken = await takeFitPhoto(
        context,
        title: 'Voortgangsfoto: ${pose.label.toLowerCase()}',
        gallery: false,
      );
      if (taken == null || !context.mounted) return;
    }

    try {
      await ref
          .read(photoActionsProvider)
          .add(source: source, pose: pose, taken: taken);
    } on UnreadableImageException {
      if (context.mounted) {
        showMessage(
          context,
          MessageKind.failed,
          'Dat bestand kon niet als foto gelezen worden',
        );
      }
    } on Object catch (error) {
      if (context.mounted) {
        showMessage(
          context,
          MessageKind.failed,
          'Foto opslaan lukte niet',
          detail: '$error',
        );
      }
    }
  }
}

/// The day above one row of tiles.
///
/// Smaller than the month above it: the month is where you are in the list,
/// the day is which pictures belong together.
class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final relative = Formatters.relativeDay(day);
    final recent = relative == Formatters.date(day) ? null : relative;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        kPageInset,
        AppSpacing.md,
        kPageInset,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Text(
            Formatters.weekdayDayMonth(day),
            style: theme.textTheme.bodyLarge,
          ),
          // Only while it still means something. Past a week `relativeDay`
          // falls back to the date, and repeating the date next to the date
          // says nothing.
          if (recent != null) ...[
            const SizedBox(width: AppSpacing.sm),
            Text(
              recent.toLowerCase(),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PhotoTile extends ConsumerWidget {
  const _PhotoTile({
    required this.photo,
    required this.paths,
    required this.chosen,
    required this.onChoose,
  });

  final ProgressPhotoRow photo;
  final AppPaths paths;

  /// Null while you are not choosing, which is also when a tap opens the photo
  /// and a long press offers to delete it.
  final bool? chosen;
  final VoidCallback onChoose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final file = paths.photoFile(photo.fileName);
    final choosing = chosen != null;

    return Semantics(
      label:
          'Foto, ${PhotoPose.fromWire(photo.pose).label}, '
          '${Formatters.date(DateTime.fromMillisecondsSinceEpoch(photo.takenAt))}',
      button: true,
      selected: chosen ?? false,
      child: GestureDetector(
        onTap: choosing
            ? onChoose
            : () => showPhotoDetail(
                context,
                photoId: photo.id,
                takenAt: DateTime.fromMillisecondsSinceEpoch(photo.takenAt),
              ),
        // Deleting stays on the long press it has always been on, and steps
        // aside entirely while you are choosing: one tick away from a
        // confirmation you did not ask for is too close.
        onLongPress: choosing
            ? null
            : () async {
                final ok = await confirm(
                  context,
                  title: 'Foto verwijderen?',
                  message: 'De foto wordt van je toestel verwijderd.',
                  confirmLabel: 'Verwijderen',
                  destructive: true,
                );
                if (ok) await ref.read(photoActionsProvider).delete(photo);
              },
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              photoImage(
                file,
                fit: BoxFit.cover,
                cacheWidth: 320,
                errorBuilder: (context, error, stack) =>
                    const MissingPhotoPlaceholder(),
              ),
              if (choosing)
                Positioned(
                  top: AppSpacing.sm,
                  right: AppSpacing.sm,
                  child: _Tick(
                    key: ValueKey(chosen! ? 'chosen' : 'open'),
                    chosen: chosen!,
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.sm,
                  ),
                  // Dark under the words whatever the photo is of, and gone
                  // above them.
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0, 0.45],
                      colors: [Color(0x00000000), Color(0xA6000000)],
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          // The date is gone: the day above the grid already
                          // says it, on every tile underneath it.
                          PhotoPose.fromWire(photo.pose).label,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.fade,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      // Small marks for what is behind the picture, so a note
                      // you wrote is not invisible until you open it.
                      if (photo.workoutId != null)
                        const Icon(
                          Icons.fitness_center,
                          size: 12,
                          color: Colors.white70,
                        ),
                      if (photo.note != null && photo.note!.trim().isNotEmpty)
                        const Padding(
                          padding: EdgeInsets.only(left: 3),
                          child: Icon(
                            Icons.sticky_note_2_outlined,
                            size: 12,
                            color: Colors.white70,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Whether a photo is one of the ones you picked: a round mark that shows on
/// a light photo and a dark one alike.
class _Tick extends StatelessWidget {
  const _Tick({super.key, required this.chosen});

  final bool chosen;

  @override
  Widget build(BuildContext context) => Container(
    width: 28,
    height: 28,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: chosen ? Colors.white : Colors.black.withValues(alpha: 0.35),
      border: Border.all(color: Colors.white, width: 2),
    ),
    child: chosen
        ? const Icon(Icons.check, size: 16, color: Colors.black)
        : null,
  );
}
