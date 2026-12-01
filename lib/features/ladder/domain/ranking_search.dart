import 'ranking_entry.dart';

/// Players whose name contains every word of [query], ignoring case.
/// Positions are kept as they are on the ladder.
List<RankingEntry> filterRankingEntries(
  List<RankingEntry> entries,
  String query,
) {
  final words = query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .toList(growable: false);
  if (words.isEmpty) return entries;
  return entries
      .where((entry) {
        final name = entry.player.displayName.toLowerCase();
        return words.every(name.contains);
      })
      .toList(growable: false);
}
