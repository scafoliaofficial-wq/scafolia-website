import '../../core/site_info.dart';
import '../../core/text/site_text.dart';

/// The caption of the video that ships with the website.
const defaultHomeVideoCaption =
    'Driftwood, Java fern and cardinal tetras in one of our tanks.';

/// Longest caption, also enforced by the database.
const maxHomeVideoCaption = 160;

/// The tank video beside "What we create" on the home page: either the one
/// that ships with the website, or one uploaded in the admin.
class HomeVideo {
  /// The video that ships with the website.
  const HomeVideo.builtIn({this.caption = defaultHomeVideoCaption})
    : videoPath = SiteInfo.tankVideo,
      posterPath = SiteInfo.tankVideoPoster,
      isCustom = false;

  const HomeVideo.uploaded({
    required this.videoPath,
    required this.posterPath,
    this.caption = '',
  }) : isCustom = true;

  /// From the single `home_video` row; no row means the built-in video.
  factory HomeVideo.fromRow(Map<String, dynamic>? row) {
    final video = row?['video_path'] as String?;
    final poster = row?['poster_path'] as String?;
    final caption = row?['caption'] as String?;
    return video == null || poster == null
        ? HomeVideo.builtIn(caption: caption ?? defaultHomeVideoCaption)
        : HomeVideo.uploaded(
            videoPath: video,
            posterPath: poster,
            caption: caption ?? '',
          );
  }

  final String videoPath;
  final String posterPath;

  /// Shown under the video; empty for none.
  final String caption;
  final bool isCustom;

  /// What screen readers announce.
  String get semanticLabel => !isCustom
      ? tx('a11y.video_original')
      : caption.isEmpty
      ? tx('a11y.video_custom')
      : caption;

  HomeVideo withCaption(String caption) => isCustom
      ? HomeVideo.uploaded(
          videoPath: videoPath,
          posterPath: posterPath,
          caption: caption,
        )
      : HomeVideo.builtIn(caption: caption);

  Map<String, dynamic> toRow() {
    final text = caption.trim();
    return {
      'id': 1,
      'video_path': isCustom ? videoPath : null,
      'poster_path': isCustom ? posterPath : null,
      'caption': !isCustom && text == defaultHomeVideoCaption ? null : text,
    };
  }
}
