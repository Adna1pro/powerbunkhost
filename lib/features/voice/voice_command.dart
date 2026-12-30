/// Turns what someone said into one thing the app can do. It runs on the
/// phone, instantly, and every voice entry point uses it: the mic today, Siri
/// and Gemini later.
///
///   "take me to the nearest fast charger" → nearest, "nearest fast charger"
///   "add a stop at Vellore"               → addStop, "vellore"
///   "stop accepting requests"             → stopAccepting
///   anything else                         → search (search_intent.dart)
enum VoiceAction {
  // Finding chargers and planning a trip.
  search,
  nearest,
  planTrip,
  addStop,
  swapTrip,
  startNavigation,
  endTrip,
  list,

  // The charger that is open on the map.
  directions,
  details,
  save,
  share,
  streetView,
  request,
  report,

  // The map.
  map,
  locate,
  trafficOn,
  trafficOff,
  satelliteOn,
  satelliteOff,
  filters,
  clearFilters,

  // The driver's own things.
  saved,
  vehicles,
  addVehicle,
  myRequests,
  impact,
  notifications,
  profile,

  // Hosting.
  host,
  addCharger,
  startAccepting,
  stopAccepting,

  // The app itself.
  support,
  tutorial,
  darkMode,
  lightMode,
  help,
}

class VoiceCommand {
  const VoiceCommand(this.action, [this.text = '']);

  final VoiceAction action;

  /// [VoiceAction.search] and [VoiceAction.nearest]: the search words.
  /// [VoiceAction.addStop]: the place; '' = not said, [thisCharger] = the
  /// charger that is open.
  final String text;

  static const String thisCharger = 'this charger';

  @override
  String toString() => 'VoiceCommand(${action.name}, "$text")';
}

/// What the mic card and the "What can I say" sheet show. The tests run each
/// of these, so an example can never stop working unnoticed.
const List<String> kVoiceHome = [
  'Chargers near me',
  'Chargers on my way to Bangalore',
  'Take me to the nearest fast charger',
  'What can I say',
];
const List<String> kVoiceTrip = [
  'Add a stop at Vellore',
  'Start navigation',
  'End the trip',
  'What can I say',
];
const List<String> kVoicePicked = [
  'Directions',
  'Save this charger',
  'Show Street View',
  'What can I say',
];
const List<(String, List<String>)> kVoiceExamples = [
  (
    'Find chargers',
    [
      'Chargers near me',
      'Fast CCS2 chargers in Adyar',
      'Cheapest charger open now',
      'Take me to the nearest charger',
    ],
  ),
  (
    'Trips',
    [
      'Chargers on my way to Bangalore',
      'Chennai to Pondicherry',
      'Add a stop at Vellore',
      'Start navigation',
      'End the trip',
    ],
  ),
  (
    'The charger that is open',
    [
      'Directions',
      'Save this charger',
      'Share this charger',
      'Show Street View',
      'Request to charge',
    ],
  ),
  ('Map', ['Where am I', 'Turn on traffic', 'Satellite view', 'Clear filters']),
  (
    'Your things',
    [
      'Show my saved chargers',
      'My vehicles',
      'My requests',
      'My green impact',
      'Open my profile',
    ],
  ),
  (
    'Hosting',
    [
      'Open host',
      'List my charger',
      'Stop accepting requests',
      'Start accepting requests',
    ],
  ),
  ('App', ['Dark mode', 'Help and support', 'Show the tutorial']),
];

const String _open =
    r'(?:(?:open|show|show me|go to|take me to|see|view|check|display|'
    r'give me|bring up|switch to|what are|what is|whats|where are) )?'
    r'(?:(?:my|the|all my|all the|all) )?';
const String _it = r'(?:this|that|it|the)';
const String _one = r'(?: (?:charger|station|one|place))?';

/// Each pattern has to match everything that was said, so a place that
/// happens to contain a command word ("Host Street") is still a place.
final List<(RegExp, VoiceAction)> _commands = [
  for (final (String p, VoiceAction a) in [
    (
      r'help|what can i (?:say|ask|do)|what can you do|examples|'
          '$_open(?:voice )?commands?',
      VoiceAction.help,
    ),

    // Trip.
    (
      r'(?:start|begin|open)(?: the| my)? '
          r'(?:navigation|navigating|trip|drive|driving|google maps)|'
          r'navigate(?: now)?|let s go|go now',
      VoiceAction.startNavigation,
    ),
    (
      r'(?:end|stop|cancel|exit|close|clear|finish|quit|leave)'
          r'(?: the| my| this)? (?:trip|route|navigation|directions|journey)',
      VoiceAction.endTrip,
    ),
    (
      r'(?:swap|reverse|flip|switch)(?: the| my)?'
          r'(?: trip| route| direction| directions| start and '
          r'(?:end|destination))?',
      VoiceAction.swapTrip,
    ),
    (
      r'(?:plan|start|make|create)(?: a| my| the)?(?: new)? '
          r'(?:trip|route|journey|road trip)',
      VoiceAction.planTrip,
    ),
    (
      '$_open(?:charger )?list(?: of chargers)?|'
          '$_open(?:chargers |charging stations )(?:on|along) '
          r'(?:the|my) (?:way|route)',
      VoiceAction.list,
    ),

    // The charger that is open.
    (
      r'(?:get |show |show me |give me )?(?:directions|the way)'
          '(?: (?:there|here|(?:to|for) $_it$_one))?|'
          '(?:take me|go|drive|navigate) (?:there|to $_it$_one)',
      VoiceAction.directions,
    ),
    (
      r'(?:open |show |show me |give me |tell me )?(?:the |more )?'
          '(?:details|info|information)(?: (?:of|about|on|for) $_it$_one)?|'
          '(?:tell me )?more about $_it$_one',
      VoiceAction.details,
    ),
    ('(?:save|bookmark|favou?rite)(?: $_it$_one)?', VoiceAction.save),
    ('share(?: $_it$_one)?', VoiceAction.share),
    (
      '${_open}street view(?: (?:here|(?:of|for|at) $_it$_one))?',
      VoiceAction.streetView,
    ),
    (
      r'(?:send (?:a |the )?)?request(?: to charge| a charge| charging)?'
          '(?: (?:here|(?:at )?$_it$_one))?|'
          r'ask (?:the )?(?:host|owner)(?: .*)?|'
          '(?:book|reserve) $_it$_one',
      VoiceAction.request,
    ),
    (
      r'report(?: a| the)? (?:problem|issue)(?: .*)?|'
          'report(?: $_it$_one)?',
      VoiceAction.report,
    ),

    // Map.
    (
      r'where am i|(?:locate|find|centre|center)(?: on)? me|'
          '$_open(?:current )?location',
      VoiceAction.locate,
    ),
    (
      r'(?:(?:turn|switch) off|hide|disable|remove)(?: the| live)* traffic|'
          r'traffic off|(?:turn|switch)(?: the)? traffic off',
      VoiceAction.trafficOff,
    ),
    (
      r'(?:(?:turn|switch) on |enable )?'
          '$_open(?:live )?traffic(?: on)?|'
          r'(?:turn|switch)(?: the)? traffic on',
      VoiceAction.trafficOn,
    ),
    (
      r'(?:(?:turn|switch) off|hide|disable)(?: the)? satellite'
          r'(?: view| map| mode)?|satellite(?: view| map| mode)? off|'
          '$_open(?:normal|default|road|standard) (?:map|view|mode)',
      VoiceAction.satelliteOff,
    ),
    (
      r'(?:(?:turn|switch) on |enable )?'
          '${_open}satellite(?: view| map| mode)?(?: on)?',
      VoiceAction.satelliteOn,
    ),
    (
      r'(?:clear|remove|reset|delete)(?: all)?(?: the| my)? filters?|'
          r'show(?: me)? all(?: the)? chargers',
      VoiceAction.clearFilters,
    ),
    ('${_open}filters?', VoiceAction.filters),
    (
      r'(?:go )?(?:back )?(?:to )?(?:the )?(?:home|main) (?:screen|page)|'
          '$_open(?:map|driver(?: side| mode)?)|go back to the map',
      VoiceAction.map,
    ),

    // The driver's own things.
    (
      '$_open(?:saved|favou?rites?|bookmarks|bookmarked)'
          r'(?: chargers?| stations?| places?| ones)?',
      VoiceAction.saved,
    ),
    (
      r'(?:add|register|set up|save)(?: a| an| my| new| another)* '
          r'(?:electric )?(?:ev|vehicle|car|bike|scooter)',
      VoiceAction.addVehicle,
    ),
    (
      '$_open(?:vehicles?|garage)|'
          r'(?:open |show |show me )?my (?:evs?|cars?|bikes?|scooters?)',
      VoiceAction.vehicles,
    ),
    (
      r'(?:(?:open|show|show me|check|see|view) )?my '
          r'(?:charging )?requests?(?: status)?|'
          r'(?:check )?(?:my )?request status',
      VoiceAction.myRequests,
    ),
    (
      '$_open(?:green |environmental )?impact|'
          '$_open(?:co2|carbon) (?:savings?|saved|footprint)|'
          r'how much (?:co2|carbon|money) (?:have|did) i saved?',
      VoiceAction.impact,
    ),
    ('$_open(?:notifications?|alerts)', VoiceAction.notifications),
    ('$_open(?:profile|account|settings)', VoiceAction.profile),

    // Hosting. Accepting a driver stays a tap.
    (
      r'(?:stop|pause|disable|turn off|switch off)(?: accepting| taking)?'
          r'(?: the| my| any| new| more| all| charging| driver)* '
          r'(?:requests?|drivers|hosting)|stop hosting',
      VoiceAction.stopAccepting,
    ),
    (
      r'(?:start|resume|enable|turn on|switch on)(?: accepting| taking)?'
          r'(?: the| my| any| new| more| all| charging| driver)* '
          r'(?:requests?|drivers|hosting)|accept(?: new)? requests',
      VoiceAction.startAccepting,
    ),
    (
      r'(?:list|add|host|register|rent out)(?: a| my| new| another| own| home)*'
          r' (?:ev )?(?:charger|charging (?:space|point|spot|station)|socket|'
          r'plug point)',
      VoiceAction.addCharger,
    ),
    (
      '$_open(?:host|hosting)(?: side| mode| screen| page| dashboard)?|'
          r'become a host|(?:open |show |show me )?my (?:own )?chargers?|'
          '${_open}earnings(?: this month)?|how much (?:have|did) i earn(?:ed)?'
          r'(?: this month)?|'
          '$_open(?:driver|new|incoming|pending) requests?',
      VoiceAction.host,
    ),

    // The app.
    (
      '$_open(?:help and support|support|help cent(?:er|re)|'
          r'customer (?:care|support|service))|contact (?:us|support)|'
          r'(?:i )?need help',
      VoiceAction.support,
    ),
    (
      '$_open(?:app )?(?:tutorial|tips|tour)|'
          r'how (?:does|do) (?:this|the|it|i use this|i use the)(?: app)?'
          r'(?: work)?',
      VoiceAction.tutorial,
    ),
    (
      r'(?:(?:turn|switch) off|disable)(?: the)? dark (?:mode|theme)|'
          r'dark (?:mode|theme) off|'
          r'(?:(?:turn|switch) (?:on|to) |use |enable |go to )?'
          r'(?:the )?(?:light|day) (?:mode|theme)(?: on)?',
      VoiceAction.lightMode,
    ),
    (
      r'(?:(?:turn|switch) off|disable)(?: the)? light (?:mode|theme)|'
          r'light (?:mode|theme) off|'
          r'(?:(?:turn|switch) (?:on|to) |use |enable |go to )?'
          r'(?:the )?(?:dark|night) (?:mode|theme)(?: on)?',
      VoiceAction.darkMode,
    ),
  ])
    (RegExp('^(?:$p)\$'), a),
];

final RegExp _greeting = RegExp(
  r'^(?:(?:hey|hi|hello|ok|okay)(?: (?:powerbunk|google|gemini|siri))?|'
  r'please|can you|could you|will you|would you|i want you to|i want to|'
  r'i would like to|i d like to|i have to|open powerbunk and|do you have|'
  r'tell me how many|how many|is there|are there) ',
);
final RegExp _appName = RegExp(
  r' (?:in|on|using|with|from|through) (?:the )?powerbunk(?: app)?(?= )',
);
final RegExp _goTo = RegExp(
  r'^(?:(?:how (?:do|can) i|i need to|i m|i am|we are|we re) '
  r'(?:get|getting|go|going|reach|drive|driving|travel|travelling|heading)'
  r'(?: to)?) ',
);
final RegExp _planTo = RegExp(
  r'^(?:plan|start|make|create|find|show|show me|give me)(?: a| my| the)?'
  r'(?: new)? (?:trip|route|journey|road trip|drive) (?=(?:from|to) )',
);
final RegExp _nearest = RegExp(
  r'^(?:take me|drive me|drive|navigate me|navigate|get directions|directions|'
  r'route|go|get me|bring me)(?: to)? (?:the |a |my )?'
  r'((?:.* )?(?:nearest|closest)(?: .*)?)$',
);
final RegExp _stop = RegExp(
  r'^(?:(?:add|include|make|put)(?: a| an| one| another| more)*'
  r'(?: charging| charge)? stop(?: over)?'
  r'(?:(?: (?:at|in|near|on|by|for)(?: the)?)? (here)|'
  r' (?:at|in|near|on|by|for)(?: the)? (.+))?|'
  r'stop (?:at|in|near|by)(?: the)? (.+)|'
  r'add (.+?) (?:as (?:a|my) stop|to (?:the|my) (?:trip|route)))$',
);

/// The words, ready to compare: lower case, no punctuation, without "Hey
/// Powerbunk", "please" or "in Powerbunk".
String cleanSpeech(String heard) {
  String s = heard
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim()
      // How phones often write our name.
      .replaceAll(RegExp(r'\bpower ?(?:bunk|bank)\b'), 'powerbunk');
  for (Match? m; (m = _greeting.firstMatch('$s ')) != null;) {
    s = '$s '.substring(m!.end).trim();
    if (s.isEmpty) return '';
  }
  s = '$s '.replaceAll(_appName, '').trim();
  return s.replaceFirst(RegExp(r' (?:please|now please|for me|thanks)$'), '');
}

VoiceCommand parseVoice(String heard) {
  String s = cleanSpeech(heard);
  if (s.isEmpty) return const VoiceCommand(VoiceAction.search);

  final Match? stop = _stop.firstMatch(s);
  if (stop != null) {
    final String at = stop[1] ?? stop[2] ?? stop[3] ?? stop[4] ?? '';
    return VoiceCommand(
      VoiceAction.addStop,
      RegExp('^(?:here|$_it$_one)\$').hasMatch(at)
          ? VoiceCommand.thisCharger
          : at,
    );
  }
  for (final (RegExp r, VoiceAction a) in _commands) {
    if (r.hasMatch(s)) return VoiceCommand(a);
  }

  final Match? nearest = _nearest.firstMatch(s);
  // "the nearest charger in Adyar" names a place: that is a search.
  if (nearest != null && !RegExp(r' (?:in|at|near|to) ').hasMatch(nearest[1]!)) {
    return VoiceCommand(VoiceAction.nearest, nearest[1]!);
  }

  s = s.replaceFirst(_planTo, '').replaceFirst(_goTo, 'go to ');
  return VoiceCommand(VoiceAction.search, s);
}
