import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// 带稳定身份和矩形位置的焦点候选。
///
/// 该类型不依赖 Widget，可用于纯 Dart 空间寻焦测试。
@immutable
class TvFocusCandidate<T> {
  final String stableKey;
  final Rect rect;
  final T payload;
  final double? sortOrder;

  const TvFocusCandidate({
    required this.stableKey,
    required this.rect,
    required this.payload,
    this.sortOrder,
  });
}

/// TV 空间方向寻焦工具。
abstract final class TvFocusSpatialResolver {
  static TvFocusCandidate<T>? findInDirection<T>({
    required Rect currentRect,
    required TraversalDirection direction,
    required Iterable<TvFocusCandidate<T>> candidates,
    String? excludedStableKey,
  }) {
    TvFocusCandidate<T>? best;
    double? bestScore;

    for (final candidate in candidates) {
      if (candidate.stableKey == excludedStableKey) continue;
      if (identical(candidate.rect, currentRect)) continue;

      final bool isAhead;
      final bool overlaps;
      final double primaryDistance;
      final double secondaryDistance;

      switch (direction) {
        case TraversalDirection.right:
          isAhead = candidate.rect.center.dx > currentRect.center.dx + 0.5;
          overlaps =
              candidate.rect.bottom > currentRect.top &&
              candidate.rect.top < currentRect.bottom;
          primaryDistance = math.max(
            0.0,
            candidate.rect.left - currentRect.right,
          );
          secondaryDistance = overlaps
              ? (currentRect.center.dy -
                        currentRect.center.dy.clamp(
                          candidate.rect.top,
                          candidate.rect.bottom,
                        ))
                    .abs()
              : (candidate.rect.center.dy - currentRect.center.dy).abs();
        case TraversalDirection.left:
          isAhead = candidate.rect.center.dx < currentRect.center.dx - 0.5;
          overlaps =
              candidate.rect.bottom > currentRect.top &&
              candidate.rect.top < currentRect.bottom;
          primaryDistance = math.max(
            0.0,
            currentRect.left - candidate.rect.right,
          );
          secondaryDistance = overlaps
              ? (currentRect.center.dy -
                        currentRect.center.dy.clamp(
                          candidate.rect.top,
                          candidate.rect.bottom,
                        ))
                    .abs()
              : (candidate.rect.center.dy - currentRect.center.dy).abs();
        case TraversalDirection.down:
          isAhead = candidate.rect.center.dy > currentRect.center.dy + 0.5;
          overlaps =
              candidate.rect.right > currentRect.left &&
              candidate.rect.left < currentRect.right;
          primaryDistance = math.max(
            0.0,
            candidate.rect.top - currentRect.bottom,
          );
          secondaryDistance = overlaps
              ? (currentRect.center.dx -
                        currentRect.center.dx.clamp(
                          candidate.rect.left,
                          candidate.rect.right,
                        ))
                    .abs()
              : (candidate.rect.center.dx - currentRect.center.dx).abs();
        case TraversalDirection.up:
          isAhead = candidate.rect.center.dy < currentRect.center.dy - 0.5;
          overlaps =
              candidate.rect.right > currentRect.left &&
              candidate.rect.left < currentRect.right;
          primaryDistance = math.max(
            0.0,
            currentRect.top - candidate.rect.bottom,
          );
          secondaryDistance = overlaps
              ? (currentRect.center.dx -
                        currentRect.center.dx.clamp(
                          candidate.rect.left,
                          candidate.rect.right,
                        ))
                    .abs()
              : (candidate.rect.center.dx - currentRect.center.dx).abs();
      }

      if (!isAhead) continue;

      final axisDistance =
          direction == TraversalDirection.up ||
              direction == TraversalDirection.down
          ? currentRect.height
          : currentRect.width;
      final angularPenalty =
          secondaryDistance / math.max(1.0, axisDistance + primaryDistance);
      final score =
          (overlaps ? 0.0 : 1000000.0) +
          primaryDistance * 8.0 +
          secondaryDistance * 1.5 +
          angularPenalty * 30.0;

      if (bestScore == null ||
          score < bestScore - 0.001 ||
          ((score - bestScore).abs() <= 0.001 &&
              _compareTieBreak(candidate, best!))) {
        best = candidate;
        bestScore = score;
      }
    }

    return best;
  }

  static TvFocusCandidate<T>? nearestTo<T>({
    required Offset anchor,
    required Iterable<TvFocusCandidate<T>> candidates,
  }) {
    TvFocusCandidate<T>? best;
    double? bestDistance;

    for (final candidate in candidates) {
      final distance = (candidate.rect.center - anchor).distanceSquared;
      if (bestDistance == null ||
          distance < bestDistance - 0.001 ||
          ((distance - bestDistance).abs() <= 0.001 &&
              _compareTieBreak(candidate, best!))) {
        best = candidate;
        bestDistance = distance;
      }
    }

    return best;
  }

  static TvFocusCandidate<T>? wrapTarget<T>({
    required Rect currentRect,
    required TraversalDirection direction,
    required Iterable<TvFocusCandidate<T>> candidates,
    String? excludedStableKey,
  }) {
    TvFocusCandidate<T>? best;
    double? bestScore;

    for (final candidate in candidates) {
      if (candidate.stableKey == excludedStableKey) continue;
      final bool overlaps;
      final double edgeDistance;
      final double secondaryDistance;

      switch (direction) {
        case TraversalDirection.right:
          overlaps =
              candidate.rect.bottom > currentRect.top &&
              candidate.rect.top < currentRect.bottom;
          edgeDistance = candidate.rect.left;
          secondaryDistance = (candidate.rect.center.dy - currentRect.center.dy)
              .abs();
        case TraversalDirection.left:
          overlaps =
              candidate.rect.bottom > currentRect.top &&
              candidate.rect.top < currentRect.bottom;
          edgeDistance = -candidate.rect.right;
          secondaryDistance = (candidate.rect.center.dy - currentRect.center.dy)
              .abs();
        case TraversalDirection.down:
          overlaps =
              candidate.rect.right > currentRect.left &&
              candidate.rect.left < currentRect.right;
          edgeDistance = candidate.rect.top;
          secondaryDistance = (candidate.rect.center.dx - currentRect.center.dx)
              .abs();
        case TraversalDirection.up:
          overlaps =
              candidate.rect.right > currentRect.left &&
              candidate.rect.left < currentRect.right;
          edgeDistance = -candidate.rect.bottom;
          secondaryDistance = (candidate.rect.center.dx - currentRect.center.dx)
              .abs();
      }

      final score =
          (overlaps ? 0.0 : 1000000.0) + secondaryDistance * 3.0 + edgeDistance;
      if (bestScore == null ||
          score < bestScore - 0.001 ||
          ((score - bestScore).abs() <= 0.001 &&
              _compareTieBreak(candidate, best!))) {
        best = candidate;
        bestScore = score;
      }
    }

    return best;
  }

  static TvFocusCandidate<T>? topLeftMost<T>(
    Iterable<TvFocusCandidate<T>> candidates,
  ) {
    TvFocusCandidate<T>? best;

    for (final candidate in candidates) {
      if (best == null ||
          candidate.rect.top < best.rect.top - 4.0 ||
          (candidate.rect.top <= best.rect.top + 4.0 &&
              candidate.rect.left < best.rect.left)) {
        best = candidate;
      }
    }

    return best;
  }

  static bool _compareTieBreak<T>(
    TvFocusCandidate<T> candidate,
    TvFocusCandidate<T> currentBest,
  ) {
    final candidateOrder = candidate.sortOrder;
    final bestOrder = currentBest.sortOrder;
    if (candidateOrder != null || bestOrder != null) {
      final normalizedCandidate = candidateOrder ?? double.infinity;
      final normalizedBest = bestOrder ?? double.infinity;
      final orderCompare = normalizedCandidate.compareTo(normalizedBest);
      if (orderCompare != 0) return orderCompare < 0;
    }
    return candidate.stableKey.compareTo(currentBest.stableKey) < 0;
  }
}
