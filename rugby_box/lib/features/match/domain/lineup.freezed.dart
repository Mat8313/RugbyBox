// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'lineup.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$LineupPlayer {


/// Create a copy of LineupPlayer
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LineupPlayerCopyWith<LineupPlayer> get copyWith => _$LineupPlayerCopyWithImpl<LineupPlayer>(this as LineupPlayer, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as LineupPlayer;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LineupPlayer&&(identical(other.number, _this.number) || other.number == _this.number)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.lastName, _this.lastName) || other.lastName == _this.lastName));
}


@override
int get hashCode {
  final _this = this as LineupPlayer;
  return Object.hash(runtimeType,_this.number,_this.name,_this.lastName);
}

@override
String toString() {
  final _this = this as LineupPlayer;
  return 'LineupPlayer(number: ${_this.number}, name: ${_this.name}, lastName: ${_this.lastName})';
}


}

/// @nodoc
abstract mixin class $LineupPlayerCopyWith<$Res>  {
  factory $LineupPlayerCopyWith(LineupPlayer value, $Res Function(LineupPlayer) _then) = _$LineupPlayerCopyWithImpl;
@useResult
$Res call({
 int number, String name, String lastName
});




}
/// @nodoc
class _$LineupPlayerCopyWithImpl<$Res>
    implements $LineupPlayerCopyWith<$Res> {
  _$LineupPlayerCopyWithImpl(this._self, this._then);

  final LineupPlayer _self;
  final $Res Function(LineupPlayer) _then;

/// Create a copy of LineupPlayer
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? number = null,Object? name = null,Object? lastName = null,}) {
  return _then(LineupPlayer(
number: null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as int,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,lastName: null == lastName ? _self.lastName : lastName // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}



/// @nodoc
mixin _$TeamLineup {


/// Create a copy of TeamLineup
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TeamLineupCopyWith<TeamLineup> get copyWith => _$TeamLineupCopyWithImpl<TeamLineup>(this as TeamLineup, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as TeamLineup;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TeamLineup&&const DeepCollectionEquality().equals(other.starters, _this.starters)&&const DeepCollectionEquality().equals(other.replacements, _this.replacements));
}


@override
int get hashCode {
  final _this = this as TeamLineup;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.starters),const DeepCollectionEquality().hash(_this.replacements));
}

@override
String toString() {
  final _this = this as TeamLineup;
  return 'TeamLineup(starters: ${_this.starters}, replacements: ${_this.replacements})';
}


}

/// @nodoc
abstract mixin class $TeamLineupCopyWith<$Res>  {
  factory $TeamLineupCopyWith(TeamLineup value, $Res Function(TeamLineup) _then) = _$TeamLineupCopyWithImpl;
@useResult
$Res call({
 List<LineupPlayer> starters, List<LineupPlayer> replacements
});




}
/// @nodoc
class _$TeamLineupCopyWithImpl<$Res>
    implements $TeamLineupCopyWith<$Res> {
  _$TeamLineupCopyWithImpl(this._self, this._then);

  final TeamLineup _self;
  final $Res Function(TeamLineup) _then;

/// Create a copy of TeamLineup
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? starters = null,Object? replacements = null,}) {
  return _then(TeamLineup(
starters: null == starters ? _self.starters : starters // ignore: cast_nullable_to_non_nullable
as List<LineupPlayer>,replacements: null == replacements ? _self.replacements : replacements // ignore: cast_nullable_to_non_nullable
as List<LineupPlayer>,
  ));
}

}



/// @nodoc
mixin _$MatchLineup {


/// Create a copy of MatchLineup
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MatchLineupCopyWith<MatchLineup> get copyWith => _$MatchLineupCopyWithImpl<MatchLineup>(this as MatchLineup, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as MatchLineup;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MatchLineup&&(identical(other.home, _this.home) || other.home == _this.home)&&(identical(other.away, _this.away) || other.away == _this.away));
}


@override
int get hashCode {
  final _this = this as MatchLineup;
  return Object.hash(runtimeType,_this.home,_this.away);
}

@override
String toString() {
  final _this = this as MatchLineup;
  return 'MatchLineup(home: ${_this.home}, away: ${_this.away})';
}


}

/// @nodoc
abstract mixin class $MatchLineupCopyWith<$Res>  {
  factory $MatchLineupCopyWith(MatchLineup value, $Res Function(MatchLineup) _then) = _$MatchLineupCopyWithImpl;
@useResult
$Res call({
 TeamLineup home, TeamLineup away
});


$TeamLineupCopyWith<$Res> get home;$TeamLineupCopyWith<$Res> get away;

}
/// @nodoc
class _$MatchLineupCopyWithImpl<$Res>
    implements $MatchLineupCopyWith<$Res> {
  _$MatchLineupCopyWithImpl(this._self, this._then);

  final MatchLineup _self;
  final $Res Function(MatchLineup) _then;

/// Create a copy of MatchLineup
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? home = null,Object? away = null,}) {
  return _then(MatchLineup(
home: null == home ? _self.home : home // ignore: cast_nullable_to_non_nullable
as TeamLineup,away: null == away ? _self.away : away // ignore: cast_nullable_to_non_nullable
as TeamLineup,
  ));
}
/// Create a copy of MatchLineup
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$TeamLineupCopyWith<$Res> get home {
  
  return $TeamLineupCopyWith<$Res>(_self.home, (value) {
    return _then(_self.copyWith(home: value));
  });
}/// Create a copy of MatchLineup
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$TeamLineupCopyWith<$Res> get away {
  
  return $TeamLineupCopyWith<$Res>(_self.away, (value) {
    return _then(_self.copyWith(away: value));
  });
}
}



// dart format on
