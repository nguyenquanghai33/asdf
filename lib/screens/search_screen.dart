import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/api_config.dart';
import '../core/constants/app_colors.dart';
import '../models/catalog_filter.dart';
import '../models/movie.dart';
import '../providers/app_providers.dart';
import '../widgets/movie_card.dart';
import '../widgets/shimmer_skeletons.dart';
import 'movie_detail_screen.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final current = _scrollController.position.pixels;
    if (current >= maxScroll - 320) {
      ref.read(catalogControllerProvider.notifier).loadMore();
    }
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 420), () {
      final currentFilter = ref.read(catalogControllerProvider).filter;
      if (currentFilter.keyword != value.trim()) {
        ref.read(catalogControllerProvider.notifier).applyFilter(
              currentFilter.copyWith(keyword: value.trim()),
            );
      }
    });
  }

  void _clearKeyword() {
    _searchController.clear();
    setState(() {});
    final currentFilter = ref.read(catalogControllerProvider).filter;
    ref.read(catalogControllerProvider.notifier).applyFilter(
          currentFilter.copyWith(keyword: ''),
        );
  }

  Future<void> _openFilterSheet() async {
    final current = ref.read(catalogControllerProvider).filter;
    final genres = await ref.read(genresProvider.future);
    final countries = await ref.read(countriesProvider.future);
    if (!mounted) return;

    String selectedType = current.type;
    String selectedCategory = current.categorySlug;
    String selectedCountry = current.countrySlug;
    int? selectedYear = current.year;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Icon(
                          Icons.filter_alt_rounded,
                          color: AppColors.accentRose,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Bộ Lọc Phim Nâng Cao',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () {
                            setModalState(() {
                              selectedType = 'all';
                              selectedCategory = 'all';
                              selectedCountry = 'all';
                              selectedYear = null;
                            });
                          },
                          child: const Text(
                            'Đặt lại',
                            style: TextStyle(color: AppColors.accentRose),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _FilterDropdownRow(
                      label: 'Định dạng',
                      value: selectedType,
                      items: const [
                        DropdownMenuItem(value: 'all', child: Text('Tất cả định dạng')),
                        DropdownMenuItem(value: 'single', child: Text('Phim Lẻ')),
                        DropdownMenuItem(value: 'series', child: Text('Phim Bộ')),
                        DropdownMenuItem(value: 'anime', child: Text('Hoạt Hình / Anime')),
                      ],
                      onChanged: (v) =>
                          setModalState(() => selectedType = v ?? 'all'),
                    ),
                    const SizedBox(height: 12),
                    _FilterDropdownRow(
                      label: 'Thể loại',
                      value: genres.any((g) => g.slug == selectedCategory)
                          ? selectedCategory
                          : 'all',
                      items: [
                        const DropdownMenuItem(
                          value: 'all',
                          child: Text('Tất cả thể loại'),
                        ),
                        ...genres.map(
                          (g) => DropdownMenuItem(
                            value: g.slug,
                            child: Text(g.name),
                          ),
                        ),
                      ],
                      onChanged: (v) =>
                          setModalState(() => selectedCategory = v ?? 'all'),
                    ),
                    const SizedBox(height: 12),
                    _FilterDropdownRow(
                      label: 'Quốc gia',
                      value: countries.any((c) => c.slug == selectedCountry)
                          ? selectedCountry
                          : 'all',
                      items: [
                        const DropdownMenuItem(
                          value: 'all',
                          child: Text('Tất cả quốc gia'),
                        ),
                        ...countries.map(
                          (c) => DropdownMenuItem(
                            value: c.slug,
                            child: Text(c.name),
                          ),
                        ),
                      ],
                      onChanged: (v) =>
                          setModalState(() => selectedCountry = v ?? 'all'),
                    ),
                    const SizedBox(height: 12),
                    _FilterDropdownRow<int?>(
                      label: 'Năm phát hành',
                      value: selectedYear,
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('Tất cả các năm'),
                        ),
                        ...ApiConfig.defaultYears.map(
                          (y) => DropdownMenuItem<int?>(
                            value: y,
                            child: Text('Năm $y'),
                          ),
                        ),
                      ],
                      onChanged: (v) => setModalState(() => selectedYear = v),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          ref
                              .read(catalogControllerProvider.notifier)
                              .applyFilter(
                                current.copyWith(
                                  type: selectedType,
                                  categorySlug: selectedCategory,
                                  countrySlug: selectedCountry,
                                  year: selectedYear,
                                  clearYear: selectedYear == null,
                                ),
                              );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accentRose,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Áp Dụng Bộ Lọc',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(catalogControllerProvider);
    final filter = state.filter;

    if (_searchController.text != filter.keyword &&
        filter.keyword.isEmpty &&
        _searchController.text.isNotEmpty &&
        !FocusScope.of(context).hasFocus) {
      _searchController.text = '';
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tìm Kiếm & Khám Phá'),
        actions: [
          IconButton(
            tooltip: 'Bộ lọc nâng cao',
            onPressed: _openFilterSheet,
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.tune_rounded),
                if (filter.hasActiveFilters)
                  const Positioned(
                    top: -2,
                    right: -2,
                    child: CircleAvatar(
                      radius: 4.5,
                      backgroundColor: AppColors.accentRose,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              textInputAction: TextInputAction.search,
              style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Nhập tên phim, diễn viên, từ khóa...',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppColors.textSecondary,
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        onPressed: _clearKeyword,
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppColors.textSecondary,
                          size: 19,
                        ),
                      )
                    : null,
              ),
            ),
          ),
          _QuickFilterRow(
            filter: filter,
            onSelectType: (type) {
              ref.read(catalogControllerProvider.notifier).applyFilter(
                    filter.copyWith(type: type),
                  );
            },
            onOpenFilters: _openFilterSheet,
            onResetAll: () {
              _searchController.clear();
              ref.read(catalogControllerProvider.notifier).applyFilter(
                    const CatalogFilter(),
                  );
            },
          ),
          const SizedBox(height: 6),
          Expanded(
            child: _buildResultsBody(state),
          ),
        ],
      ),
    );
  }

  Widget _buildResultsBody(CatalogState state) {
    if (state.isLoading && state.items.isEmpty) {
      return const MovieGridShimmer();
    }

    if (state.errorMessage != null && state.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: AppColors.accentRose,
                size: 46,
              ),
              const SizedBox(height: 12),
              Text(
                state.errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: () =>
                    ref.read(catalogControllerProvider.notifier).loadInitial(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentRose,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      );
    }

    if (state.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.movie_filter_outlined,
                size: 52,
                color: AppColors.textMuted,
              ),
              const SizedBox(height: 12),
              const Text(
                'Không tìm thấy phim phù hợp',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Thử từ khóa khác hoặc thay đổi điều kiện thể loại / năm.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.accentRose,
      backgroundColor: AppColors.surface,
      onRefresh: () =>
          ref.read(catalogControllerProvider.notifier).loadInitial(),
      child: GridView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 14,
          crossAxisSpacing: 10,
          childAspectRatio: 0.56,
        ),
        itemCount: state.items.length + (state.isLoadingMore ? 3 : 0),
        itemBuilder: (context, index) {
          if (index >= state.items.length) {
            return Container(
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: AppColors.accentRose,
                  ),
                ),
              ),
            );
          }

          final movie = state.items[index];
          return MovieCard(
            movie: movie,
            width: null,
            onTap: () => _openDetail(movie),
          );
        },
      ),
    );
  }

  void _openDetail(Movie movie) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MovieDetailScreen(
          slug: movie.slug,
          initialMovie: movie,
        ),
      ),
    );
  }
}

class _QuickFilterRow extends StatelessWidget {
  const _QuickFilterRow({
    required this.filter,
    required this.onSelectType,
    required this.onOpenFilters,
    required this.onResetAll,
  });

  final CatalogFilter filter;
  final ValueChanged<String> onSelectType;
  final VoidCallback onOpenFilters;
  final VoidCallback onResetAll;

  @override
  Widget build(BuildContext context) {
    final types = const [
      ('all', 'Tất cả'),
      ('single', 'Phim Lẻ'),
      ('series', 'Phim Bộ'),
      ('anime', 'Hoạt Hình'),
    ];

    return SizedBox(
      height: 38,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        children: [
          for (final entry in types)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(entry.$2),
                selected: filter.type == entry.$1,
                selectedColor: AppColors.accentRose,
                labelStyle: TextStyle(
                  color: filter.type == entry.$1
                      ? Colors.white
                      : AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
                onSelected: (_) => onSelectType(entry.$1),
                showCheckmark: false,
              ),
            ),
          if (filter.categorySlug != 'all')
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(
                avatar: const Icon(Icons.category_rounded, size: 14),
                label: Text(filter.categorySlug),
                onPressed: onOpenFilters,
              ),
            ),
          if (filter.countrySlug != 'all')
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(
                avatar: const Icon(Icons.public_rounded, size: 14),
                label: Text(filter.countrySlug),
                onPressed: onOpenFilters,
              ),
            ),
          if (filter.year != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(
                avatar: const Icon(Icons.calendar_today_rounded, size: 13),
                label: Text('${filter.year}'),
                onPressed: onOpenFilters,
              ),
            ),
          if (filter.hasActiveFilters)
            ActionChip(
              avatar: const Icon(
                Icons.restart_alt_rounded,
                size: 15,
                color: AppColors.accentRose,
              ),
              label: const Text(
                'Đặt lại',
                style: TextStyle(color: AppColors.accentRose),
              ),
              onPressed: onResetAll,
            ),
        ],
      ),
    );
  }
}

class _FilterDropdownRow<T> extends StatelessWidget {
  const _FilterDropdownRow({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<T>(
          initialValue: value,
          items: items,
          onChanged: onChanged,
          dropdownColor: AppColors.surfaceElevated,
          style: const TextStyle(color: AppColors.textPrimary, fontSize: 13.5),
          decoration: InputDecoration(
            filled: true,
            fillColor: AppColors.surfaceElevated,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.border),
            ),
          ),
        ),
      ],
    );
  }
}
