import 'dart:convert';

import '../../ladder/domain/ranking_entry.dart';
import '../../players/domain/player.dart';

/// A table ready to be written as a CSV file.
class CsvTable {
  const CsvTable({
    required this.fileName,
    required this.header,
    required this.rows,
  });

  final String fileName;
  final List<String> header;
  final List<List<Object?>> rows;

  /// UTF-8 with a byte-order mark so spreadsheet apps detect the encoding
  /// (names may contain accented letters).
  List<int> toBytes() => [0xEF, 0xBB, 0xBF, ...utf8.encode(encodeCsv(this))];
}

/// RFC 4180 CSV with CRLF line endings.
///
/// Cells starting with `=`, `+`, `-`, `@`, tab or carriage return are
/// prefixed with an apostrophe so spreadsheets do not run them as formulas.
String encodeCsv(CsvTable table) {
  final buffer = StringBuffer();
  for (final row in [table.header, ...table.rows]) {
    buffer
      ..write(row.map(_cell).join(','))
      ..write('\r\n');
  }
  return buffer.toString();
}

String _cell(Object? value) {
  var text = switch (value) {
    null => '',
    DateTime() => _isoDate(value),
    _ => value.toString(),
  };
  if (text.isNotEmpty &&
      value is! num &&
      const ['=', '+', '-', '@', '\t', '\r'].contains(text[0])) {
    text = "'$text";
  }
  if (text.contains(RegExp(r'[",\r\n]'))) {
    return '"${text.replaceAll('"', '""')}"';
  }
  return text;
}

String _isoDate(DateTime value) {
  final local = value.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)} '
      '${two(local.hour)}:${two(local.minute)}';
}

String _stamp(DateTime now) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${now.year}-${two(now.month)}-${two(now.day)}';
}

String paymentStatusText(PaymentStatus status) => switch (status) {
  PaymentStatus.paid => 'Paid',
  PaymentStatus.pending => 'Pending',
  PaymentStatus.overdue => 'Overdue',
  PaymentStatus.unknown => 'Unknown',
};

CsvTable standingsCsv(List<RankingEntry> entries, {required DateTime now}) {
  final sorted = [...entries]..sort((a, b) => a.position.compareTo(b.position));
  return CsvTable(
    fileName: 'mukladder-standings-${_stamp(now)}.csv',
    header: const [
      'Position',
      'Player',
      'Previous position',
      'Payment status',
      'Last activity',
    ],
    rows: [
      for (final entry in sorted)
        [
          entry.position,
          entry.player.displayName,
          entry.previousPosition,
          paymentStatusText(entry.player.paymentStatus),
          entry.player.lastActivityAt,
        ],
    ],
  );
}

/// One member for the Admin's membership and payment export.
class MemberExportRow {
  const MemberExportRow({
    required this.name,
    required this.email,
    required this.role,
    required this.registrationStatus,
    required this.joinRequestStatus,
    required this.paymentStatus,
    this.paymentReference,
    this.position,
  });

  final String name;
  final String email;
  final String role;
  final String registrationStatus;
  final String joinRequestStatus;
  final String paymentStatus;
  final String? paymentReference;
  final int? position;
}

CsvTable membersCsv(List<MemberExportRow> members, {required DateTime now}) {
  final sorted = [...members]
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return CsvTable(
    fileName: 'mukladder-members-${_stamp(now)}.csv',
    header: const [
      'Name',
      'Email',
      'Role',
      'Registration',
      'Join request',
      'Payment status',
      'Payment reference',
      'Position',
    ],
    rows: [
      for (final m in sorted)
        [
          m.name,
          m.email,
          m.role,
          m.registrationStatus,
          m.joinRequestStatus,
          m.paymentStatus,
          m.paymentReference,
          m.position,
        ],
    ],
  );
}

/// One challenge (and its result, if any) for the match export.
class MatchExportRow {
  const MatchExportRow({
    required this.createdAt,
    required this.challenger,
    required this.challenged,
    required this.type,
    required this.status,
    this.matchDate,
    this.score,
    this.resultStatus,
    this.winner,
  });

  final DateTime createdAt;
  final DateTime? matchDate;
  final String challenger;
  final String challenged;
  final String type;
  final String status;
  final String? score;
  final String? resultStatus;
  final String? winner;
}

CsvTable matchesCsv(List<MatchExportRow> matches, {required DateTime now}) {
  final sorted = [...matches]
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return CsvTable(
    fileName: 'mukladder-matches-${_stamp(now)}.csv',
    header: const [
      'Challenged on',
      'Match date',
      'Challenger',
      'Challenged',
      'Type',
      'Challenge status',
      'Score (challenger first)',
      'Result status',
      'Winner',
    ],
    rows: [
      for (final m in sorted)
        [
          m.createdAt,
          m.matchDate,
          m.challenger,
          m.challenged,
          m.type,
          m.status,
          m.score,
          m.resultStatus,
          m.winner,
        ],
    ],
  );
}
