import 'package:cloud_firestore/cloud_firestore.dart';

/// A stored time as a local [DateTime]: Firestore gives a [Timestamp], the
/// Powerbunk API gives UTC text ("2026-12-28T10:00:00.000000Z").
DateTime? docDate(Object? v) => switch (v) {
  final Timestamp t => t.toDate(),
  final String s => DateTime.tryParse(s)?.toLocal(),
  _ => null,
};
