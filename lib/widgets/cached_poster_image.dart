import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shimmer/shimmer.dart';
import '../core/constants/app_colors.dart';

class CachedPosterImage extends StatelessWidget {
  const CachedPosterImage({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius,
  });

  final String imageUrl;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final image = CachedNetworkImage(
      imageUrl: imageUrl,
      width: width,
      height: height,
      fit: fit,
      memCacheWidth: width != null && width!.isFinite ? (width! * 2).toInt() : 420,
      fadeInDuration: const Duration(milliseconds: 180),
      placeholder: (context, url) => Shimmer.fromColors(
        baseColor: AppColors.surfaceElevated,
        highlightColor: AppColors.surfaceHighlight,
        child: Container(
          width: width,
          height: height,
          color: AppColors.surfaceElevated,
        ),
      ),
      errorWidget: (context, url, error) => Container(
        width: width,
        height: height,
        color: AppColors.surfaceElevated,
        alignment: Alignment.center,
        child: const Icon(
          Icons.movie_creation_outlined,
          color: AppColors.textMuted,
          size: 28,
        ),
      ),
    );

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: image);
    }
    return image;
  }
}
