// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'carousel_settings.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$CarouselSettings {


/// Create a copy of CarouselSettings
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CarouselSettingsCopyWith<CarouselSettings> get copyWith => _$CarouselSettingsCopyWithImpl<CarouselSettings>(this as CarouselSettings, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as CarouselSettings;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CarouselSettings&&(identical(other.intervalSeconds, _this.intervalSeconds) || other.intervalSeconds == _this.intervalSeconds)&&const DeepCollectionEquality().equals(other.order, _this.order)&&const DeepCollectionEquality().equals(other.hidden, _this.hidden)&&(identical(other.home, _this.home) || other.home == _this.home));
}


@override
int get hashCode {
  final _this = this as CarouselSettings;
  return Object.hash(runtimeType,_this.intervalSeconds,const DeepCollectionEquality().hash(_this.order),const DeepCollectionEquality().hash(_this.hidden),_this.home);
}

@override
String toString() {
  final _this = this as CarouselSettings;
  return 'CarouselSettings(intervalSeconds: ${_this.intervalSeconds}, order: ${_this.order}, hidden: ${_this.hidden}, home: ${_this.home})';
}


}

/// @nodoc
abstract mixin class $CarouselSettingsCopyWith<$Res>  {
  factory $CarouselSettingsCopyWith(CarouselSettings value, $Res Function(CarouselSettings) _then) = _$CarouselSettingsCopyWithImpl;
@useResult
$Res call({
 int intervalSeconds, List<String> order, Set<String> hidden, String home
});




}
/// @nodoc
class _$CarouselSettingsCopyWithImpl<$Res>
    implements $CarouselSettingsCopyWith<$Res> {
  _$CarouselSettingsCopyWithImpl(this._self, this._then);

  final CarouselSettings _self;
  final $Res Function(CarouselSettings) _then;

/// Create a copy of CarouselSettings
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? intervalSeconds = null,Object? order = null,Object? hidden = null,Object? home = null,}) {
  return _then(CarouselSettings(
intervalSeconds: null == intervalSeconds ? _self.intervalSeconds : intervalSeconds // ignore: cast_nullable_to_non_nullable
as int,order: null == order ? _self.order : order // ignore: cast_nullable_to_non_nullable
as List<String>,hidden: null == hidden ? _self.hidden : hidden // ignore: cast_nullable_to_non_nullable
as Set<String>,home: null == home ? _self.home : home // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}



// dart format on
