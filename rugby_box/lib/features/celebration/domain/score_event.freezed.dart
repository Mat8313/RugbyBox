// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'score_event.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ScoreEvent {


/// Create a copy of ScoreEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ScoreEventCopyWith<ScoreEvent> get copyWith => _$ScoreEventCopyWithImpl<ScoreEvent>(this as ScoreEvent, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ScoreEvent;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ScoreEvent&&(identical(other.team, _this.team) || other.team == _this.team)&&(identical(other.home, _this.home) || other.home == _this.home)&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.points, _this.points) || other.points == _this.points)&&(identical(other.homeBefore, _this.homeBefore) || other.homeBefore == _this.homeBefore)&&(identical(other.awayBefore, _this.awayBefore) || other.awayBefore == _this.awayBefore)&&(identical(other.homeAfter, _this.homeAfter) || other.homeAfter == _this.homeAfter)&&(identical(other.awayAfter, _this.awayAfter) || other.awayAfter == _this.awayAfter));
}


@override
int get hashCode {
  final _this = this as ScoreEvent;
  return Object.hash(runtimeType,_this.team,_this.home,_this.kind,_this.points,_this.homeBefore,_this.awayBefore,_this.homeAfter,_this.awayAfter);
}

@override
String toString() {
  final _this = this as ScoreEvent;
  return 'ScoreEvent(team: ${_this.team}, home: ${_this.home}, kind: ${_this.kind}, points: ${_this.points}, homeBefore: ${_this.homeBefore}, awayBefore: ${_this.awayBefore}, homeAfter: ${_this.homeAfter}, awayAfter: ${_this.awayAfter})';
}


}

/// @nodoc
abstract mixin class $ScoreEventCopyWith<$Res>  {
  factory $ScoreEventCopyWith(ScoreEvent value, $Res Function(ScoreEvent) _then) = _$ScoreEventCopyWithImpl;
@useResult
$Res call({
 Team team, bool home, ScoreKind kind, int points, int homeBefore, int awayBefore, int homeAfter, int awayAfter
});


$TeamCopyWith<$Res> get team;

}
/// @nodoc
class _$ScoreEventCopyWithImpl<$Res>
    implements $ScoreEventCopyWith<$Res> {
  _$ScoreEventCopyWithImpl(this._self, this._then);

  final ScoreEvent _self;
  final $Res Function(ScoreEvent) _then;

/// Create a copy of ScoreEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? team = null,Object? home = null,Object? kind = null,Object? points = null,Object? homeBefore = null,Object? awayBefore = null,Object? homeAfter = null,Object? awayAfter = null,}) {
  return _then(ScoreEvent(
team: null == team ? _self.team : team // ignore: cast_nullable_to_non_nullable
as Team,home: null == home ? _self.home : home // ignore: cast_nullable_to_non_nullable
as bool,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as ScoreKind,points: null == points ? _self.points : points // ignore: cast_nullable_to_non_nullable
as int,homeBefore: null == homeBefore ? _self.homeBefore : homeBefore // ignore: cast_nullable_to_non_nullable
as int,awayBefore: null == awayBefore ? _self.awayBefore : awayBefore // ignore: cast_nullable_to_non_nullable
as int,homeAfter: null == homeAfter ? _self.homeAfter : homeAfter // ignore: cast_nullable_to_non_nullable
as int,awayAfter: null == awayAfter ? _self.awayAfter : awayAfter // ignore: cast_nullable_to_non_nullable
as int,
  ));
}
/// Create a copy of ScoreEvent
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$TeamCopyWith<$Res> get team {
  
  return $TeamCopyWith<$Res>(_self.team, (value) {
    return _then(_self.copyWith(team: value));
  });
}
}



// dart format on
