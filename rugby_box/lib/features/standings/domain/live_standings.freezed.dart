// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'live_standings.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$BonusRule {


/// Create a copy of BonusRule
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BonusRuleCopyWith<BonusRule> get copyWith => _$BonusRuleCopyWithImpl<BonusRule>(this as BonusRule, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as BonusRule;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BonusRule&&(identical(other.losingMargin, _this.losingMargin) || other.losingMargin == _this.losingMargin));
}


@override
int get hashCode {
  final _this = this as BonusRule;
  return Object.hash(runtimeType,_this.losingMargin);
}

@override
String toString() {
  final _this = this as BonusRule;
  return 'BonusRule(losingMargin: ${_this.losingMargin})';
}


}

/// @nodoc
abstract mixin class $BonusRuleCopyWith<$Res>  {
  factory $BonusRuleCopyWith(BonusRule value, $Res Function(BonusRule) _then) = _$BonusRuleCopyWithImpl;
@useResult
$Res call({
 int losingMargin
});




}
/// @nodoc
class _$BonusRuleCopyWithImpl<$Res>
    implements $BonusRuleCopyWith<$Res> {
  _$BonusRuleCopyWithImpl(this._self, this._then);

  final BonusRule _self;
  final $Res Function(BonusRule) _then;

/// Create a copy of BonusRule
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? losingMargin = null,}) {
  return _then(BonusRule(
losingMargin: null == losingMargin ? _self.losingMargin : losingMargin // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}



/// @nodoc
mixin _$LiveScore {


/// Create a copy of LiveScore
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LiveScoreCopyWith<LiveScore> get copyWith => _$LiveScoreCopyWithImpl<LiveScore>(this as LiveScore, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as LiveScore;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LiveScore&&(identical(other.homeId, _this.homeId) || other.homeId == _this.homeId)&&(identical(other.awayId, _this.awayId) || other.awayId == _this.awayId)&&(identical(other.homeScore, _this.homeScore) || other.homeScore == _this.homeScore)&&(identical(other.awayScore, _this.awayScore) || other.awayScore == _this.awayScore)&&(identical(other.homeTries, _this.homeTries) || other.homeTries == _this.homeTries)&&(identical(other.awayTries, _this.awayTries) || other.awayTries == _this.awayTries));
}


@override
int get hashCode {
  final _this = this as LiveScore;
  return Object.hash(runtimeType,_this.homeId,_this.awayId,_this.homeScore,_this.awayScore,_this.homeTries,_this.awayTries);
}

@override
String toString() {
  final _this = this as LiveScore;
  return 'LiveScore(homeId: ${_this.homeId}, awayId: ${_this.awayId}, homeScore: ${_this.homeScore}, awayScore: ${_this.awayScore}, homeTries: ${_this.homeTries}, awayTries: ${_this.awayTries})';
}


}

/// @nodoc
abstract mixin class $LiveScoreCopyWith<$Res>  {
  factory $LiveScoreCopyWith(LiveScore value, $Res Function(LiveScore) _then) = _$LiveScoreCopyWithImpl;
@useResult
$Res call({
 String homeId, String awayId, int homeScore, int awayScore, int? homeTries, int? awayTries
});




}
/// @nodoc
class _$LiveScoreCopyWithImpl<$Res>
    implements $LiveScoreCopyWith<$Res> {
  _$LiveScoreCopyWithImpl(this._self, this._then);

  final LiveScore _self;
  final $Res Function(LiveScore) _then;

/// Create a copy of LiveScore
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? homeId = null,Object? awayId = null,Object? homeScore = null,Object? awayScore = null,Object? homeTries = freezed,Object? awayTries = freezed,}) {
  return _then(LiveScore(
homeId: null == homeId ? _self.homeId : homeId // ignore: cast_nullable_to_non_nullable
as String,awayId: null == awayId ? _self.awayId : awayId // ignore: cast_nullable_to_non_nullable
as String,homeScore: null == homeScore ? _self.homeScore : homeScore // ignore: cast_nullable_to_non_nullable
as int,awayScore: null == awayScore ? _self.awayScore : awayScore // ignore: cast_nullable_to_non_nullable
as int,homeTries: freezed == homeTries ? _self.homeTries : homeTries // ignore: cast_nullable_to_non_nullable
as int?,awayTries: freezed == awayTries ? _self.awayTries : awayTries // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}

}



/// @nodoc
mixin _$LiveStanding {


/// Create a copy of LiveStanding
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LiveStandingCopyWith<LiveStanding> get copyWith => _$LiveStandingCopyWithImpl<LiveStanding>(this as LiveStanding, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as LiveStanding;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LiveStanding&&(identical(other.row, _this.row) || other.row == _this.row)&&(identical(other.previousRank, _this.previousRank) || other.previousRank == _this.previousRank)&&(identical(other.playing, _this.playing) || other.playing == _this.playing));
}


@override
int get hashCode {
  final _this = this as LiveStanding;
  return Object.hash(runtimeType,_this.row,_this.previousRank,_this.playing);
}

@override
String toString() {
  final _this = this as LiveStanding;
  return 'LiveStanding(row: ${_this.row}, previousRank: ${_this.previousRank}, playing: ${_this.playing})';
}


}

/// @nodoc
abstract mixin class $LiveStandingCopyWith<$Res>  {
  factory $LiveStandingCopyWith(LiveStanding value, $Res Function(LiveStanding) _then) = _$LiveStandingCopyWithImpl;
@useResult
$Res call({
 StandingRow row, int previousRank, bool playing
});


$StandingRowCopyWith<$Res> get row;

}
/// @nodoc
class _$LiveStandingCopyWithImpl<$Res>
    implements $LiveStandingCopyWith<$Res> {
  _$LiveStandingCopyWithImpl(this._self, this._then);

  final LiveStanding _self;
  final $Res Function(LiveStanding) _then;

/// Create a copy of LiveStanding
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? row = null,Object? previousRank = null,Object? playing = null,}) {
  return _then(LiveStanding(
row: null == row ? _self.row : row // ignore: cast_nullable_to_non_nullable
as StandingRow,previousRank: null == previousRank ? _self.previousRank : previousRank // ignore: cast_nullable_to_non_nullable
as int,playing: null == playing ? _self.playing : playing // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}
/// Create a copy of LiveStanding
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$StandingRowCopyWith<$Res> get row {
  
  return $StandingRowCopyWith<$Res>(_self.row, (value) {
    return _then(_self.copyWith(row: value));
  });
}
}



// dart format on
