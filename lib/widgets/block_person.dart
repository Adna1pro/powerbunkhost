import 'package:flutter/widgets.dart';
import 'package:powerbunkhost/services/contact_launcher.dart';
import 'package:powerbunkhost/widgets/pb_confirm_dialog.dart';

/// Asks before blocking. [who] is a name, or "this host" / "this driver".
Future<bool> confirmBlock(BuildContext context, String who) => showPbConfirm(
  context,
  title: 'Block $who?',
  message:
      "You won't be able to send each other charging requests, and an open "
      'request between you ends. You can undo this in Profile.',
  confirmLabel: 'Block',
);

/// Opens an email to the team about the other person in a request. [role] is
/// "host" or "driver".
Future<bool> reportPerson({required String role, required String requestId}) =>
    emailSupport(
      subject: 'Report a $role',
      body:
          'What happened?\n\n\n'
          'Please keep this line so we can find the request: $requestId',
    );
