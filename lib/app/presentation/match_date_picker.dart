import 'dart:async';

import 'package:flutter/material.dart';

Future<DateTime?> chooseMatchDate(BuildContext context) {
  final now = DateTime.now();
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  final lastAllowedDay = DateTime(now.year, now.month, now.day + 3);
  return showDatePicker(
    context: context,
    initialDate: tomorrow,
    firstDate: tomorrow,
    lastDate: lastAllowedDay,
    helpText: 'Choose a match date (within 3 days)',
  );
}
