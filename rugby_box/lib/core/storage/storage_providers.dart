import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'json_store.dart';

/// Le store de l'app (réglages, dernier classement connu).
///
/// En mémoire par défaut, pour que les tests n'écrivent jamais sur le
/// disque : `bootstrap()` fournit le vrai, sur la carte SD.
final jsonStoreProvider = Provider<JsonStore>((ref) => MemoryJsonStore());
