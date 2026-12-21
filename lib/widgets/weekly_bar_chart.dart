import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/week_helper.dart';

/// Sharp pixel-styled Mon-Sun submissions bar chart in Nothing OS palette.
class WeeklyBarChart extends StatelessWidget {
  const WeeklyBarChart({
    super.key,
    required this.dailyCounts,
    this.height = 165,
  });

  final Map<String, int> dailyCounts;
  final double height;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final values = [
      for (final day in WeekHelper.weekDays) dailyCounts[day] ?? 0,
    ];
    final maxVal = values.fold<int>(0, math.max);
    final maxY = math.max(4, maxVal + 1).toDouble();
    final todayDay = WeekHelper.weekdayShort(DateTime.now());

    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          maxY: maxY,
          minY: 0,
          alignment: BarChartAlignment.spaceAround,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          barTouchData: BarTouchData(
            enabled: true,
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => n.pill,
              tooltipBorder: BorderSide(color: n.accent, width: 1),
              tooltipRoundedRadius: 6,
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                final day = WeekHelper.weekDays[group.x];
                final count = rod.toY.round();
                return BarTooltipItem(
                  '${day.toUpperCase()}: $count AC',
                  AppTheme.mono(
                    color: n.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                );
              },
            ),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 26,
                interval: maxY <= 5 ? 1 : (maxY / 4).ceilToDouble(),
                getTitlesWidget: (value, meta) {
                  if (value == meta.max || value % 1 != 0) {
                    return const SizedBox.shrink();
                  }
                  return Text(
                    value.toInt().toString(),
                    style: AppTheme.mono(
                      color: n.textMuted,
                      fontSize: 10,
                    ),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 26,
                getTitlesWidget: (value, meta) {
                  final idx = value.toInt();
                  if (idx < 0 || idx >= WeekHelper.weekDays.length) {
                    return const SizedBox.shrink();
                  }
                  final label = WeekHelper.weekDays[idx];
                  final isToday = label == todayDay;
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      label.toUpperCase(),
                      style: AppTheme.mono(
                        color: isToday ? n.accent : n.textMuted,
                        fontSize: 10,
                        fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          barGroups: List.generate(WeekHelper.weekDays.length, (i) {
            final count = values[i].toDouble();
            final isToday = WeekHelper.weekDays[i] == todayDay;
            return BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: count,
                  width: 11,
                  borderRadius: BorderRadius.circular(999),
                  color: isToday
                      ? (count > 0 ? n.accent : n.accent.withValues(alpha: 0.45))
                      : (count > 0 ? n.textPrimary : n.textSecondary.withValues(alpha: 0.2)),
                  backDrawRodData: BackgroundBarChartRodData(
                    show: true,
                    toY: maxY,
                    color: n.recessed,
                  ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }
}
