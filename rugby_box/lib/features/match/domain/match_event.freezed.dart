// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'match_event.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$MatchEvent {


/// Create a copy of MatchEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MatchEventCopyWith<MatchEvent> get copyWith => _$MatchEventCopyWithImpl<MatchEvent>(this as MatchEvent, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as MatchEvent;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MatchEvent&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.clock, _this.clock) || other.clock == _this.clock)&&(identical(other.home, _this.home) || other.home == _this.home)&&(identical(other.player, _this.player) || other.player == _this.player)&&(identical(other.homeScore, _this.homeScore) || other.homeScore == _this.homeScore)&&(identical(other.awayScore, _this.awayScore) || other.awayScore == _this.awayScore));
}


@override
int get hashCode {
  final _this = this as MatchEvent;
  return Object.hash(runtimeType,_this.kind,_this.clock,_this.home,_this.player,_this.homeScore,_this.awayScore);
}

@override
String toString() {
  final _this = this as MatchEvent;
  return 'MatchEvent(kind: ${_this.kind}, clock: ${_this.clock}, home: ${_this.home}, player: ${_this.player}, homeScore: ${_this.homeScore}, awayScore: ${_this.awayScore})';
}


}

/// @nodoc
abstract mixin class $MatchEventCopyWith<$Res>  {
  factory $MatchEventCopyWith(MatchEvent value, $Res Function(MatchEvent) _then) = _$MatchEventCopyWithImpl;
@useResult
$Res call({
 MatchEventKind kind, String clock, bool home, String? player, int homeScore, int awayScore
});




}
/// @nodoc
class _$MatchEventCopyWithImpl<$Res>
    implements $MatchEventCopyWith<$Res> {
  _$MatchEventCopyWithImpl(this._self, this._then);

  final MatchEvent _self;
  final $Res Function(MatchEvent) _then;

/// Create a copy of MatchEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? kind = null,Object? clock = null,Object? home = null,Object? player = freezed,Object? homeScore = null,Object? awayScore = null,}) {
  return _then(MatchEvent(
kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as MatchEventKind,clock: null == clock ? _self.clock : clock // ignore: cast_nullable_to_non_nullable
as String,home: null == home ? _self.home : home // ignore: cast_nullable_to_non_nullable
as bool,player: freezed == player ? _self.player : player // ignore: cast_nullable_to_non_nullable
as String?,homeScore: null == homeScore ? _self.homeScore : homeScore // ignore: cast_nullable_to_non_nullable
as int,awayScore: null == awayScore ? _self.awayScore : awayScore // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}



// dart format on
