// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cart_item.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_CartItem _$CartItemFromJson(Map<String, dynamic> json) => _CartItem(
  itemId: json['item_id'] as String,
  variantId: json['variant_id'] as String?,
  slug: json['slug'] as String,
  name: json['name'] as String,
  variantLabel: json['variant_label'] as String?,
  unitPrice: (json['unit_price'] as num?)?.toDouble(),
  imagePath: json['image_path'] as String?,
  quantity: (json['quantity'] as num?)?.toInt() ?? 1,
);

Map<String, dynamic> _$CartItemToJson(_CartItem instance) => <String, dynamic>{
  'item_id': instance.itemId,
  'variant_id': instance.variantId,
  'slug': instance.slug,
  'name': instance.name,
  'variant_label': instance.variantLabel,
  'unit_price': instance.unitPrice,
  'image_path': instance.imagePath,
  'quantity': instance.quantity,
};
