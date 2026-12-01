import 'ranking_entry.dart';

/// Plain-text summary of the ladder for sharing in chat apps.
String standingsShareText(
  List<RankingEntry> entries, {
  required DateTime now,
  int limit = 10,
}) {
  final sorted = [...entries]..sort((a, b) => a.position.compareTo(b.position));
  final shown = sorted.take(limit).toList(growable: false);
  final date = '${now.day}/${now.month}/${now.year}';
  final buffer = StringBuffer('MUK Tennis Ladder standings ($date)\n');
  if (shown.isEmpty) {
    buffer.write('No ranked players yet.');
    return buffer.toString();
  }
  for (final entry in shown) {
    final movement = entry.recentMovement(now: now);
    final arrow = movement > 0
        ? ' (up $movement)'
        : movement < 0
        ? ' (down ${-movement})'
        : '';
    buffer.write('\n${entry.position}. ${entry.player.displayName}$arrow');
  }
  if (sorted.length > shown.length) {
    buffer.write('\n…and ${sorted.length - shown.length} more players.');
  }
  return buffer.toString();
}
