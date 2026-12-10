import 'clock_sync.dart';

/// Web : l'horloge du navigateur est celle du PC, déjà à l'heure.
ClockSyncCheck createDefaultClockSyncCheck() =>
    () => true;
