import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zeeyou/models/place.dart';

class CurrentLocationNotifier extends Notifier<PlaceLocation?> {
  @override
  PlaceLocation? build() => null;

  void setLocation(PlaceLocation? location) {
    state = location;
  }
}

final currentLocationProvider =
    NotifierProvider<CurrentLocationNotifier, PlaceLocation?>(
        CurrentLocationNotifier.new);
