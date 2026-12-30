import 'package:flutter_test/flutter_test.dart';
import 'package:powerbunkhost/features/voice/voice_command.dart';
import 'package:powerbunkhost/services/search_intent.dart';

void main() {
  /// What is said, and the action it has to run.
  const Map<VoiceAction, List<String>> said = {
    VoiceAction.nearest: [
      'Take me to the nearest charger',
      'take me to the nearest fast charger',
      'navigate to the closest CCS2 charger please',
    ],
    VoiceAction.planTrip: ['Plan a trip', 'start a new trip'],
    VoiceAction.addStop: [
      'Add a stop at Vellore',
      'add a charging stop near Krishnagiri',
      'stop at Hosur',
      'add Vellore as a stop',
      'add a stop',
    ],
    VoiceAction.swapTrip: ['Swap', 'reverse the route'],
    VoiceAction.startNavigation: [
      'Start navigation',
      'navigate',
      "Let's go",
      'start the trip',
    ],
    VoiceAction.endTrip: ['End the trip', 'cancel navigation', 'stop the trip'],
    VoiceAction.list: ['show the list', 'show me the chargers on the way'],
    VoiceAction.directions: [
      'Directions',
      'get directions',
      'take me there',
      'directions to this charger',
    ],
    VoiceAction.details: ['more details', 'tell me more about this charger'],
    VoiceAction.save: ['Save this charger', 'bookmark it'],
    VoiceAction.share: ['Share this charger', 'share it'],
    VoiceAction.streetView: ['Show Street View', 'street view of this place'],
    VoiceAction.request: [
      'Request to charge',
      'send a request',
      'ask the owner if I can charge',
    ],
    VoiceAction.report: ['Report this charger', 'report a problem'],
    VoiceAction.map: ['show the map', 'home screen'],
    VoiceAction.locate: ['Where am I?', 'show my location'],
    VoiceAction.trafficOn: ['Turn on traffic', 'show traffic', 'traffic on'],
    VoiceAction.trafficOff: ['turn off the traffic', 'hide traffic'],
    VoiceAction.satelliteOn: ['Satellite view', 'switch to satellite'],
    VoiceAction.satelliteOff: ['turn off satellite view', 'normal map'],
    VoiceAction.filters: ['open filters'],
    VoiceAction.clearFilters: ['Clear filters', 'show all chargers'],
    VoiceAction.saved: ['Show my saved chargers', 'my favourites', 'saved'],
    VoiceAction.vehicles: ['My vehicles', 'show my car'],
    VoiceAction.addVehicle: ['Add my EV', 'add a new car'],
    VoiceAction.myRequests: ['My requests', 'show my charging requests'],
    VoiceAction.impact: [
      'My green impact',
      'how much CO2 have I saved',
    ],
    VoiceAction.notifications: ['Notifications', 'show my alerts'],
    VoiceAction.profile: ['Open my profile', 'settings'],
    VoiceAction.host: [
      'Open host',
      'switch to host',
      'show new requests',
      'how much did I earn this month',
    ],
    VoiceAction.addCharger: ['List my charger', 'add a new charger'],
    VoiceAction.startAccepting: [
      'Start accepting requests',
      'resume hosting',
    ],
    VoiceAction.stopAccepting: [
      'Stop accepting requests',
      'pause new requests',
      'stop hosting',
    ],
    VoiceAction.support: ['Help and support', 'contact support', 'I need help'],
    VoiceAction.tutorial: ['Show the tutorial', 'how does this app work'],
    VoiceAction.darkMode: ['Dark mode', 'turn on dark mode'],
    VoiceAction.lightMode: ['Light mode', 'turn off dark mode'],
    VoiceAction.help: ['What can I say', 'help', 'show voice commands'],
  };

  test('every action has something to say', () {
    expect({
      ...said.keys,
      VoiceAction.search,
    }, VoiceAction.values.toSet());
  });

  said.forEach((action, all) {
    test(action.name, () {
      for (final String s in all) {
        expect(parseVoice(s).action, action, reason: s);
        expect(
          parseVoice('Hey Powerbunk, please $s').action,
          action,
          reason: 'Hey Powerbunk, please $s',
        );
        expect(
          parseVoice('$s in Powerbunk').action,
          action,
          reason: '$s in Powerbunk',
        );
      }
    });
  });

  test('stops: the place, or the open charger', () {
    expect(parseVoice('Add a stop at Vellore').text, 'vellore');
    expect(parseVoice('stop at Hosur').text, 'hosur');
    expect(parseVoice('add Vellore as a stop').text, 'vellore');
    expect(parseVoice('add a stop').text, '');
    expect(
      parseVoice('add this charger as a stop').text,
      VoiceCommand.thisCharger,
    );
    expect(parseVoice('add a stop here').text, VoiceCommand.thisCharger);
  });

  SearchIntent search(String s) {
    final VoiceCommand c = parseVoice(s);
    expect(c.action, VoiceAction.search, reason: s);
    return parseSearch(c.text);
  }

  test("Adithiya's two sentences", () {
    final SearchIntent near = search(
      'hey gemini, give me the nearby chargers in powerbunk',
    );
    expect(near.nearMe, isTrue);
    expect(near.place, '');
    expect(near.operator, isNull); // not "only Powerbunk's chargers"
    final SearchIntent way = search(
      'hey siri, give me chargers on my way to bangalore in powerbunk',
    );
    expect(way.route, isTrue);
    expect(way.place, 'Bangalore');
    expect(way.routeFrom, '');
  });

  test('trips, said in many ways', () {
    for (final String s in [
      'Chargers on my way to Bangalore',
      'find fast chargers along the route to Bangalore',
      'charging stations on the way to Bangalore',
      'I am going to Bangalore, show me chargers on the way',
      'How do I get to Bangalore',
      'I want to go to Bangalore',
      'Plan a trip to Bangalore',
      'take me to Bangalore',
      'navigate to Bangalore',
    ]) {
      final SearchIntent i = search(s);
      expect((i.route, i.routeFrom, i.place), (true, '', 'Bangalore'), reason: s);
    }
    for (final String s in [
      'Chennai to Pondicherry',
      'plan a trip from Chennai to Pondicherry',
      'chargers from Chennai to Pondicherry',
      'chargers on the route from Chennai to Pondicherry',
    ]) {
      final SearchIntent i = search(s);
      expect(
        (i.route, i.routeFrom, i.place),
        (true, 'Chennai', 'Pondicherry'),
        reason: s,
      );
    }
    expect(search('fast chargers on my way to Bangalore').fast, isTrue);
  });

  test('places stay places', () {
    for (final (String s, String place) in [
      ('Fast CCS2 chargers in Adyar', 'Adyar'),
      ('I want to charge near Guindy', 'Guindy'),
      ('chargers close to Guindy', 'Guindy'),
      ('the nearest charger in Adyar', 'Adyar'),
      ('take me to the nearest charger in Adyar', 'Adyar'),
      ('are there any chargers in Saved Nagar', 'Saved Nagar'),
      ('Host Street', 'Host Street'),
    ]) {
      expect(search(s).place, place, reason: s);
    }
    expect(search('show me Powerbunk chargers').operator, 'Powerbunk');
  });

  test('nothing understood is an empty search', () {
    expect(parseVoice('').text, '');
    expect(parseVoice('Hey Powerbunk').text, '');
    expect(parseVoice('தமிழ்').text, '');
  });

  test('every example on screen does something', () {
    for (final String e in [
      ...kVoiceHome,
      ...kVoiceTrip,
      ...kVoicePicked,
      for (final (_, List<String> all) in kVoiceExamples) ...all,
    ]) {
      final VoiceCommand c = parseVoice(e);
      if (c.action == VoiceAction.search) {
        final SearchIntent i = parseSearch(c.text);
        expect(i.aboutChargers || i.route, isTrue, reason: e);
      }
    }
  });
}
