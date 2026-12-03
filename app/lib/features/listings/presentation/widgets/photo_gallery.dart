import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/auth/session_cubit.dart';
import '../../../../core/widgets/page_back_button.dart';
import '../../../settings/domain/accounts_repository.dart';
import '../../domain/repositories/photo_marks_repository.dart';
import '../listing_detail_text.dart';
import '../photo_url.dart';
import '../photo_exam_text.dart';
import '../photo_viewer_args.dart';
import 'listing_photo.dart';
import 'photo_tag.dart';
import 'zoomable_photo.dart';
import '../../../../core/localization/localizations.dart';

/// All the listing's photos: swipe or use the arrows, tap to see them
/// full screen. As on Stitch's ad page, [tags] sit at the top left (the
/// site, the first one, stronger; the ad's age) and a strip of thumbnails
/// under the photo picks one.
class const PhotoGallery({
  required final String listingId,
  required final List<String> images,
  final List<String> tags = const [],

  /// Edge to edge at the top of the ad's page on a phone, under its
  /// collapsing bar (N.179): [photoHeight] tall with square corners, a
  /// dark shade [topShade] tall under the bar's buttons, the tags and the
  /// counter at the bottom, no arrows nor enlarge button (a swipe turns
  /// the photo, a tap enlarges it), the thumbnails inset as the page.
  final bool fullBleed = false,
  final double? photoHeight,
  final double topShade = 0,
  super.key,
}) extends StatefulWidget {
  /// The thumbnails' strip under the photo, with its gaps.
  static const thumbnailsHeight = 8 + _ThumbnailsState._size + 8;

  /// How tall the gallery is when edge to edge: the photo, and the strip
  /// when there is more than one photo.
  static double fullBleedHeight(double photoHeight, int photos) =>
      photoHeight + (photos > 1 ? thumbnailsHeight : 0);

  @override
  State<PhotoGallery> createState() => _PhotoGalleryState();
}

class _PhotoGalleryState extends State<PhotoGallery> {
  final _controller = PageController();
  var _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // A route of its own (not a bare Navigator push), so the browser's
  // history has an entry for it: the back gesture closes the photos
  // instead of leaving the listing.
  void _openFullScreen() => context.push(
    AppRoutes.listingPhotos(widget.listingId),
    extra: PhotoViewerArgs(images: widget.images, index: _index).toExtra(),
  );

  void _show(int index) => _controller.animateToPage(
    index,
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOut,
  );

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    final tags = widget.tags;

    final fullBleed = widget.fullBleed;
    final tagRow = Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (i, tag) in tags.indexed) PhotoTag(tag, strong: i == 0),
      ],
    );
    final stack = Stack(
      fit: StackFit.expand,
      children: [
        if (images.isEmpty)
          const ListingPhoto()
        else ...[
          Semantics(
            button: fullBleed,
            label: fullBleed ? context.strings.enlargePhotos : null,
            child: GestureDetector(
              onTap: _openFullScreen,
              child: PageView.builder(
                controller: _controller,
                itemCount: images.length,
                onPageChanged: (index) => setState(() => _index = index),
                itemBuilder: (_, index) => ListingPhoto(url: images[index]),
              ),
            ),
          ),
          if (!fullBleed)
            Positioned(
              left: 8,
              bottom: 8,
              child: _RoundButton(
                icon: Icons.fullscreen,
                tooltip: context.strings.enlargePhotos,
                onPressed: _openFullScreen,
              ),
            ),
        ],
        if (widget.topShade > 0)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: widget.topShade,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    // Black at the very top, where it meets the black
                    // status bar, then the shade, then clear.
                    colors: [
                      AppColors.photoBackdrop,
                      AppColors.photoTopShade,
                      AppColors.photoTopShade.withValues(alpha: 0),
                    ],
                    stops: const [0, 0.3, 1],
                  ),
                ),
              ),
            ),
          ),
        if (images.length > 1)
          _GalleryControls(
            index: _index,
            count: images.length,
            onShow: _show,
            arrows: !fullBleed,
          ),
        if (tags.isNotEmpty)
          Positioned(
            top: fullBleed ? null : 12,
            bottom: fullBleed ? 8 : null,
            left: 12,
            // Clear of the counter at the bottom right.
            right: fullBleed ? 72 : 12,
            child: Align(
              alignment: fullBleed ? Alignment.bottomLeft : Alignment.topLeft,
              child: tagRow,
            ),
          ),
      ],
    );
    final photo = fullBleed
        ? SizedBox(height: widget.photoHeight, child: stack)
        : ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: AspectRatio(aspectRatio: 4 / 3, child: stack),
          );
    if (images.length < 2) return photo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        photo,
        const SizedBox(height: 8),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: fullBleed ? 20 : 0),
          child: _Thumbnails(images: images, selected: _index, onShow: _show),
        ),
      ],
    );
  }
}

/// The row of small photos under the gallery, the one shown outlined in
/// the primary colour. Built as it scrolls: an ad can have 30. Centred
/// under the photo when they all fit (N.133), else it scrolls from the
/// left edge and follows the photo shown: swiping the big photo or using
/// its arrows scrolls the strip so that photo's thumbnail is in view,
/// centred where it can be.
class const _Thumbnails({
  required final List<String> images,
  required final int selected,
  required final ValueChanged<int> onShow,
}) extends StatefulWidget {
  @override
  State<_Thumbnails> createState() => _ThumbnailsState();
}

class _ThumbnailsState extends State<_Thumbnails> {
  static const _size = 56.0;
  static const _width = _size * 4 / 3;
  static const _gap = 8.0;

  final _scroll = ScrollController();

  @override
  void didUpdateWidget(_Thumbnails oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) _reveal(widget.selected);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _reveal(int index) {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    final centred =
        index * (_width + _gap) - (position.viewportDimension - _width) / 2;
    _scroll.animateTo(
      centred.clamp(position.minScrollExtent, position.maxScrollExtent),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final images = widget.images;
    final selected = widget.selected;
    return SizedBox(
      height: _size,
      child: LayoutBuilder(
        builder: (context, constraints) => ListView.separated(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(
            horizontal: _centringInset(images.length, constraints.maxWidth),
          ),
          itemCount: images.length,
          separatorBuilder: (_, _) => const SizedBox(width: _gap),
          itemBuilder: (context, index) => Semantics(
            button: true,
            selected: index == selected,
            label: photoCounterText(index, images.length),
            excludeSemantics: true,
            child: GestureDetector(
              onTap: () => widget.onShow(index),
              child: Container(
                width: _width,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: index == selected
                        ? scheme.primary
                        : scheme.outlineVariant,
                    width: index == selected ? 2 : 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: ListingPhoto(url: photoAtSize(images[index], 160)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Each side's space that centres [count] thumbnails in [width]; none
  /// when they don't fit, so the strip scrolls from the edge.
  static double _centringInset(int count, double width) {
    final strip = count * _width + (count - 1) * _gap;
    return strip < width ? (width - strip) / 2 : 0;
  }
}

/// Arrows on the sides and the "3 / 12" counter. The arrows matter on a
/// computer, where a mouse can't swipe; on a phone's edge-to-edge photo
/// only the counter ([arrows] false).
class const _GalleryControls({
  required final int index,
  required final int count,
  required final ValueChanged<int> onShow,
  final bool arrows = true,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        if (arrows && index > 0)
          Align(
            alignment: Alignment.centerLeft,
            child: _RoundButton(
              icon: Icons.chevron_left,
              tooltip: context.strings.previousPhoto,
              onPressed: () => onShow(index - 1),
            ),
          ),
        if (arrows && index < count - 1)
          Align(
            alignment: Alignment.centerRight,
            child: _RoundButton(
              icon: Icons.chevron_right,
              tooltip: context.strings.nextPhoto,
              onPressed: () => onShow(index + 1),
            ),
          ),
        Positioned(
          right: 8,
          bottom: 8,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.photoCounterScrim,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              child: Text(
                photoCounterText(index, count),
                style: const TextStyle(color: AppColors.onPhoto),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class const _RoundButton({
  required final IconData icon,
  required final String tooltip,
  required final VoidCallback onPressed,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(4),
      child: IconButton(
        icon: Icon(icon),
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: AppColors.photoControlScrim,
          foregroundColor: AppColors.onPhoto,
        ),
      ),
    );
  }
}

/// The photos full screen (route `/deals/<id>/photos`), each one zoomable
/// (pinch, mouse wheel or double tap). Admins can also mark each of the
/// first [markablePhotos] as a problem or fine, for the image model to
/// learn from (P.3).
class const FullScreenGallery({
  required final String listingId,
  required final PhotoViewerArgs args,
  super.key,
}) extends StatefulWidget {
  @override
  State<FullScreenGallery> createState() => _FullScreenGalleryState();
}

class _FullScreenGalleryState extends State<FullScreenGallery> {
  late final _controller = PageController(initialPage: widget.args.index);
  late var _index = widget.args.index;
  // While a photo is zoomed a drag moves it, not to the next photo.
  var _zoomed = false;
  // The admin's marks by photo; null: not an admin (or not loaded).
  Map<int, bool>? _marks;

  @override
  void initState() {
    super.initState();
    _loadMarks();
  }

  Future<void> _loadMarks() async {
    if (!getIt<SessionCubit>().state.signedIn) return;
    try {
      if (!await getIt<AccountsRepository>().isAdmin()) return;
      final marks = await getIt<PhotoMarksRepository>().marks(widget.listingId);
      if (mounted) setState(() => _marks = marks);
    } on Object {
      // Without the marks the photos are only shown, as for everyone.
    }
  }

  Future<void> _mark(int photo, bool? problem) async {
    final marks = _marks;
    if (marks == null) return;
    final before = marks[photo];
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.strings.photoMarkFailed;
    setState(() => _marks = _withMark(marks, photo, problem));
    try {
      await getIt<PhotoMarksRepository>().setMark(
        widget.listingId,
        photo,
        problem,
      );
    } on Object {
      if (!mounted) return;
      setState(() => _marks = _withMark(_marks!, photo, before));
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  static Map<int, bool> _withMark(
    Map<int, bool> marks,
    int photo,
    bool? mark,
  ) => {
    for (final e in marks.entries)
      if (e.key != photo) e.key: e.value,
    photo: ?mark,
  };

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _setZoomed(bool zoomed) {
    if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
  }

  @override
  Widget build(BuildContext context) {
    final images = widget.args.images;
    final marks = _marks;

    return Scaffold(
      backgroundColor: AppColors.photoBackdrop,
      bottomNavigationBar: marks != null && _index < markablePhotos
          ? _PhotoMarkBar(
              mark: marks[_index],
              onChanged: (problem) => _mark(_index, problem),
            )
          : null,
      appBar: AppBar(
        leading: CloseButton(
          onPressed: () => goBack(
            context,
            fallback: AppRoutes.listingDetail(widget.listingId),
          ),
        ),
        backgroundColor: AppColors.photoBackdrop,
        foregroundColor: AppColors.onPhoto,
        systemOverlayStyle: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: AppColors.photoBackdrop,
        ),
      ),
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              controller: _controller,
              physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
              itemCount: images.length,
              // The arrows still turn the page; the new photo starts at 1x.
              onPageChanged: (index) => setState(() {
                _index = index;
                _zoomed = false;
              }),
              itemBuilder: (_, index) =>
                  ZoomablePhoto(url: images[index], onZoomChanged: _setZoomed),
            ),
            if (images.length > 1)
              _GalleryControls(
                index: _index,
                count: images.length,
                onShow: (index) => _controller.animateToPage(
                  index,
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// An admin's mark on the photo shown: a problem or fine; tapping the one
/// chosen clears it.
class const _PhotoMarkBar({
  required final bool? mark,
  required final ValueChanged<bool?> onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final mark = this.mark;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              strings.photoMarkTitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.onPhoto),
            ),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(
                  value: true,
                  label: Text(strings.problem),
                  icon: const Icon(Icons.report_outlined),
                ),
                ButtonSegment(
                  value: false,
                  label: Text(strings.photoMarkFine),
                  icon: const Icon(Icons.check),
                ),
              ],
              selected: {?mark},
              emptySelectionAllowed: true,
              onSelectionChanged: (selected) =>
                  onChanged(selected.isEmpty ? null : selected.first),
              style: SegmentedButton.styleFrom(
                backgroundColor: AppColors.photoControlScrim,
                foregroundColor: AppColors.onPhoto,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
