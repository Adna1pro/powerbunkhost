import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/charge_request.dart';
import 'package:powerbunkhost/services/request_repository.dart';
import 'package:powerbunkhost/services/user_repository.dart';
import 'package:powerbunkhost/widgets/pb_header.dart';
import 'package:provider/provider.dart';

/// Profile → Blocked people, with Unblock.
class BlockedScreen extends StatefulWidget {
  const BlockedScreen({super.key});

  @override
  State<BlockedScreen> createState() => _BlockedScreenState();
}

class _BlockedScreenState extends State<BlockedScreen> {
  final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';
  late final UserRepository _users = context.read<UserRepository>();
  late final Stream<Set<String>> _blocked = _users.watchBlocked(_uid);
  Map<String, String> _names = const {};

  @override
  void initState() {
    super.initState();
    _loadNames();
  }

  /// Only the uid is stored with a block; the names come from the requests
  /// the two people exchanged.
  Future<void> _loadNames() async {
    final RequestRepository repo = context.read<RequestRepository>();
    try {
      final List<ChargeRequest> sent = await repo.watchMine().first;
      final List<ChargeRequest> got = await repo.watchHosting(_uid).first;
      if (!mounted) return;
      setState(
        () => _names = {
          for (final ChargeRequest r in sent)
            r.hostUid: 'Host of ${r.chargerName}',
          for (final ChargeRequest r in got)
            if (r.driverName.isNotEmpty) r.driverUid: r.driverName,
        },
      );
    } catch (e) {
      debugPrint('Blocked names failed: $e');
    }
  }

  Future<void> _unblock(String other) async {
    final ScaffoldMessengerState snack = ScaffoldMessenger.of(context);
    try {
      await _users.unblock(_uid, other);
    } catch (e) {
      debugPrint('Unblock failed: $e');
      snack.showSnackBar(
        const SnackBar(
          content: Text("Couldn't unblock. Check your connection."),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PbColors.cream,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: PbHeader(
                onBack: () => Navigator.of(context).maybePop(),
                center: Text('Blocked people', style: PbText.cardTitle),
              ),
            ),
            Expanded(
              child: StreamBuilder<Set<String>>(
                stream: _blocked,
                builder: (context, snap) {
                  final List<String> ids = [...?snap.data];
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                    children: [
                      if (snap.hasError)
                        Text(
                          "Couldn't load the list. Check your connection.",
                          style: PbText.body,
                        )
                      else if (snap.hasData && ids.isEmpty)
                        Text(
                          'Nobody is blocked. You can block a host or a '
                          'driver from a charging request.',
                          style: PbText.body,
                        ),
                      for (final String id in ids)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _names[id] ?? 'Powerbunk user',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: PbText.input.copyWith(fontSize: 16),
                                ),
                              ),
                              TextButton(
                                onPressed: () => _unblock(id),
                                child: Text('Unblock', style: PbText.link),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
