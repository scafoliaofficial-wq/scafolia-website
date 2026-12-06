// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'theme_config.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_ThemeConfig _$ThemeConfigFromJson(Map<String, dynamic> json) => _ThemeConfig(
  themeName: json['theme_name'] as String,
  primaryColor: json['primary_color'] as String,
  primaryHover: json['primary_hover'] as String,
  accentColor: json['accent_color'] as String,
  surfaceColor: json['surface_color'] as String,
  backgroundColor: json['background_color'] as String,
  textPrimary: json['text_primary'] as String,
  updatedAt: json['updated_at'] == null
      ? null
      : DateTime.parse(json['updated_at'] as String),
);

Map<String, dynamic> _$ThemeConfigToJson(_ThemeConfig instance) =>
    <String, dynamic>{
      'theme_name': instance.themeName,
      'primary_color': instance.primaryColor,
      'primary_hover': instance.primaryHover,
      'accent_color': instance.accentColor,
      'surface_color': instance.surfaceColor,
      'background_color': instance.backgroundColor,
      'text_primary': instance.textPrimary,
      'updated_at': instance.updatedAt?.toIso8601String(),
    };
