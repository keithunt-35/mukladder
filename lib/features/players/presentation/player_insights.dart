import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/presentation/date_labels.dart';
import '../../../app/theme/app_tokens.dart';
import '../../ladder/application/ranking_providers.dart';
import '../../results/application/result_providers.dart';
import '../../results/domain/player_stats.dart';
import '../application/ranking_history_providers.dart';
import '../domain/ranking_history_point.dart';

/// Played / won / lost / streak plus head-to-head records.
class PlayerStatsSection extends ConsumerWidget {
  const PlayerStatsSection({required this.userId, super.key});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(playerMatchHistoryProvider(userId));
    final stats = history.whenOrNull(data: PlayerStats.fromHistory);
    if (stats == null) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Your record', style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.sm),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _StatTile(label: 'Played', value: '${stats.played}'),
                    _StatTile(label: 'Won', value: '${stats.wins}'),
                    _StatTile(label: 'Lost', value: '${stats.losses}'),
                    _StatTile(label: 'Streak', value: stats.streakLabel),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  stats.winRate == null
                      ? 'Confirmed matches will build your record.'
                      : 'Win rate ${stats.winRate}% from confirmed matches.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (stats.headToHead.isNotEmpty) ...[
                  const Divider(height: AppSpacing.xxl),
                  Text('Head-to-head', style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.xs),
                  for (final record in stats.headToHead.take(5))
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xs,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'vs ${record.opponentName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '${record.wins}–${record.losses}',
                            semanticsLabel:
                                '${record.wins} won, ${record.losses} lost',
                            style: theme.textTheme.titleSmall,
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Semantics(
        label: '$label: $value',
        excludeSemantics: true,
        child: Column(
          children: [
            Text(
              value,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Line chart of the player's ladder position over time (#1 at the top).
class RankingHistoryCard extends ConsumerWidget {
  const RankingHistoryCard({required this.userId, super.key});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(rankingHistoryProvider(userId));
    final currentPosition = ref
        .watch(rankingProvider)
        .whenOrNull(
          data: (entries) {
            for (final entry in entries) {
              if (entry.player.id == userId) {
                return entry.position;
              }
            }
            return null;
          },
        );
    final theme = Theme.of(context);
    final points = history.whenOrNull(
      data: (items) => rankingTimeline(
        items,
        currentPosition: currentPosition,
        now: DateTime.now(),
      ),
    );
    if (points == null || points.isEmpty) {
      return const SizedBox.shrink();
    }

    final Widget body;
    if (points.length < 2) {
      body = Text(
        'You are #${points.single.position}. Your chart grows as your '
        'position changes.',
        style: theme.textTheme.bodyMedium,
      );
    } else {
      body = SizedBox(
        height: 180,
        child: Semantics(
          label: rankingChartDescription(points),
          excludeSemantics: true,
          child: _PositionChart(points: points),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Ranking history', style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.sm),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: body,
          ),
        ),
      ],
    );
  }
}

/// Screen-reader summary of the chart.
String rankingChartDescription(List<RankingHistoryPoint> points) {
  final best = points.map((p) => p.position).reduce(math.min);
  return 'Ranking history chart: from #${points.first.position} to '
      '#${points.last.position} over ${points.length} changes. '
      'Best position #$best.';
}

class _PositionChart extends StatelessWidget {
  const _PositionChart({required this.points});

  final List<RankingHistoryPoint> points;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final worst = points.map((p) => p.position).reduce(math.max);
    // Plot -position so that #1 sits at the top of the chart.
    final spots = [
      for (var i = 0; i < points.length; i++)
        FlSpot(i.toDouble(), -points[i].position.toDouble()),
    ];
    final step = math.max(1, (worst / 4).ceil()).toDouble();
    return LineChart(
      LineChartData(
        minY: -(worst + 0.5),
        maxY: -0.5,
        minX: 0,
        maxX: (points.length - 1).toDouble(),
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: step,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: colors.outlineVariant, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              interval: step,
              getTitlesWidget: (value, meta) {
                final position = -value.round();
                if (position < 1 || value != value.roundToDouble()) {
                  return const SizedBox.shrink();
                }
                return SideTitleWidget(meta: meta, child: Text('#$position'));
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              interval: math.max(1, (points.length / 3).floor()).toDouble(),
              getTitlesWidget: (value, meta) {
                final index = value.round();
                if (index < 0 || index >= points.length) {
                  return const SizedBox.shrink();
                }
                final at = points[index].at;
                return SideTitleWidget(
                  meta: meta,
                  child: Text('${at.day}/${at.month}'),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (spots) => [
              for (final spot in spots)
                LineTooltipItem(
                  '#${-spot.y.round()} · '
                  '${friendlyDay(points[spot.x.round()].at)}',
                  TextStyle(color: colors.onInverseSurface),
                ),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isStepLineChart: true,
            color: colors.primary,
            barWidth: 3,
            dotData: const FlDotData(show: true),
            belowBarData: BarAreaData(show: false),
          ),
        ],
      ),
    );
  }
}
