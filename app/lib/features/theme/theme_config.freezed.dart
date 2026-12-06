// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'theme_config.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$ThemeConfig {

 String get themeName; String get primaryColor; String get primaryHover; String get accentColor; String get surfaceColor; String get backgroundColor; String get textPrimary; DateTime? get updatedAt;
/// Create a copy of ThemeConfig
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ThemeConfigCopyWith<ThemeConfig> get copyWith => _$ThemeConfigCopyWithImpl<ThemeConfig>(this as ThemeConfig, _$identity);

  /// Serializes this ThemeConfig to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ThemeConfig;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ThemeConfig&&(identical(other.themeName, _this.themeName) || other.themeName == _this.themeName)&&(identical(other.primaryColor, _this.primaryColor) || other.primaryColor == _this.primaryColor)&&(identical(other.primaryHover, _this.primaryHover) || other.primaryHover == _this.primaryHover)&&(identical(other.accentColor, _this.accentColor) || other.accentColor == _this.accentColor)&&(identical(other.surfaceColor, _this.surfaceColor) || other.surfaceColor == _this.surfaceColor)&&(identical(other.backgroundColor, _this.backgroundColor) || other.backgroundColor == _this.backgroundColor)&&(identical(other.textPrimary, _this.textPrimary) || other.textPrimary == _this.textPrimary)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ThemeConfig;
  return Object.hash(runtimeType,_this.themeName,_this.primaryColor,_this.primaryHover,_this.accentColor,_this.surfaceColor,_this.backgroundColor,_this.textPrimary,_this.updatedAt);
}

@override
String toString() {
  final _this = this as ThemeConfig;
  return 'ThemeConfig(themeName: ${_this.themeName}, primaryColor: ${_this.primaryColor}, primaryHover: ${_this.primaryHover}, accentColor: ${_this.accentColor}, surfaceColor: ${_this.surfaceColor}, backgroundColor: ${_this.backgroundColor}, textPrimary: ${_this.textPrimary}, updatedAt: ${_this.updatedAt})';
}


}

/// @nodoc
abstract mixin class $ThemeConfigCopyWith<$Res>  {
  factory $ThemeConfigCopyWith(ThemeConfig value, $Res Function(ThemeConfig) _then) = _$ThemeConfigCopyWithImpl;
@useResult
$Res call({
 String themeName, String primaryColor, String primaryHover, String accentColor, String surfaceColor, String backgroundColor, String textPrimary, DateTime? updatedAt
});




}
/// @nodoc
class _$ThemeConfigCopyWithImpl<$Res>
    implements $ThemeConfigCopyWith<$Res> {
  _$ThemeConfigCopyWithImpl(this._self, this._then);

  final ThemeConfig _self;
  final $Res Function(ThemeConfig) _then;

/// Create a copy of ThemeConfig
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? themeName = null,Object? primaryColor = null,Object? primaryHover = null,Object? accentColor = null,Object? surfaceColor = null,Object? backgroundColor = null,Object? textPrimary = null,Object? updatedAt = freezed,}) {
  return _then(ThemeConfig(
themeName: null == themeName ? _self.themeName : themeName // ignore: cast_nullable_to_non_nullable
as String,primaryColor: null == primaryColor ? _self.primaryColor : primaryColor // ignore: cast_nullable_to_non_nullable
as String,primaryHover: null == primaryHover ? _self.primaryHover : primaryHover // ignore: cast_nullable_to_non_nullable
as String,accentColor: null == accentColor ? _self.accentColor : accentColor // ignore: cast_nullable_to_non_nullable
as String,surfaceColor: null == surfaceColor ? _self.surfaceColor : surfaceColor // ignore: cast_nullable_to_non_nullable
as String,backgroundColor: null == backgroundColor ? _self.backgroundColor : backgroundColor // ignore: cast_nullable_to_non_nullable
as String,textPrimary: null == textPrimary ? _self.textPrimary : textPrimary // ignore: cast_nullable_to_non_nullable
as String,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [ThemeConfig].
extension ThemeConfigPatterns on ThemeConfig {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ThemeConfig value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ThemeConfig() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ThemeConfig value)  $default,){
final _that = this;
switch (_that) {
case _ThemeConfig():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ThemeConfig value)?  $default,){
final _that = this;
switch (_that) {
case _ThemeConfig() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String themeName,  String primaryColor,  String primaryHover,  String accentColor,  String surfaceColor,  String backgroundColor,  String textPrimary,  DateTime? updatedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ThemeConfig() when $default != null:
return $default(_that.themeName,_that.primaryColor,_that.primaryHover,_that.accentColor,_that.surfaceColor,_that.backgroundColor,_that.textPrimary,_that.updatedAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String themeName,  String primaryColor,  String primaryHover,  String accentColor,  String surfaceColor,  String backgroundColor,  String textPrimary,  DateTime? updatedAt)  $default,) {final _that = this;
switch (_that) {
case _ThemeConfig():
return $default(_that.themeName,_that.primaryColor,_that.primaryHover,_that.accentColor,_that.surfaceColor,_that.backgroundColor,_that.textPrimary,_that.updatedAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String themeName,  String primaryColor,  String primaryHover,  String accentColor,  String surfaceColor,  String backgroundColor,  String textPrimary,  DateTime? updatedAt)?  $default,) {final _that = this;
switch (_that) {
case _ThemeConfig() when $default != null:
return $default(_that.themeName,_that.primaryColor,_that.primaryHover,_that.accentColor,_that.surfaceColor,_that.backgroundColor,_that.textPrimary,_that.updatedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ThemeConfig implements ThemeConfig {
  const _ThemeConfig({required this.themeName, required this.primaryColor, required this.primaryHover, required this.accentColor, required this.surfaceColor, required this.backgroundColor, required this.textPrimary, this.updatedAt});
  factory _ThemeConfig.fromJson(Map<String, dynamic> json) => _$ThemeConfigFromJson(json);

@override final  String themeName;
@override final  String primaryColor;
@override final  String primaryHover;
@override final  String accentColor;
@override final  String surfaceColor;
@override final  String backgroundColor;
@override final  String textPrimary;
@override final  DateTime? updatedAt;

/// Create a copy of ThemeConfig
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ThemeConfigCopyWith<_ThemeConfig> get copyWith => __$ThemeConfigCopyWithImpl<_ThemeConfig>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ThemeConfigToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ThemeConfig&&(identical(other.themeName, themeName) || other.themeName == themeName)&&(identical(other.primaryColor, primaryColor) || other.primaryColor == primaryColor)&&(identical(other.primaryHover, primaryHover) || other.primaryHover == primaryHover)&&(identical(other.accentColor, accentColor) || other.accentColor == accentColor)&&(identical(other.surfaceColor, surfaceColor) || other.surfaceColor == surfaceColor)&&(identical(other.backgroundColor, backgroundColor) || other.backgroundColor == backgroundColor)&&(identical(other.textPrimary, textPrimary) || other.textPrimary == textPrimary)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,themeName,primaryColor,primaryHover,accentColor,surfaceColor,backgroundColor,textPrimary,updatedAt);
}

@override
String toString() {
    return 'ThemeConfig(themeName: $themeName, primaryColor: $primaryColor, primaryHover: $primaryHover, accentColor: $accentColor, surfaceColor: $surfaceColor, backgroundColor: $backgroundColor, textPrimary: $textPrimary, updatedAt: $updatedAt)';
}


}

/// @nodoc
abstract mixin class _$ThemeConfigCopyWith<$Res> implements $ThemeConfigCopyWith<$Res> {
  factory _$ThemeConfigCopyWith(_ThemeConfig value, $Res Function(_ThemeConfig) _then) = __$ThemeConfigCopyWithImpl;
@override @useResult
$Res call({
 String themeName, String primaryColor, String primaryHover, String accentColor, String surfaceColor, String backgroundColor, String textPrimary, DateTime? updatedAt
});




}
/// @nodoc
class __$ThemeConfigCopyWithImpl<$Res>
    implements _$ThemeConfigCopyWith<$Res> {
  __$ThemeConfigCopyWithImpl(this._self, this._then);

  final _ThemeConfig _self;
  final $Res Function(_ThemeConfig) _then;

/// Create a copy of ThemeConfig
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? themeName = null,Object? primaryColor = null,Object? primaryHover = null,Object? accentColor = null,Object? surfaceColor = null,Object? backgroundColor = null,Object? textPrimary = null,Object? updatedAt = freezed,}) {
  return _then(_ThemeConfig(
themeName: null == themeName ? _self.themeName : themeName // ignore: cast_nullable_to_non_nullable
as String,primaryColor: null == primaryColor ? _self.primaryColor : primaryColor // ignore: cast_nullable_to_non_nullable
as String,primaryHover: null == primaryHover ? _self.primaryHover : primaryHover // ignore: cast_nullable_to_non_nullable
as String,accentColor: null == accentColor ? _self.accentColor : accentColor // ignore: cast_nullable_to_non_nullable
as String,surfaceColor: null == surfaceColor ? _self.surfaceColor : surfaceColor // ignore: cast_nullable_to_non_nullable
as String,backgroundColor: null == backgroundColor ? _self.backgroundColor : backgroundColor // ignore: cast_nullable_to_non_nullable
as String,textPrimary: null == textPrimary ? _self.textPrimary : textPrimary // ignore: cast_nullable_to_non_nullable
as String,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
