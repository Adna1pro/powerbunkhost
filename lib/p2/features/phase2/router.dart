import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'data/photo_store.dart';
import 'models/models.dart';
import 'state/registration_controller.dart';
import 'screens/property_details_screen.dart';
import 'screens/photos_screen.dart';
import 'screens/unknown_screen.dart';
import 'screens/compat_screen.dart';
import 'screens/price_screen.dart';
import 'screens/availability_screen.dart';
import 'screens/availability_days_screen.dart';
import 'screens/amenities_screen.dart';
import 'screens/review_screen.dart';
import 'screens/done_screen.dart';

final exitProvider = Provider<VoidCallback>((_) => () {});
final fromReviewProvider = StateProvider<bool>((_) => false);
void leave(BuildContext c, WidgetRef ref, String next) {
  if (ref.read(fromReviewProvider)) {
    ref.read(fromReviewProvider.notifier).state = false;
    // Back to the review that is already open, so its Back still works.
    Navigator.of(c).popUntil((r) => r.settings.name == '/review' || r.isFirst);
  } else { c.push(next); }
}
/// The photo step, when this build has a place to keep photos.
void goAfterPlace(BuildContext c, WidgetRef ref) {
  if (ref.read(photoStoreProvider) == null) { goCompat(c, ref, 0); } else { leave(c, ref, '/photos'); }
}
void goAfterPhotos(BuildContext c, WidgetRef ref) {
  if (ref.read(fromReviewProvider)) { leave(c, ref, '/review'); } else { goCompat(c, ref, 0); }
}

/// Next charger (from index [from]) that needs a screen: the "I don't know"
/// screen when it is pending and not yet seen, otherwise the compatibility
/// screen (connectors, guns, serial), which is always shown for an
/// identified charger. Pending chargers already seen are skipped.
void goCompat(BuildContext c, WidgetRef ref, int from) {
  if (ref.read(fromReviewProvider)) { leave(c, ref, '/review'); return; }
  final cs = ref.read(regProvider).chargers;
  for (var i = from; i < cs.length; i++) {
    final ch = cs[i];
    if (pending(ch)) {
      if (!ch.seen) { c.push('/unknown/$i'); return; }
      continue;
    }
    c.push('/compat/$i');
    return;
  }
  goPrice(c, ref, 0);
}

/// Continue from the compatibility screen of charger [i].
/// If the host just chose "I don't know", that charger still needs its
/// "unknown" screen, so stay on index i. Otherwise move to the next one.
void goCompatNext(BuildContext c, WidgetRef ref, int i) {
  final cs = ref.read(regProvider).chargers;
  final stay = i < cs.length && pending(cs[i]) && !cs[i].seen;
  goCompat(c, ref, stay ? i : i + 1);
}

void goPrice(BuildContext c, WidgetRef ref, int from) {
  if (ref.read(fromReviewProvider)) { leave(c, ref, '/review'); return; }
  final cs = ref.read(regProvider).chargers;
  for (var i = from; i < cs.length; i++) {
    if (cs[i].cat != null) { c.push('/price/$i'); return; }
  }
  leave(c, ref, '/avail');
}
void goAvail(BuildContext c, WidgetRef ref) {
  // "When I'm free" has nothing more to choose.
  if (ref.read(regProvider).common.mode == AvMode.set) {
    c.push('/availA');
  } else {
    leave(c, ref, '/amen');
  }
}
final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(initialLocation: '/prop', routes: [
    GoRoute(path: '/prop', builder: (_, __) => const PropertyDetailsScreen()),
    GoRoute(path: '/list', builder: (_, __) => const _Soon('/list')),
    GoRoute(path: '/photos', builder: (_, __) => const PhotosScreen()),
    GoRoute(path: '/compat/:i', builder: (_, s) => CompatScreen(index: int.parse(s.pathParameters['i']!))),
    GoRoute(path: '/unknown/:i', builder: (_, s) => UnknownScreen(index: int.parse(s.pathParameters['i']!))),
    GoRoute(path: '/price/:i', builder: (_, s) => PriceScreen(index: int.parse(s.pathParameters['i']!))),
    GoRoute(path: '/avail', builder: (_, __) => const AvailabilityScreen()),
    GoRoute(path: '/availA', builder: (_, __) => const AvailabilityDaysScreen()),
    GoRoute(path: '/amen', builder: (_, __) => const AmenitiesScreen()),
    GoRoute(path: '/review', builder: (_, __) => const ReviewScreen()),
    GoRoute(path: '/done', builder: (_, __) => const DoneScreen()),
  ]);
});
class _Soon extends StatelessWidget {
  final String route;
  const _Soon(this.route);
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(), body: Center(child: Text('$route is built in a later module')));
}