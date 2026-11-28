import 'package:material_ui/material_ui.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/formatters.dart';
import '../models/episode.dart';

class ServerAndEpisodeSelector extends StatelessWidget {
  const ServerAndEpisodeSelector({
    super.key,
    required this.servers,
    required this.selectedServerIndex,
    required this.selectedEpisodeSlug,
    required this.onServerSelected,
    required this.onEpisodeSelected,
  });

  final List<ServerGroup> servers;
  final int selectedServerIndex;
  final String? selectedEpisodeSlug;
  final ValueChanged<int> onServerSelected;
  final ValueChanged<Episode> onEpisodeSelected;

  @override
  Widget build(BuildContext context) {
    if (servers.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: const Center(
          child: Text(
            'Phim hiện chưa có link phát. Vui lòng thử lại sau.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
        ),
      );
    }

    final safeServerIdx = selectedServerIndex.clamp(0, servers.length - 1);
    final activeServer = servers[safeServerIdx];
    final episodes = activeServer.episodes;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.dns_rounded, color: AppColors.accentRose, size: 18),
              const SizedBox(width: 8),
              const Text(
                'Nguồn Phát / Server',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (activeServer.prefersNativePlayer
                          ? AppColors.accentEmerald
                          : AppColors.accentAmber)
                      .withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  activeServer.prefersNativePlayer
                      ? 'Player Native (Mượt)'
                      : 'WebView Cô Lập',
                  style: TextStyle(
                    color: activeServer.prefersNativePlayer
                        ? AppColors.accentEmerald
                        : AppColors.accentAmber,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List.generate(servers.length, (idx) {
                final srv = servers[idx];
                final isSelected = idx == safeServerIdx;
                final isNative = srv.prefersNativePlayer;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    onTap: () => onServerSelected(idx),
                    borderRadius: BorderRadius.circular(11),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        gradient: isSelected
                            ? const LinearGradient(
                                colors: [AppColors.primary, AppColors.accentRose],
                              )
                            : null,
                        color: isSelected ? null : AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: isSelected
                              ? Colors.transparent
                              : AppColors.border,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isNative
                                ? Icons.bolt_rounded
                                : Icons.language_rounded,
                            size: 14,
                            color: isSelected
                                ? Colors.white
                                : (isNative
                                    ? AppColors.accentEmerald
                                    : AppColors.accentAmber),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            srv.fullDisplayName,
                            style: TextStyle(
                              color: isSelected
                                  ? Colors.white
                                  : AppColors.textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Danh sách tập (${episodes.length})',
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'Chọn tập để phát',
                style: TextStyle(
                  color: AppColors.textMuted.withValues(alpha: 0.9),
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 82,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.05,
            ),
            itemCount: episodes.length,
            itemBuilder: (context, index) {
              final ep = episodes[index];
              final isSelected = ep.slug == selectedEpisodeSlug;
              return InkWell(
                onTap: () => onEpisodeSelected(ep),
                borderRadius: BorderRadius.circular(10),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.accentRose
                        : AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.accentRose
                          : AppColors.border,
                    ),
                  ),
                  child: Text(
                    Formatters.shortEpisodeLabel(ep.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isSelected ? Colors.white : AppColors.textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
