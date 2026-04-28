import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/shared/infinite_list/paged_state.dart';
import 'package:str_mobile/shared/widgets/app_empty_state.dart';
import 'package:str_mobile/shared/widgets/app_error_view.dart';
import 'package:str_mobile/shared/widgets/app_skeleton.dart';

/// Sliver-based infinite list helper: triggers `onLoadMore` when user scrolls
/// near the bottom (last ~3 items) and renders a loader/error footer.
///
/// The caller owns the data fetching (usually via an
/// `AsyncPaginatedNotifier<T>`) and the item builder. This widget only knows
/// how to turn a [PagedState] into slivers.
class InfinitePagedSliver<T> extends StatelessWidget {
  const InfinitePagedSliver({
    required this.state,
    required this.itemBuilder,
    required this.onLoadMore,
    required this.onRetry,
    this.skeleton,
    this.emptyTitle,
    this.emptyMessage,
    this.gridDelegate,
    super.key,
  });

  final PagedState<T> state;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final VoidCallback onLoadMore;
  final VoidCallback onRetry;

  /// Widget shown while first page is loading. If null, uses generic skeleton rows.
  final Widget? skeleton;

  final String? emptyTitle;
  final String? emptyMessage;

  /// If provided, renders a grid instead of a list. Otherwise a plain column.
  final SliverGridDelegate? gridDelegate;

  @override
  Widget build(BuildContext context) {
    if (state.isLoadingFirst) {
      return SliverToBoxAdapter(
        child: skeleton ?? const _DefaultListSkeleton(),
      );
    }
    if (state.error != null && state.items.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: AppErrorView(
          message: 'Не удалось загрузить',
          onRetry: onRetry,
        ),
      );
    }
    if (state.items.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: AppEmptyState(
          title: emptyTitle ?? 'Пока ничего нет',
          message: emptyMessage,
        ),
      );
    }

    final itemsCount = state.items.length;
    final totalCount = itemsCount + (state.hasMore || state.error != null ? 1 : 0);

    Widget tileBuilder(BuildContext context, int index) {
      // Footer slot: either loader, error retry, or skeleton while fetching.
      if (index >= itemsCount) {
        if (state.error != null) {
          return _FooterError(onRetry: onRetry);
        }
        // Trigger next page once the footer is being built.
        WidgetsBinding.instance.addPostFrameCallback((_) => onLoadMore());
        return const _FooterLoading();
      }
      return itemBuilder(context, state.items[index], index);
    }

    if (gridDelegate != null) {
      return SliverGrid(
        gridDelegate: gridDelegate!,
        delegate: SliverChildBuilderDelegate(
          tileBuilder,
          childCount: totalCount,
        ),
      );
    }

    return SliverList.builder(
      itemCount: totalCount,
      itemBuilder: tileBuilder,
    );
  }
}

class _FooterLoading extends StatelessWidget {
  const _FooterLoading();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(AppSpacing.md),
      child: Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.black,
          ),
        ),
      ),
    );
  }
}

class _FooterError extends StatelessWidget {
  const _FooterError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Center(
        child: TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: Text(
            'Повторить',
            style: AppTypography.bodySM.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
      ),
    );
  }
}

class _DefaultListSkeleton extends StatelessWidget {
  const _DefaultListSkeleton();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        children: [
          for (var i = 0; i < 6; i++) ...[
            AppSkeleton(
              height: 76,
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
        ],
      ),
    );
  }
}
