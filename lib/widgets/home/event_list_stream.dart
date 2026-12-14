import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zeeyou/models/event.dart';
import 'package:zeeyou/models/place.dart';
import 'package:zeeyou/models/color_shade.dart';
import 'package:zeeyou/tools/user_manager.dart';
import 'package:zeeyou/widgets/home/event_card.dart';
import 'package:zeeyou/l10n/app_localizations.dart';

class EventListStream extends StatefulWidget {
  const EventListStream({super.key});

  @override
  State<EventListStream> createState() => _EventListStreamState();
}

class _EventListStreamState extends State<EventListStream> {
  // created once: a rebuild (e.g. coming back from a chat) must not resubscribe and flash the list
  late final _events = FirebaseFirestore.instance
      .collection('events')
      .where('user_list', arrayContains: loggedUserId)
      .orderBy('updatedAt', descending: true)
      .snapshots();

  Event _getEvent(final event, String eventId) => Event(
        title: event['title'],
        description: event['description'],
        organizedBy: event['organizedByName'],
        type: event['type'] != null
            ? EventType.values.firstWhere((e) => e.toString() == event['type'],
                orElse: () => EventType.chill)
            : null,
        icon: event['icon'] != null
            ? IconData(
                event['icon']['codePoint']!,
                fontFamily: event['icon']['fontFamily'],
                fontPackage: event['icon']['fontPackage'],
              )
            : null,
        colors: getColorShade(event['colorHue']),
        date: event['date'] != null
            ? (event['date'] as Timestamp).toDate()
            : null,
        location: event['location'] != null
            ? PlaceLocation(
                latitude: event['location']['lat'],
                longitude: event['location']['lng'],
                address: event['location']['address'],
              )
            : null,
        links: event['links'] ?? {},
        maxPeople: event['maxPeople'] ?? 0,
        id: eventId,
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return StreamBuilder(
        stream: _events,
        builder: (ctx, eventSnapshots) {
          if (eventSnapshots.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!eventSnapshots.hasData || eventSnapshots.data!.docs.isEmpty) {
            return Center(
              child: Text(l10n.noEventsForNow),
            );
          }

          if (eventSnapshots.hasError) {
            return Center(
              child:
                  Text(l10n.errorPlaceHolder + eventSnapshots.error.toString()),
            );
          }

          final loadedEvents = eventSnapshots.data!.docs;

          return ListView.builder(
            itemCount: loadedEvents.length + 1,
            itemBuilder: (ctx, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    margin: const EdgeInsets.only(top: 20),
                    child: Text(l10n.events,
                        style: Theme.of(context).textTheme.headlineSmall),
                  ),
                );
              }
              index -= 1;

              final loadedEvent =
                  _getEvent(loadedEvents[index].data(), loadedEvents[index].id);

              // get the last message
              // loadedEvents[index]
              //     .reference
              //     .collection('chat')
              //     .orderBy('createdAt', descending: false)
              //     .get()
              //     .then((value) => print(value.docs[0].data()['text']));

              return EventCard(event: loadedEvent);
            },
          );
        });
  }
}
