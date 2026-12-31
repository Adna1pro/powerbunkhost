import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/app_user.dart';
import 'package:powerbunkhost/models/charge_request.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/models/vehicle.dart';
import 'package:powerbunkhost/screens/add_vehicle_screen.dart';
import 'package:powerbunkhost/screens/phone_login_page.dart';
import 'package:powerbunkhost/services/api/api_client.dart';
import 'package:powerbunkhost/services/request_repository.dart';
import 'package:powerbunkhost/services/user_repository.dart';
import 'package:powerbunkhost/services/vehicle_repository.dart';
import 'package:powerbunkhost/widgets/block_person.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_header.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';
import 'package:powerbunkhost/widgets/pb_dialog.dart';
import 'package:powerbunkhost/widgets/pb_motion.dart';
import 'package:powerbunkhost/widgets/pb_tap_card.dart';

/// Phone first (the host needs to reach the driver), then the request form.
Future<void> openRequestCharge(BuildContext context, Station charger) async {
  final bool ok = await requirePhone(
    context,
    reason:
        'Verify your mobile number so the host can reach you '
        'about your charging request.',
  );
  if (!ok || !context.mounted) return;
  await Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => RequestChargeScreen(charger: charger)),
  );
}

Future<void> openRequestStatus(BuildContext context, String id) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => RequestStatusScreen(requestId: id)),
    );

Future<void> _launch(BuildContext context, String url) async {
  bool ok = false;
  try {
    ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Couldn't open that on this phone.")),
    );
  }
}

String _mapsUrl(double lat, double lng) =>
    'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng'
    '&travelmode=driving';

// ---------------------------------------------------------------------------
// Send a request

class RequestChargeScreen extends StatefulWidget {
  const RequestChargeScreen({super.key, required this.charger});

  final Station charger;

  @override
  State<RequestChargeScreen> createState() => _RequestChargeScreenState();
}

class _RequestChargeScreenState extends State<RequestChargeScreen> {
  static const List<(String, int)> _etas = [
    ('Now', 0),
    ('15 min', 15),
    ('30 min', 30),
    ('1 hour', 60),
  ];

  final TextEditingController _note = TextEditingController();
  int _eta = 0;
  bool _sending = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send(Vehicle? v) async {
    setState(() => _sending = true);
    final RequestRepository repo = context.read<RequestRepository>();
    final UserRepository users = context.read<UserRepository>();
    try {
      final String uid = FirebaseAuth.instance.currentUser!.uid;
      final AppUser? me = await users.getUser(uid);
      final String id = await repo.send(
        charger: widget.charger,
        driverName: me?.name ?? '',
        driverPhone: me?.phone ?? '',
        vehicle: v?.name ?? '',
        plugs: v?.plugs ?? const [],
        etaMin: _eta,
        note: _note.text,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => RequestStatusScreen(requestId: id),
        ),
      );
    } catch (e) {
      debugPrint('[request] send failed: $e');
      if (!mounted) return;
      setState(() => _sending = false);
      final bool refused =
          (e is FirebaseException && e.code == 'permission-denied') ||
          (e is ApiException && e.status == 403);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            refused
                ? "This host can't take your request. Pick another charger."
                : "Couldn't send the request. Check your connection.",
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final Station s = widget.charger;
    final bool open = s.accepting && !s.busy;
    return Scaffold(
      backgroundColor: PbColors.cream,
      body: SafeArea(
        child: StreamBuilder<List<Vehicle>>(
          stream: context.read<VehicleRepository>().watch(),
          builder: (context, snap) {
            Vehicle? v;
            for (final Vehicle x in snap.data ?? const <Vehicle>[]) {
              if (x.active) v = x;
            }
            final bool fits =
                v == null ||
                s.connectors.isEmpty ||
                s.connectors.any(v.plugs.contains);
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: PbHeader(
                    onBack: () => Navigator.of(context).maybePop(),
                    center: Text(
                      'Request to charge',
                      style: PbText.cardTitle,
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                    children: [
                      _ChargerSummary(station: s),
                      const _Heading('Your vehicle'),
                      if (v == null)
                        _RowAction(
                          icon: LucideIcons.plus300,
                          title: 'Add your EV',
                          subtitle:
                              'Optional. Helps the host get the '
                              'right plug ready.',
                          onTap: () => openAddVehicle(context),
                        )
                      else
                        _RowAction(
                          icon: vehicleIcon(v.type),
                          title: v.name,
                          subtitle: fits
                              ? 'Plugs: ${v.plugsLabel}'
                              : "This charger's plugs may not fit "
                                    '(${v.plugsLabel}).',
                          warn: !fits,
                        ),
                      const _Heading('When will you arrive?'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final (String label, int min) in _etas)
                            _Pill(
                              label: label,
                              on: _eta == min,
                              onTap: () => setState(() => _eta = min),
                            ),
                        ],
                      ),
                      const _Heading('Note for the host'),
                      TextField(
                        controller: _note,
                        maxLength: 200,
                        maxLines: 3,
                        minLines: 2,
                        textCapitalization: TextCapitalization.sentences,
                        style: PbText.input.copyWith(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Optional, e.g. "Need about 1 hour"',
                          hintStyle: PbText.bodySmall,
                          filled: true,
                          fillColor: PbColors.backdrop,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(PbRadii.field),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Payments are not in the app yet: pay the host at '
                        'the charger.',
                        style: PbText.bodySmall,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: PbSpace.footer,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!open)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            s.busy
                                ? 'Someone is charging here now. Try again '
                                      'later or pick another charger.'
                                : "This host isn't taking requests right now.",
                            textAlign: TextAlign.center,
                            style: PbText.bodySmall,
                          ),
                        ),
                      PbButton(
                        label: 'Send request',
                        icon: LucideIcons.send300,
                        color: PbColors.brand,
                        loading: _sending,
                        onPressed: open && !_sending ? () => _send(v) : null,
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ChargerSummary extends StatelessWidget {
  const _ChargerSummary({required this.station});

  final Station station;

  @override
  Widget build(BuildContext context) {
    final Station s = station;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(PbRadii.field),
        border: Border.all(color: PbColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.name,
            style: PbText.input.copyWith(fontSize: 17),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (s.displayAddress.isNotEmpty)
            Text(
              s.displayAddress,
              style: PbText.bodySmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          const SizedBox(height: 10),
          Text(
            [
              if (s.liveStatus != null) s.liveStatus!,
              if (s.price != null) '₹${s.price}/kWh',
              if (s.connectors.isNotEmpty) s.connectorsLabel,
            ].join(' · '),
            style: PbText.chip.copyWith(fontSize: 14, color: PbColors.ink),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Status of one request (live)

class RequestStatusScreen extends StatefulWidget {
  const RequestStatusScreen({super.key, required this.requestId});

  final String requestId;

  @override
  State<RequestStatusScreen> createState() => _RequestStatusScreenState();
}

class _RequestStatusScreenState extends State<RequestStatusScreen> {
  late Stream<ChargeRequest?> _request = _watch();

  Stream<ChargeRequest?> _watch() =>
      context.read<RequestRepository>().watchOne(widget.requestId);

  Future<void> _cancel(BuildContext context) async {
    try {
      await context.read<RequestRepository>().cancel(widget.requestId);
    } catch (e) {
      debugPrint('[request] cancel failed: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Couldn't cancel. Check your connection."),
          ),
        );
      }
    }
  }

  Future<void> _block(BuildContext context, ChargeRequest r) async {
    if (!await confirmBlock(context, 'this host') || !context.mounted) return;
    final ScaffoldMessengerState snack = ScaffoldMessenger.of(context);
    final RequestRepository requests = context.read<RequestRepository>();
    try {
      await context.read<UserRepository>().block(r.driverUid, r.hostUid);
      if (r.isOpen) await requests.cancel(r.id);
      snack.showSnackBar(
        const SnackBar(
          content: Text('Blocked. You can undo this in Profile.'),
        ),
      );
      if (context.mounted) Navigator.of(context).maybePop();
    } catch (e) {
      debugPrint('[request] block failed: $e');
      snack.showSnackBar(
        const SnackBar(
          content: Text("Couldn't block. Check your connection."),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PbColors.cream,
      body: SafeArea(
        child: StreamBuilder<ChargeRequest?>(
          stream: _request,
          builder: (context, snap) {
            final ChargeRequest? r = snap.data;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: PbHeader(
                    onBack: () => Navigator.of(context).maybePop(),
                    center: Text('Your request', style: PbText.cardTitle),
                  ),
                ),
                if (r == null &&
                    snap.connectionState != ConnectionState.waiting)
                  Expanded(
                    child: snap.hasError
                        ? _LoadProblem(
                            text:
                                "Couldn't load your request. Check your "
                                'connection.',
                            onRetry: () =>
                                setState(() => _request = _watch()),
                          )
                        : const _LoadProblem(
                            text: 'This request is no longer here.',
                          ),
                  )
                else if (r == null)
                  Expanded(
                    child: Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: PbColors.ink,
                        ),
                      ),
                    ),
                  )
                else ...[
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                      children: [
                        _Steps(request: r),
                        const SizedBox(height: 22),
                        Text(_title(r), style: PbText.h1),
                        const SizedBox(height: 8),
                        Text(_body(r), style: PbText.body),
                        const SizedBox(height: 22),
                        _Detail(label: 'Charger', value: r.chargerName),
                        _Detail(label: 'Arrival', value: r.etaLabel),
                        if (r.vehicle.isNotEmpty)
                          _Detail(label: 'Vehicle', value: r.vehicle),
                        if (r.price != null)
                          _Detail(label: 'Price', value: '₹${r.price}/kWh'),
                        if (r.amount != null)
                          _Detail(label: 'Paid', value: '₹${r.amount}'),
                        if (r.hostUid.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              TextButton(
                                onPressed: () => reportPerson(
                                  role: 'host',
                                  requestId: r.id,
                                ),
                                child: Text(
                                  'Report host',
                                  style: PbText.chip.copyWith(
                                    color: PbColors.muted,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () => _block(context, r),
                                child: Text(
                                  'Block host',
                                  style: PbText.chip.copyWith(
                                    color: PbColors.error,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  Padding(
                    padding: PbSpace.footer,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (r.status == RequestStatus.accepted &&
                            !r.isExpired) ...[
                          // Directions first: it is the next thing to do.
                          PbButton(
                            label: 'Directions',
                            icon: LucideIcons.navigation300,
                            onPressed: () =>
                                _launch(context, _mapsUrl(r.lat, r.lng)),
                          ),
                          if ((r.hostPhone ?? '').isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: PbDialogButton(
                                    icon: LucideIcons.phone300,
                                    label: 'Call',
                                    onTap: () =>
                                        _launch(context, 'tel:${r.hostPhone}'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: PbDialogButton(
                                    icon: LucideIcons.messageCircle300,
                                    label: 'WhatsApp',
                                    onTap: () => _launch(
                                      context,
                                      'https://wa.me/${r.hostPhone!.replaceAll(RegExp(r'[^0-9]'), '')}'
                                      '?text=${Uri.encodeComponent('Hi, this is about my Powerbunk charging request at ${r.chargerName}.')}',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 10),
                        ],
                        if (r.isOpen)
                          TextButton(
                            onPressed: () => _cancel(context),
                            child: Text(
                              'Cancel request',
                              style: PbText.chip.copyWith(
                                fontSize: 14.5,
                                color: PbColors.error,
                              ),
                            ),
                          )
                        else
                          PbButton(
                            label: r.status == RequestStatus.done
                                ? 'Done'
                                : 'Find another charger',
                            color: PbColors.brand,
                            onPressed: () => Navigator.of(context).maybePop(),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  static String _title(ChargeRequest r) {
    if (r.isExpired) return 'No reply yet';
    return switch (r.status) {
      RequestStatus.pending => 'Request sent',
      RequestStatus.accepted => 'Host accepted',
      RequestStatus.declined => 'Host declined',
      RequestStatus.cancelled => 'Request cancelled',
      RequestStatus.done => 'Charging done',
    };
  }

  static String _body(ChargeRequest r) {
    if (r.isExpired) {
      return "The host hasn't answered in 30 minutes. Try another charger.";
    }
    return switch (r.status) {
      RequestStatus.pending =>
        "We've asked the host. You'll see their answer here, usually in a "
            'few minutes.',
      RequestStatus.accepted =>
        'The charger is yours. Head there now; call the host if you need '
            'directions to the spot.',
      RequestStatus.declined =>
        "The host can't take you this time. Pick another charger on the map.",
      RequestStatus.cancelled => 'You cancelled this request.',
      RequestStatus.done => 'Thanks for charging with Powerbunk.',
    };
  }
}

/// Sent → Accepted → Done, as three short bars.
class _Steps extends StatelessWidget {
  const _Steps({required this.request});

  final ChargeRequest request;

  @override
  Widget build(BuildContext context) {
    final int step = switch (request.status) {
      RequestStatus.pending => 1,
      RequestStatus.accepted => 2,
      RequestStatus.done => 3,
      _ => 0,
    };
    final bool failed = step == 0 || request.isExpired;
    return Row(
      children: [
        for (final (int i, String label) in const [
          (1, 'Sent'),
          (2, 'Accepted'),
          (3, 'Done'),
        ]) ...[
          if (i > 1) const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Fills from left to right when the status moves on.
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: ColoredBox(
                    color: PbColors.line,
                    child: SizedBox(
                      height: 5,
                      width: double.infinity,
                      child: AnimatedFractionallySizedBox(
                        duration: PbMotion.sheet,
                        curve: PbMotion.curve,
                        alignment: Alignment.centerLeft,
                        widthFactor: !failed && i <= step ? 1 : 0,
                        child: ColoredBox(color: PbColors.brand),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(label, style: PbText.bodySmall.copyWith(fontSize: 12.5)),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// History (Profile → My charging requests)

class MyRequestsScreen extends StatefulWidget {
  const MyRequestsScreen({super.key});

  @override
  State<MyRequestsScreen> createState() => _MyRequestsScreenState();
}

class _MyRequestsScreenState extends State<MyRequestsScreen> {
  late Stream<List<ChargeRequest>> _requests = _watch();

  Stream<List<ChargeRequest>> _watch() =>
      context.read<RequestRepository>().watchMine();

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
                center: Text(
                  'Charging requests',
                  style: PbText.cardTitle,
                ),
              ),
            ),
            Expanded(
              child: StreamBuilder<List<ChargeRequest>>(
                stream: _requests,
                builder: (context, snap) {
                  final List<ChargeRequest> list = snap.data ?? const [];
                  if (snap.hasError) {
                    return _LoadProblem(
                      text:
                          "Couldn't load your requests. Check your "
                          'connection.',
                      onRetry: () => setState(() => _requests = _watch()),
                    );
                  }
                  if (!snap.hasData) {
                    return Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: PbColors.ink,
                        ),
                      ),
                    );
                  }
                  if (list.isEmpty) {
                    // A way back to the map, not just text. (A4)
                    return Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'No requests yet. Tap a Powerbunk charger on the '
                            'map and choose Request to charge.',
                            style: PbText.body,
                          ),
                          const SizedBox(height: 16),
                          PbButton(
                            label: 'Find a charger',
                            icon: LucideIcons.mapPin300,
                            color: PbColors.brand,
                            onPressed: () => Navigator.of(
                              context,
                            ).popUntil((r) => r.isFirst),
                          ),
                        ],
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 9),
                    itemBuilder: (context, i) {
                      final ChargeRequest r = list[i];
                      return PbRise(
                        key: ValueKey(r.id),
                        index: i,
                        child: PbMenuCard(
                          icon: LucideIcons.plugZap300,
                          label: r.chargerName,
                          detail: [
                            r.statusLabel,
                            if (r.createdAt != null) _date(r.createdAt!),
                          ].join(' · '),
                          onTap: () => openRequestStatus(context, r.id),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _date(DateTime d) {
    const List<String> m = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final String hh = d.hour.toString().padLeft(2, '0');
    final String mm = d.minute.toString().padLeft(2, '0');
    return '${d.day} ${m[d.month - 1]}, $hh:$mm';
  }
}

// ---------------------------------------------------------------------------
// Small pieces

/// Says that loading failed, with a way out: a spinner would turn forever.
class _LoadProblem extends StatelessWidget {
  const _LoadProblem({required this.text, this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(text, style: PbText.body),
        if (onRetry != null) ...[
          const SizedBox(height: 16),
          PbButton(
            label: 'Try again',
            icon: LucideIcons.refreshCw300,
            onPressed: onRetry,
          ),
        ],
      ],
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 10, left: 4),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontFamily: PbText.family,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.8,
          color: PbColors.muted,
        ),
      ),
    );
  }
}

class _RowAction extends StatelessWidget {
  const _RowAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.warn = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    if (!warn) {
      return PbMenuCard(
        icon: icon,
        label: title,
        detail: subtitle,
        onTap: onTap,
      );
    }
    return Material(
      color: PbColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PbRadii.field),
        side: BorderSide(color: warn ? PbColors.error : PbColors.line),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(PbRadii.field),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(icon, size: 22, color: PbColors.ink),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: PbText.input.copyWith(fontSize: 15.5)),
                    Text(
                      subtitle,
                      style: PbText.bodySmall.copyWith(
                        color: warn ? PbColors.error : PbColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (onTap != null)
                Icon(
                  LucideIcons.chevronRight300,
                  size: 18,
                  color: PbColors.muted,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: on,
      child: PbPressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: PbMotion.quick,
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 15),
          decoration: BoxDecoration(
            color: on ? PbColors.brand : PbColors.white,
            borderRadius: BorderRadius.circular(PbRadii.chip),
            border: Border.all(
              color: on ? PbColors.brand : PbColors.line,
              width: 1.5,
            ),
          ),
          // As wide as its words, so the choices sit side by side.
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              style: TextStyle(
                fontFamily: PbText.family,
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: on ? PbColors.onBrand : PbColors.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 90, child: Text(label, style: PbText.bodySmall)),
          Expanded(
            child: Text(
              value,
              style: PbText.input.copyWith(fontSize: 15, color: PbColors.ink),
            ),
          ),
        ],
      ),
    );
  }
}
