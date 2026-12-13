import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zeeyou/models/event.dart';

class EventsNotifier extends Notifier<List<Event>> {
  @override
  List<Event> build() => [];

  void addEvent(Event event) {
    state = [...state, event];
  }
}

final eventsProvider =
    NotifierProvider<EventsNotifier, List<Event>>(EventsNotifier.new);
