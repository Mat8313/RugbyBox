import 'package:json_annotation/json_annotation.dart';

part 'espn_dtos.g.dart';

// Miroir fidèle du JSON d'ESPN. Tous les champs sont nullables : une clé
// peut disparaître du jour au lendemain. Aucune règle métier ici.

// --- Scoreboard (`scoreboard?dates=AAAAMMJJ`) ---

/// Les matchs de la période demandée.
@JsonSerializable(createToJson: false)
class const EspnScoreboardDto({required final List<EspnEventDto>? events}) {
  factory EspnScoreboardDto.fromJson(Map<String, dynamic> json) =>
      _$EspnScoreboardDtoFromJson(json);
}

/// Un match (`events[]`).
@JsonSerializable(createToJson: false)
class const EspnEventDto({
  required final String? id,
  required final String? date,
  required final EspnStatusDto? status,
  required final List<EspnCompetitionDto>? competitions,
}) {
  factory EspnEventDto.fromJson(Map<String, dynamic> json) =>
      _$EspnEventDtoFromJson(json);
}

/// Le détail du statut (`status.type`).
@JsonSerializable(createToJson: false)
class const EspnTypeDto({
  required final String? name,
  required final String? state,

  /// Gardé car `state: 'post'` ne garantit pas un match allé à son terme :
  /// seul `completed: true` permet de le déclarer terminé.
  required final bool? completed,
}) {
  factory EspnTypeDto.fromJson(Map<String, dynamic> json) =>
      _$EspnTypeDtoFromJson(json);
}

/// Le statut d'un match (`events[].status`).
@JsonSerializable(createToJson: false)
class const EspnStatusDto({required final EspnTypeDto? type}) {
  factory EspnStatusDto.fromJson(Map<String, dynamic> json) =>
      _$EspnStatusDtoFromJson(json);
}

/// La rencontre elle-même (`events[].competitions[]`).
@JsonSerializable(createToJson: false)
class const EspnCompetitionDto({
  required final List<EspnCompetitorDto>? competitors,
}) {
  factory EspnCompetitionDto.fromJson(Map<String, dynamic> json) =>
      _$EspnCompetitionDtoFromJson(json);
}

/// Une équipe (`competitors[].team`, `entries[].team`).
@JsonSerializable(explicitToJson: true)
class const EspnTeamDto({
  required final String? id,
  required final String? displayName,
}) {
  factory EspnTeamDto.fromJson(Map<String, dynamic> json) =>
      _$EspnTeamDtoFromJson(json);

  /// Pour garder le classement sur la carte SD.
  Map<String, dynamic> toJson() => _$EspnTeamDtoToJson(this);
}

/// Un des deux camps d'un match (`competitions[].competitors[]`).
@JsonSerializable(createToJson: false)
class const EspnCompetitorDto({
  required final String? homeAway,
  required final String? score,
  required final EspnTeamDto? team,
}) {
  factory EspnCompetitorDto.fromJson(Map<String, dynamic> json) =>
      _$EspnCompetitorDtoFromJson(json);
}

// --- Classement (`standings?season=AAAA`) ---
// Réponse → groupes → tableau → lignes → équipe + stats.

/// La réponse du classement.
@JsonSerializable(explicitToJson: true)
class const EspnStandingsDto({
  required final List<EspnStandingsGroupDto>? children,
}) {
  factory EspnStandingsDto.fromJson(Map<String, dynamic> json) =>
      _$EspnStandingsDtoFromJson(json);

  /// Pour garder le classement sur la carte SD.
  Map<String, dynamic> toJson() => _$EspnStandingsDtoToJson(this);
}

/// Un groupe du classement (`children[]`) : le Top 14 entier, ou une poule.
@JsonSerializable(explicitToJson: true)
class const EspnStandingsGroupDto({
  required final EspnStandingsTableDto? standings,

  /// Nom du groupe (« Pool 1 », « Top 14 »).
  final String? name,
}) {
  factory EspnStandingsGroupDto.fromJson(Map<String, dynamic> json) =>
      _$EspnStandingsGroupDtoFromJson(json);

  /// Pour garder le classement sur la carte SD.
  Map<String, dynamic> toJson() => _$EspnStandingsGroupDtoToJson(this);
}

/// Le tableau d'un groupe (`children[].standings`).
@JsonSerializable(explicitToJson: true)
class const EspnStandingsTableDto({
  required final List<EspnStandingEntryDto>? entries,
}) {
  factory EspnStandingsTableDto.fromJson(Map<String, dynamic> json) =>
      _$EspnStandingsTableDtoFromJson(json);

  /// Pour garder le classement sur la carte SD.
  Map<String, dynamic> toJson() => _$EspnStandingsTableDtoToJson(this);
}

/// Une ligne du tableau (`standings.entries[]`) : une équipe et ses stats.
@JsonSerializable(explicitToJson: true)
class const EspnStandingEntryDto({
  required final EspnTeamDto? team,
  required final List<EspnStatDto>? stats,
}) {
  factory EspnStandingEntryDto.fromJson(Map<String, dynamic> json) =>
      _$EspnStandingEntryDtoFromJson(json);

  /// Pour garder le classement sur la carte SD.
  Map<String, dynamic> toJson() => _$EspnStandingEntryDtoToJson(this);
}

/// Une statistique d'une ligne (`entries[].stats[]`), par ex.
/// `{"name": "gamesWon", "value": 3.0, "displayValue": "3", ...}`.
@JsonSerializable(explicitToJson: true)
class const EspnStatDto({
  required final String? name,
  required final double? value,
}) {
  factory EspnStatDto.fromJson(Map<String, dynamic> json) =>
      _$EspnStatDtoFromJson(json);

  /// Pour garder le classement sur la carte SD.
  Map<String, dynamic> toJson() => _$EspnStatDtoToJson(this);
}

// --- Résumé d'un match (`summary?event=ID`) ---
// Les feuilles de match, et l'en-tête (état, camps, événements).

/// Le résumé d'un match.
@JsonSerializable(createToJson: false)
class const EspnSummaryDto({
  required final List<EspnRosterDto>? rosters,
  required final EspnSummaryHeaderDto? header,

  /// Les cinq derniers matchs de chaque équipe, toutes compétitions.
  required final List<EspnTeamGamesDto>? lastFiveGames,

  /// Les dernières rencontres entre les deux équipes, vues par l'une
  /// d'elles (`team`).
  required final List<EspnTeamGamesDto>? headToHeadGames,
}) {
  factory EspnSummaryDto.fromJson(Map<String, dynamic> json) =>
      _$EspnSummaryDtoFromJson(json);
}

/// La feuille de match d'un camp (`rosters[]`).
@JsonSerializable(createToJson: false)
class const EspnRosterDto({
  required final String? homeAway,
  required final EspnTeamDto? team,
  required final List<EspnRosterEntryDto>? roster,
}) {
  factory EspnRosterDto.fromJson(Map<String, dynamic> json) =>
      _$EspnRosterDtoFromJson(json);
}

/// Un joueur de la feuille (`roster[]`).
///
/// Pas de `starter` ni de `captain` : ESPN les laisse toujours à `false`.
/// Seul le numéro (`jersey`) dit qui est titulaire (1 à 15).
@JsonSerializable(createToJson: false)
class const EspnRosterEntryDto({
  required final String? jersey,
  required final EspnAthleteDto? athlete,
}) {
  factory EspnRosterEntryDto.fromJson(Map<String, dynamic> json) =>
      _$EspnRosterEntryDtoFromJson(json);
}

/// Le joueur lui-même (`roster[].athlete`).
@JsonSerializable(createToJson: false)
class const EspnAthleteDto({
  required final String? displayName,
  required final String? shortName,
  required final String? lastName,
}) {
  factory EspnAthleteDto.fromJson(Map<String, dynamic> json) =>
      _$EspnAthleteDtoFromJson(json);
}

/// L'en-tête du résumé (`header`).
@JsonSerializable(createToJson: false)
class const EspnSummaryHeaderDto({
  required final List<EspnSummaryCompetitionDto>? competitions,
}) {
  factory EspnSummaryHeaderDto.fromJson(Map<String, dynamic> json) =>
      _$EspnSummaryHeaderDtoFromJson(json);
}

/// La rencontre vue par le résumé (`header.competitions[]`).
@JsonSerializable(createToJson: false)
class const EspnSummaryCompetitionDto({
  required final EspnStatusDto? status,
  required final List<EspnCompetitorDto>? competitors,

  /// Les événements du match, dans l'ordre : essais, transformations,
  /// pénalités, cartons, remplacements…
  required final List<EspnDetailDto>? details,
}) {
  factory EspnSummaryCompetitionDto.fromJson(Map<String, dynamic> json) =>
      _$EspnSummaryCompetitionDtoFromJson(json);
}

/// Un événement du match (`details[]`).
@JsonSerializable(createToJson: false)
class const EspnDetailDto({
  required final EspnDetailTypeDto? type,
  required final EspnClockDto? clock,
  required final EspnTeamDto? team,
  required final List<EspnParticipantDto>? participants,

  /// Le score juste après l'événement.
  required final num? homeScore,
  required final num? awayScore,
}) {
  factory EspnDetailDto.fromJson(Map<String, dynamic> json) =>
      _$EspnDetailDtoFromJson(json);
}

/// La nature d'un événement (`details[].type`) : `text` vaut `try`,
/// `conversion`, `penalty goal`, `yellow card`…
@JsonSerializable(createToJson: false)
class const EspnDetailTypeDto({
  required final String? id,
  required final String? text,
}) {
  factory EspnDetailTypeDto.fromJson(Map<String, dynamic> json) =>
      _$EspnDetailTypeDtoFromJson(json);
}

/// Le moment d'un événement (`details[].clock`) : `displayValue` = `22'`.
@JsonSerializable(createToJson: false)
class const EspnClockDto({required final String? displayValue}) {
  factory EspnClockDto.fromJson(Map<String, dynamic> json) =>
      _$EspnClockDtoFromJson(json);
}

/// Un joueur concerné par l'événement (`details[].participants[]`).
@JsonSerializable(createToJson: false)
class const EspnParticipantDto({required final EspnAthleteDto? athlete}) {
  factory EspnParticipantDto.fromJson(Map<String, dynamic> json) =>
      _$EspnParticipantDtoFromJson(json);
}

/// Des matchs passés vus par une équipe (`lastFiveGames[]`,
/// `headToHeadGames[]`).
@JsonSerializable(createToJson: false)
class const EspnTeamGamesDto({
  required final EspnTeamDto? team,
  required final List<EspnPastGameDto>? events,
}) {
  factory EspnTeamGamesDto.fromJson(Map<String, dynamic> json) =>
      _$EspnTeamGamesDtoFromJson(json);
}

/// Un match passé (`lastFiveGames[].events[]`). Les scores sont des
/// textes (`'28'`).
@JsonSerializable(createToJson: false)
class const EspnPastGameDto({
  required final String? gameDate,
  required final String? homeTeamId,
  required final String? awayTeamId,
  required final String? homeTeamScore,
  required final String? awayTeamScore,
  required final EspnTeamDto? opponent,

  /// Les liens vers ESPN : leur adresse porte l'id de la compétition
  /// (`…/league/267979`).
  required final List<EspnLinkDto>? links,
}) {
  factory EspnPastGameDto.fromJson(Map<String, dynamic> json) =>
      _$EspnPastGameDtoFromJson(json);
}

/// Un lien vers le site d'ESPN.
@JsonSerializable(createToJson: false)
class const EspnLinkDto({required final String? href}) {
  factory EspnLinkDto.fromJson(Map<String, dynamic> json) =>
      _$EspnLinkDtoFromJson(json);
}
