import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/brand.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/services/app_version_service.dart';
import 'package:powerbunkhost/services/contact_launcher.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';

/// Covers the whole app with "Update Powerbunk" when this build is older than
/// the team allows (see [AppVersionService]). Offline or on an error the app
/// opens as usual.
class UpdateGate extends StatefulWidget {
  const UpdateGate({super.key, required this.child, this.tooOld});

  final Widget child;

  /// For tests; null = ask Firestore (Android only).
  final Stream<bool>? tooOld;

  @override
  State<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends State<UpdateGate> {
  StreamSubscription<bool>? _sub;
  bool _tooOld = false;

  @override
  void initState() {
    super.initState();
    final bool android =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    _sub = (widget.tooOld ??
            (android ? AppVersionService().watchTooOld() : null))
        ?.listen((v) {
          if (mounted && v != _tooOld) setState(() => _tooOld = v);
        }, onError: (Object e) => debugPrint('Version check failed: $e'));
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The app stays underneath, so nothing typed is lost if the limit is
    // lowered again.
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(excluding: _tooOld, child: widget.child),
        if (_tooOld)
          Scaffold(
            backgroundColor: PbColors.cream,
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Update Powerbunk', style: PbText.h1),
                    const SizedBox(height: 8),
                    Text(
                      'This version no longer works. Get the latest one from '
                      'Google Play to keep using Powerbunk. Your account and '
                      'chargers are safe.',
                      style: PbText.body,
                    ),
                    const SizedBox(height: 24),
                    PbButton(
                      label: 'Update now',
                      color: PbColors.brand,
                      onPressed: () => openLink(kPlayStoreUrl),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
