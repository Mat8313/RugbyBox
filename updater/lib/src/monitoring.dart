import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';
import 'updater.dart';

/// Une nouvelle à publier sur ntfy.
class Notice {
  const Notice(this.title, this.message, {required this.priority});

  final String title;
  final String message;

  /// Priorité ntfy : 3 normale, 4 haute (vibre même en mode discret).
  final int priority;
}

/// Ce qu'il faut dire du passage, ou `null` s'il n'y a rien de neuf :
/// une notification par jour « rien à signaler » finirait ignorée.
///
/// [tag] est la version active après le passage.
Notice? noticeFor(UpdateOutcome outcome, String? tag) {
  final version = tag ?? 'version inconnue';
  return switch (outcome) {
    UpdateOutcome.upToDate ||
    UpdateOutcome.skippedBad ||
    UpdateOutcome.skippedManual => null,
    UpdateOutcome.installed => Notice(
      'RugbyBox à jour',
      'Version $version installée et démarrée.',
      priority: 3,
    ),
    UpdateOutcome.rolledBack => Notice(
      'RugbyBox : mise à jour annulée',
      "La nouvelle version n'a pas démarré : retour à $version.",
      priority: 4,
    ),
    UpdateOutcome.installedWithoutSignal => Notice(
      'RugbyBox : à vérifier',
      "$version installée, mais l'app ne donne pas signe de vie.",
      priority: 4,
    ),
    UpdateOutcome.failed => Notice(
      'RugbyBox : mise à jour en échec',
      'La mise à jour a échoué, la box reste en $version. '
          'Voir journalctl -u rugbybox-updater.',
      priority: 4,
    ),
  };
}

/// Prévient à distance après chaque passage : ntfy pour les nouvelles,
/// healthchecks pour le signal de vie (une box muette depuis plus d'un
/// jour déclenche une alerte chez healthchecks).
///
/// Chacun est éteint quand son réglage est `null`. Une panne de l'un ou de
/// l'autre est notée dans [log], jamais levée : la surveillance ne doit pas
/// faire échouer une mise à jour.
class Monitor {
  Monitor(
    this.client, {
    required this.ntfyServer,
    required this.ntfyTopic,
    required this.healthcheckUrl,
    this.log = print,
  });

  Monitor.fromConfig(http.Client client, UpdaterConfig config)
    : this(
        client,
        ntfyServer: config.ntfyServer,
        ntfyTopic: config.ntfyTopic,
        healthcheckUrl: config.healthcheckUrl,
      );

  final http.Client client;
  final String ntfyServer;
  final String? ntfyTopic;
  final String? healthcheckUrl;
  final void Function(String message) log;

  Future<void> report(UpdateOutcome outcome, String? tag) async {
    final notice = noticeFor(outcome, tag);
    final topic = ntfyTopic;
    if (notice != null && topic != null) {
      // En JSON à la racine : les en-têtes HTTP (`Title:`) ne passent pas
      // les accents.
      final sent = await _send(
        'ntfy',
        () => client.post(
          Uri.parse(ntfyServer),
          headers: {'Content-Type': 'application/json; charset=utf-8'},
          body: jsonEncode({
            'topic': topic,
            'title': notice.title,
            'message': notice.message,
            'priority': notice.priority,
          }),
        ),
      );
      // Un 200 prouve seulement que ntfy.sh a pris le message : l'id permet
      // de le retrouver ensuite dans l'historique de l'appli du téléphone.
      if (sent != null) log(_sentLine(sent.body));
    }

    final ping = healthcheckUrl;
    if (ping != null) {
      final failed = exitCodeFor(outcome) != 0;
      await _send(
        'healthchecks',
        () => client.get(Uri.parse(failed ? '$ping/fail' : ping)),
      );
    }
  }

  /// La réponse si le service l'a acceptée (200), sinon `null` après avoir
  /// noté pourquoi.
  Future<http.Response?> _send(
    String service,
    Future<http.Response> Function() request,
  ) async {
    try {
      final response = await request();
      if (response.statusCode == 200) return response;
      log('$service a répondu ${response.statusCode}');
    } on Exception catch (error) {
      log('$service injoignable : $error');
    }
    return null;
  }

  static String _sentLine(String body) {
    const line = 'ntfy : notification envoyée';
    try {
      if (jsonDecode(body) case {'id': final String id}) {
        return '$line (id $id)';
      }
    } on FormatException {
      // Réponse illisible : l'envoi a réussi quand même.
    }
    return line;
  }
}
