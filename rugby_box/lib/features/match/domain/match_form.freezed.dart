// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'match_form.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$PastGame {


/// Create a copy of PastGame
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PastGameCopyWith<PastGame> get copyWith => _$PastGameCopyWithImpl<PastGame>(this as PastGame, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as PastGame;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PastGame&&(identical(other.kickoffUtc, _this.kickoffUtc) || other.kickoffUtc == _this.kickoffUtc)&&(identical(other.opponent, _this.opponent) || other.opponent == _this.opponent)&&(identical(other.atHome, _this.atHome) || other.atHome == _this.atHome)&&(identical(other.score, _this.score) || other.score == _this.score)&&(identical(other.opponentScore, _this.opponentScore) || other.opponentScore == _this.opponentScore)&&(identical(other.competition, _this.competition) || other.competition == _this.competition));
}


@override
int get hashCode {
  final _this = this as PastGame;
  return Object.hash(runtimeType,_this.kickoffUtc,_this.opponent,_this.atHome,_this.score,_this.opponentScore,_this.competition);
}

@override
String toString() {
  final _this = this as PastGame;
  return 'PastGame(kickoffUtc: ${_this.kickoffUtc}, opponent: ${_this.opponent}, atHome: ${_this.atHome}, score: ${_this.score}, opponentScore: ${_this.opponentScore}, competition: ${_this.competition})';
}


}

/// @nodoc
abstract mixin class $PastGameCopyWith<$Res>  {
  factory $PastGameCopyWith(PastGame value, $Res Function(PastGame) _then) = _$PastGameCopyWithImpl;
@useResult
$Res call({
 DateTime kickoffUtc, Team opponent, bool atHome, int score, int opponentScore, String? competition
});


$TeamCopyWith<$Res> get opponent;

}
/// @nodoc
class _$PastGameCopyWithImpl<$Res>
    implements $PastGameCopyWith<$Res> {
  _$PastGameCopyWithImpl(this._self, this._then);

  final PastGame _self;
  final $Res Function(PastGame) _then;

/// Create a copy of PastGame
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? kickoffUtc = null,Object? opponent = null,Object? atHome = null,Object? score = null,Object? opponentScore = null,Object? competition = freezed,}) {
  return _then(PastGame(
kickoffUtc: null == kickoffUtc ? _self.kickoffUtc : kickoffUtc // ignore: cast_nullable_to_non_nullable
as DateTime,opponent: null == opponent ? _self.opponent : opponent // ignore: cast_nullable_to_non_nullable
as Team,atHome: null == atHome ? _self.atHome : atHome // ignore: cast_nullable_to_non_nullable
as bool,score: null == score ? _self.score : score // ignore: cast_nullable_to_non_nullable
as int,opponentScore: null == opponentScore ? _self.opponentScore : opponentScore // ignore: cast_nullable_to_non_nullable
as int,competition: freezed == competition ? _self.competition : competition // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}
/// Create a copy of PastGame
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$TeamCopyWith<$Res> get opponent {
  
  return $TeamCopyWith<$Res>(_self.opponent, (value) {
    return _then(_self.copyWith(opponent: value));
  });
}
}



/// @nodoc
mixin _$MatchForm {


/// Create a copy of MatchForm
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MatchFormCopyWith<MatchForm> get copyWith => _$MatchFormCopyWithImpl<MatchForm>(this as MatchForm, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as MatchForm;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MatchForm&&const DeepCollectionEquality().equals(other.home, _this.home)&&const DeepCollectionEquality().equals(other.away, _this.away)&&const DeepCollectionEquality().equals(other.headToHead, _this.headToHead));
}


@override
int get hashCode {
  final _this = this as MatchForm;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.home),const DeepCollectionEquality().hash(_this.away),const DeepCollectionEquality().hash(_this.headToHead));
}

@override
String toString() {
  final _this = this as MatchForm;
  return 'MatchForm(home: ${_this.home}, away: ${_this.away}, headToHead: ${_this.headToHead})';
}


}

/// @nodoc
abstract mixin class $MatchFormCopyWith<$Res>  {
  factory $MatchFormCopyWith(MatchForm value, $Res Function(MatchForm) _then) = _$MatchFormCopyWithImpl;
@useResult
$Res call({
 List<PastGame> home, List<PastGame> away, List<PastGame> headToHead
});




}
/// @nodoc
class _$MatchFormCopyWithImpl<$Res>
    implements $MatchFormCopyWith<$Res> {
  _$MatchFormCopyWithImpl(this._self, this._then);

  final MatchForm _self;
  final $Res Function(MatchForm) _then;

/// Create a copy of MatchForm
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? home = null,Object? away = null,Object? headToHead = null,}) {
  return _then(MatchForm(
home: null == home ? _self.home : home // ignore: cast_nullable_to_non_nullable
as List<PastGame>,away: null == away ? _self.away : away // ignore: cast_nullable_to_non_nullable
as List<PastGame>,headToHead: null == headToHead ? _self.headToHead : headToHead // ignore: cast_nullable_to_non_nullable
as List<PastGame>,
  ));
}

}



// dart format on
