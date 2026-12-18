import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/app_notification.dart';

/// Opens the notifications drawer (a bottom sheet).
///
/// - Swipe an item left or right to remove it ([onDismiss] deletes it).
/// - Tap an actionable item: the sheet closes, then [onTap] runs.
Future<void> showNotificationsSheet(
    BuildContext context, {
      required Stream<List<AppNotification>> stream,
      required List<AppNotification> initial,
      required void Function(String id) onDismiss,
      required void Function(AppNotification n) onTap,
    }) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: PbColors.cream,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.of(context).size.height * 0.82,
    ),
    shape: const RoundedRectangleBorder(
      borderRadius:
      BorderRadius.vertical(top: Radius.circular(PbRadii.sheetTop)),
    ),
    builder: (_) => _NotificationsSheet(
      stream: stream,
      initial: initial,
      onDismiss: onDismiss,
      onTap: onTap,
    ),
  );
}

class _NotificationsSheet extends StatefulWidget {
  const _NotificationsSheet({
    required this.stream,
    required this.initial,
    required this.onDismiss,
    required this.onTap,
  });

  final Stream<List<AppNotification>> stream;
  final List<AppNotification> initial;
  final void Function(String id) onDismiss;
  final void Function(AppNotification n) onTap;

  @override
  State<_NotificationsSheet> createState() => _NotificationsSheetState();
}

class _NotificationsSheetState extends State<_NotificationsSheet> {
  // Swiped-away ids are hidden at once, so the list never waits for Firestore.
  final Set<String> _hidden = {};

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          Center(
            child: Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: PbColors.line,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 14),
            child: Text('Notifications', style: PbText.cardTitle),
          ),
          Flexible(
            child: StreamBuilder<List<AppNotification>>(
              stream: widget.stream,
              initialData: widget.initial,
              builder: (context, snap) {
                final List<AppNotification> items = (snap.data ?? const [])
                    .where((n) => !_hidden.contains(n.id))
                    .toList();

                if (items.isEmpty) return const _Empty();

                return ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final AppNotification n = items[i];
                    return Dismissible(
                      key: ValueKey(n.id),
                      background: const _SwipeBg(Alignment.centerLeft),
                      secondaryBackground:
                      const _SwipeBg(Alignment.centerRight),
                      onDismissed: (_) {
                        setState(() => _hidden.add(n.id));
                        widget.onDismiss(n.id);
                      },
                      child: _Tile(
                        n: n,
                        onTap: n.type == NotifType.info
                            ? null
                            : () {
                          Navigator.of(context).pop();
                          widget.onTap(n);
                        },
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.n, required this.onTap});

  final AppNotification n;
  final VoidCallback? onTap;

  IconData get _icon {
    switch (n.type) {
      case NotifType.completeProfile:
        return LucideIcons.user;
      case NotifType.chargerAdded:
      case NotifType.chargerApproved:
      case NotifType.chargerLive:
      case NotifType.changesNeeded:
        return LucideIcons.zap;
      case NotifType.info:
        return LucideIcons.bell;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PbColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PbRadii.row),
        side: BorderSide(color: PbColors.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(PbRadii.row),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: PbColors.orangeTint,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(_icon, size: 20, color: PbColors.indigo),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      n.title,
                      style: TextStyle(
                        fontFamily: PbText.family,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                        letterSpacing: -0.2,
                        color: PbColors.indigo,
                      ),
                    ),
                    if (n.body.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(n.body, style: PbText.bodySmall),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      _ago(n.createdAt),
                      style: TextStyle(
                        fontFamily: PbText.family,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: PbColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Icon(LucideIcons.chevronRight,
                      size: 18, color: PbColors.muted),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SwipeBg extends StatelessWidget {
  const _SwipeBg(this.alignment);

  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: PbColors.errorTint,
        borderRadius: BorderRadius.circular(PbRadii.row),
      ),
      child: Icon(LucideIcons.x, size: 22, color: PbColors.error),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 24, 40, 56),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: PbColors.orangeTint,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Icon(LucideIcons.bell, size: 30, color: PbColors.indigo),
          ),
          const SizedBox(height: 18),
          Text("You're all caught up",
              textAlign: TextAlign.center, style: PbText.cardTitle),
          const SizedBox(height: 6),
          Text(
            "We'll notify you about anything important.",
            textAlign: TextAlign.center,
            style: PbText.body,
          ),
        ],
      ),
    );
  }
}

String _ago(DateTime? t) {
  if (t == null) return 'Just now';
  final Duration d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'Just now';
  if (d.inMinutes < 60) return '${d.inMinutes} min ago';
  if (d.inHours < 24) return '${d.inHours}h ago';
  if (d.inDays < 7) return '${d.inDays}d ago';
  return '${t.day}/${t.month}/${t.year}';
}