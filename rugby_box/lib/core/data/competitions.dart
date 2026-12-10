import '../domain/competition.dart';

/// Les compétitions qu'ESPN couvre et que la box sait suivre, dans l'ordre
/// d'affichage. Recensées le 10/12/2026 (`sports.core.api.espn.com/v2/
/// sports/rugby/leagues`) ; la Pro D2 n'y est pas.
///
/// Pièges d'ESPN, vus ce jour-là :
/// - les tests de la France (juillet, novembre) sont dans la « Nations
///   Championship », pas dans « International Test Match » ;
/// - le classement de la Champions Cup 2027 est à jour malgré son
///   libellé « 2023/24 » ; celui de la Challenge Cup 2027 est vide ;
/// - « The Rugby Championship » (`244293`) est vide : ses matchs sont
///   dans les tests internationaux.
const top14 = Competition(
  id: '270559',
  name: 'Top 14',
  shortName: 'TOP 14',
  format: CompetitionFormat.league,
);

const allCompetitions = [
  top14,
  Competition(
    id: '271937',
    name: 'Champions Cup',
    shortName: 'CHAMPIONS CUP',
    format: CompetitionFormat.pools,
  ),
  Competition(
    id: '272073',
    name: 'Challenge Cup',
    shortName: 'CHALLENGE CUP',
    format: CompetitionFormat.pools,
  ),
  Competition(
    id: '180659',
    name: 'Tournoi des Six Nations',
    shortName: '6 NATIONS',
    format: CompetitionFormat.league,
  ),
  Competition(
    id: '17567',
    name: 'Nations Championship',
    shortName: 'NATIONS CHAMP.',
    format: CompetitionFormat.pools,
    crossesNewYear: false,
  ),
  Competition(
    id: '164205',
    name: 'Coupe du monde',
    shortName: 'COUPE DU MONDE',
    format: CompetitionFormat.pools,
    crossesNewYear: false,
  ),
  Competition(
    id: '289234',
    name: 'Tests internationaux',
    shortName: 'TEST',
    format: CompetitionFormat.noTable,
    crossesNewYear: false,
  ),
  Competition(
    id: '267979',
    name: 'Premiership',
    shortName: 'PREMIERSHIP',
    format: CompetitionFormat.league,
  ),
  Competition(
    id: '270557',
    name: 'United Rugby Championship',
    shortName: 'URC',
    format: CompetitionFormat.league,
  ),
  Competition(
    id: '242041',
    name: 'Super Rugby Pacific',
    shortName: 'SUPER RUGBY',
    format: CompetitionFormat.league,
    crossesNewYear: false,
  ),
];

/// Suivies au premier démarrage : le Top 14, les coupes d'Europe et tout
/// ce que joue le XV de France.
const defaultFollowedCompetitionIds = {
  '270559',
  '271937',
  '272073',
  '180659',
  '17567',
  '164205',
};

/// La compétition d'id ESPN [id], ou `null` si la box ne la connaît pas.
Competition? competitionById(String id) =>
    allCompetitions.where((c) => c.id == id).firstOrNull;
