import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rugbybox_updater/src/monitoring.dart';
import 'package:rugbybox_updater/src/updater.dart';
import 'package:test/test.dart';

void main() {
  group('noticeFor', () {
    test('rien à dire quand rien ne change', () {
      expect(noticeFor(UpdateOutcome.upToDate, 'v0.2.5'), isNull);
      expect(noticeFor(UpdateOutcome.skippedBad, 'v0.2.5'), isNull);
      expect(noticeFor(UpdateOutcome.skippedManual, '20261214-x'), isNull);
    });

    test('une version installée : nouvelle normale', () {
      final notice = noticeFor(UpdateOutcome.installed, 'v0.2.5')!;

      expect(notice.title, 'RugbyBox à jour');
      expect(notice.message, 'Version v0.2.5 installée et démarrée.');
      expect(notice.priority, 3);
    });

    test('un retour en arrière : prioritaire, avec la version gardée', () {
      final notice = noticeFor(UpdateOutcome.rolledBack, 'v0.2.4')!;

      expect(notice.title, 'RugbyBox : mise à jour annulée');
      expect(
        notice.message,
        "La nouvelle version n'a pas démarré : retour à v0.2.4.",
      );
      expect(notice.priority, 4);
    });

    test('installée sans signal de vie : prioritaire', () {
      final notice = noticeFor(UpdateOutcome.installedWithoutSignal, 'v0.2.5')!;

      expect(notice.title, 'RugbyBox : à vérifier');
      expect(
        notice.message,
        "v0.2.5 installée, mais l'app ne donne pas signe de vie.",
      );
      expect(notice.priority, 4);
    });

    test('une panne de mise à jour : prioritaire', () {
      final notice = noticeFor(UpdateOutcome.failed, 'v0.2.4')!;

      expect(notice.title, 'RugbyBox : mise à jour en échec');
      expect(
        notice.message,
        'La mise à jour a échoué, la box reste en v0.2.4. '
        'Voir journalctl -u rugbybox-updater.',
      );
      expect(notice.priority, 4);
    });

    test('sans version connue', () {
      final notice = noticeFor(UpdateOutcome.failed, null)!;

      expect(notice.message, contains('la box reste en version inconnue'));
    });
  });

  group('Monitor.report', () {
    late List<http.Request> requests;
    late List<String> logs;

    Monitor monitorWith({
      String? ntfyTopic = 'rugbybox-a1b2c3',
      String? healthcheckUrl = 'https://hc-ping.com/uuid',
      int status = 200,
      String body = '',
      bool throws = false,
    }) {
      requests = [];
      logs = [];
      return Monitor(
        MockClient((request) async {
          requests.add(request);
          if (throws) throw http.ClientException('réseau coupé');
          return http.Response(body, status);
        }),
        ntfyServer: 'https://ntfy.sh',
        ntfyTopic: ntfyTopic,
        healthcheckUrl: healthcheckUrl,
        log: logs.add,
      );
    }

    test('publie la nouvelle sur ntfy, en JSON (accents compris)', () async {
      final monitor = monitorWith(healthcheckUrl: null);

      await monitor.report(UpdateOutcome.installed, 'v0.2.5');

      expect(requests, hasLength(1));
      final request = requests.single;
      expect(request.method, 'POST');
      expect(request.url.toString(), 'https://ntfy.sh');
      expect(request.headers['Content-Type'], startsWith('application/json'));
      expect(jsonDecode(utf8.decode(request.bodyBytes)), {
        'topic': 'rugbybox-a1b2c3',
        'title': 'RugbyBox à jour',
        'message': 'Version v0.2.5 installée et démarrée.',
        'priority': 3,
      });
    });

    test('rien sur ntfy quand rien ne change', () async {
      final monitor = monitorWith(healthcheckUrl: null);

      await monitor.report(UpdateOutcome.upToDate, 'v0.2.5');

      expect(requests, isEmpty);
    });

    test('sans sujet ntfy : pas de notification', () async {
      final monitor = monitorWith(ntfyTopic: null, healthcheckUrl: null);

      await monitor.report(UpdateOutcome.rolledBack, 'v0.2.4');

      expect(requests, isEmpty);
    });

    test('signal de vie à chaque passage qui va bien', () async {
      final monitor = monitorWith(ntfyTopic: null);

      await monitor.report(UpdateOutcome.upToDate, 'v0.2.5');

      expect(requests.single.url.toString(), 'https://hc-ping.com/uuid');
    });

    test('un passage en échec signale /fail', () async {
      final monitor = monitorWith(ntfyTopic: null);

      await monitor.report(UpdateOutcome.rolledBack, 'v0.2.4');

      expect(requests.single.url.toString(), 'https://hc-ping.com/uuid/fail');
    });

    test('les deux à la fois', () async {
      final monitor = monitorWith();

      await monitor.report(UpdateOutcome.failed, 'v0.2.4');

      expect(requests.map((r) => r.url.host), ['ntfy.sh', 'hc-ping.com']);
    });

    test('une panne réseau ne fait jamais échouer le passage', () async {
      final monitor = monitorWith(throws: true);

      await monitor.report(UpdateOutcome.installed, 'v0.2.5');

      expect(requests, hasLength(2), reason: 'le second est tenté malgré tout');
      expect(logs, hasLength(2));
      expect(logs.first, startsWith('ntfy injoignable'));
      expect(logs.last, startsWith('healthchecks injoignable'));
    });

    test('un refus du serveur est noté', () async {
      final monitor = monitorWith(status: 429);

      await monitor.report(UpdateOutcome.installed, 'v0.2.5');

      expect(logs, ['ntfy a répondu 429', 'healthchecks a répondu 429']);
    });

    test('une notification envoyée est notée, avec son id ntfy', () async {
      final monitor = monitorWith(
        healthcheckUrl: null,
        body: '{"id":"Ub4ZJtXxVV9Y","event":"message"}',
      );

      await monitor.report(UpdateOutcome.installed, 'v0.2.5');

      expect(logs, ['ntfy : notification envoyée (id Ub4ZJtXxVV9Y)']);
    });

    test('réponse de ntfy illisible : envoi noté quand même', () async {
      final monitor = monitorWith(healthcheckUrl: null, body: 'OK');

      await monitor.report(UpdateOutcome.installed, 'v0.2.5');

      expect(logs, ['ntfy : notification envoyée']);
    });

    test('réponse JSON sans id : envoi noté sans id', () async {
      final monitor = monitorWith(healthcheckUrl: null, body: '{"id":42}');

      await monitor.report(UpdateOutcome.installed, 'v0.2.5');

      expect(logs, ['ntfy : notification envoyée']);
    });

    test('signal de vie qui passe : rien dans le journal', () async {
      final monitor = monitorWith(ntfyTopic: null);

      await monitor.report(UpdateOutcome.upToDate, 'v0.2.5');

      expect(logs, isEmpty);
    });
  });
}
