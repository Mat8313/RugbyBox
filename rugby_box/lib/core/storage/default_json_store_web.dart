import 'json_store.dart';

/// Web : pas de fichiers, rien ne survit au rechargement de la page.
JsonStore createDefaultJsonStore() => MemoryJsonStore();
