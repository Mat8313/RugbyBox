// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'espn_dtos.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

EspnScoreboardDto _$EspnScoreboardDtoFromJson(Map<String, dynamic> json) =>
    EspnScoreboardDto(
      events: (json['events'] as List<dynamic>?)
          ?.map((e) => EspnEventDto.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

EspnEventDto _$EspnEventDtoFromJson(Map<String, dynamic> json) => EspnEventDto(
  id: json['id'] as String?,
  date: json['date'] as String?,
  status: json['status'] == null
      ? null
      : EspnStatusDto.fromJson(json['status'] as Map<String, dynamic>),
  competitions: (json['competitions'] as List<dynamic>?)
      ?.map((e) => EspnCompetitionDto.fromJson(e as Map<String, dynamic>))
      .toList(),
);

EspnTypeDto _$EspnTypeDtoFromJson(Map<String, dynamic> json) => EspnTypeDto(
  name: json['name'] as String?,
  state: json['state'] as String?,
  completed: json['completed'] as bool?,
);

EspnStatusDto _$EspnStatusDtoFromJson(Map<String, dynamic> json) =>
    EspnStatusDto(
      type: json['type'] == null
          ? null
          : EspnTypeDto.fromJson(json['type'] as Map<String, dynamic>),
    );

EspnCompetitionDto _$EspnCompetitionDtoFromJson(Map<String, dynamic> json) =>
    EspnCompetitionDto(
      competitors: (json['competitors'] as List<dynamic>?)
          ?.map((e) => EspnCompetitorDto.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

EspnTeamDto _$EspnTeamDtoFromJson(Map<String, dynamic> json) => EspnTeamDto(
  id: json['id'] as String?,
  displayName: json['displayName'] as String?,
);

Map<String, dynamic> _$EspnTeamDtoToJson(EspnTeamDto instance) =>
    <String, dynamic>{'id': instance.id, 'displayName': instance.displayName};

EspnCompetitorDto _$EspnCompetitorDtoFromJson(Map<String, dynamic> json) =>
    EspnCompetitorDto(
      homeAway: json['homeAway'] as String?,
      score: json['score'] as String?,
      team: json['team'] == null
          ? null
          : EspnTeamDto.fromJson(json['team'] as Map<String, dynamic>),
    );

EspnStandingsDto _$EspnStandingsDtoFromJson(Map<String, dynamic> json) =>
    EspnStandingsDto(
      children: (json['children'] as List<dynamic>?)
          ?.map(
            (e) => EspnStandingsGroupDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
    );

Map<String, dynamic> _$EspnStandingsDtoToJson(EspnStandingsDto instance) =>
    <String, dynamic>{
      'children': instance.children?.map((e) => e.toJson()).toList(),
    };

EspnStandingsGroupDto _$EspnStandingsGroupDtoFromJson(
  Map<String, dynamic> json,
) => EspnStandingsGroupDto(
  standings: json['standings'] == null
      ? null
      : EspnStandingsTableDto.fromJson(
          json['standings'] as Map<String, dynamic>,
        ),
  name: json['name'] as String?,
);

Map<String, dynamic> _$EspnStandingsGroupDtoToJson(
  EspnStandingsGroupDto instance,
) => <String, dynamic>{
  'standings': instance.standings?.toJson(),
  'name': instance.name,
};

EspnStandingsTableDto _$EspnStandingsTableDtoFromJson(
  Map<String, dynamic> json,
) => EspnStandingsTableDto(
  entries: (json['entries'] as List<dynamic>?)
      ?.map((e) => EspnStandingEntryDto.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$EspnStandingsTableDtoToJson(
  EspnStandingsTableDto instance,
) => <String, dynamic>{
  'entries': instance.entries?.map((e) => e.toJson()).toList(),
};

EspnStandingEntryDto _$EspnStandingEntryDtoFromJson(
  Map<String, dynamic> json,
) => EspnStandingEntryDto(
  team: json['team'] == null
      ? null
      : EspnTeamDto.fromJson(json['team'] as Map<String, dynamic>),
  stats: (json['stats'] as List<dynamic>?)
      ?.map((e) => EspnStatDto.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$EspnStandingEntryDtoToJson(
  EspnStandingEntryDto instance,
) => <String, dynamic>{
  'team': instance.team?.toJson(),
  'stats': instance.stats?.map((e) => e.toJson()).toList(),
};

EspnStatDto _$EspnStatDtoFromJson(Map<String, dynamic> json) => EspnStatDto(
  name: json['name'] as String?,
  value: (json['value'] as num?)?.toDouble(),
);

Map<String, dynamic> _$EspnStatDtoToJson(EspnStatDto instance) =>
    <String, dynamic>{'name': instance.name, 'value': instance.value};

EspnSummaryDto _$EspnSummaryDtoFromJson(Map<String, dynamic> json) =>
    EspnSummaryDto(
      rosters: (json['rosters'] as List<dynamic>?)
          ?.map((e) => EspnRosterDto.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

EspnRosterDto _$EspnRosterDtoFromJson(Map<String, dynamic> json) =>
    EspnRosterDto(
      homeAway: json['homeAway'] as String?,
      team: json['team'] == null
          ? null
          : EspnTeamDto.fromJson(json['team'] as Map<String, dynamic>),
      roster: (json['roster'] as List<dynamic>?)
          ?.map((e) => EspnRosterEntryDto.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

EspnRosterEntryDto _$EspnRosterEntryDtoFromJson(Map<String, dynamic> json) =>
    EspnRosterEntryDto(
      jersey: json['jersey'] as String?,
      athlete: json['athlete'] == null
          ? null
          : EspnAthleteDto.fromJson(json['athlete'] as Map<String, dynamic>),
    );

EspnAthleteDto _$EspnAthleteDtoFromJson(Map<String, dynamic> json) =>
    EspnAthleteDto(
      displayName: json['displayName'] as String?,
      shortName: json['shortName'] as String?,
      lastName: json['lastName'] as String?,
    );
