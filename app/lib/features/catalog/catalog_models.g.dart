// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'catalog_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Category _$CategoryFromJson(Map<String, dynamic> json) => _Category(
  id: json['id'] as String,
  name: json['name'] as String,
  slug: json['slug'] as String,
  kind: $enumDecode(_$ItemKindEnumMap, json['kind']),
  sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$CategoryToJson(_Category instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'slug': instance.slug,
  'kind': _$ItemKindEnumMap[instance.kind]!,
  'sort_order': instance.sortOrder,
};

const _$ItemKindEnumMap = {
  ItemKind.livestock: 'livestock',
  ItemKind.dryGoods: 'dry_goods',
};

_CatalogItem _$CatalogItemFromJson(Map<String, dynamic> json) => _CatalogItem(
  id: json['id'] as String,
  categoryId: json['category_id'] as String?,
  name: json['name'] as String,
  slug: json['slug'] as String,
  description: json['description'] as String?,
  kind: $enumDecode(_$ItemKindEnumMap, json['kind']),
  basePrice: (json['base_price'] as num?)?.toDouble(),
  priceOnRequest: json['price_on_request'] as bool? ?? false,
  sku: json['sku'] as String?,
  packSpec: json['pack_spec'] as String?,
  badges:
      (json['badges'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
  stockStatus: $enumDecode(
    _$StockStatusEnumMap,
    json['stock_status'],
    unknownValue: StockStatus.outOfStock,
  ),
  createdAt: json['created_at'] == null
      ? null
      : DateTime.parse(json['created_at'] as String),
  isSample: json['is_sample'] as bool? ?? false,
);

Map<String, dynamic> _$CatalogItemToJson(_CatalogItem instance) =>
    <String, dynamic>{
      'id': instance.id,
      'category_id': instance.categoryId,
      'name': instance.name,
      'slug': instance.slug,
      'description': instance.description,
      'kind': _$ItemKindEnumMap[instance.kind]!,
      'base_price': instance.basePrice,
      'price_on_request': instance.priceOnRequest,
      'sku': instance.sku,
      'pack_spec': instance.packSpec,
      'badges': instance.badges,
      'stock_status': _$StockStatusEnumMap[instance.stockStatus]!,
      'created_at': instance.createdAt?.toIso8601String(),
      'is_sample': instance.isSample,
    };

const _$StockStatusEnumMap = {
  StockStatus.inStock: 'in_stock',
  StockStatus.lowStock: 'low_stock',
  StockStatus.outOfStock: 'out_of_stock',
};

_Variant _$VariantFromJson(Map<String, dynamic> json) => _Variant(
  id: json['id'] as String,
  itemId: json['item_id'] as String,
  label: json['label'] as String,
  sizeClass: json['size_class'] as String?,
  price: (json['price'] as num?)?.toDouble(),
  priceOnRequest: json['price_on_request'] as bool? ?? false,
  sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
  stockStatus: $enumDecode(
    _$StockStatusEnumMap,
    json['stock_status'],
    unknownValue: StockStatus.outOfStock,
  ),
);

Map<String, dynamic> _$VariantToJson(_Variant instance) => <String, dynamic>{
  'id': instance.id,
  'item_id': instance.itemId,
  'label': instance.label,
  'size_class': instance.sizeClass,
  'price': instance.price,
  'price_on_request': instance.priceOnRequest,
  'sort_order': instance.sortOrder,
  'stock_status': _$StockStatusEnumMap[instance.stockStatus]!,
};

_ItemImage _$ItemImageFromJson(Map<String, dynamic> json) => _ItemImage(
  id: json['id'] as String,
  itemId: json['item_id'] as String,
  path: json['path'] as String,
  alt: json['alt'] as String?,
  sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
  isPrimary: json['is_primary'] as bool? ?? false,
);

Map<String, dynamic> _$ItemImageToJson(_ItemImage instance) =>
    <String, dynamic>{
      'id': instance.id,
      'item_id': instance.itemId,
      'path': instance.path,
      'alt': instance.alt,
      'sort_order': instance.sortOrder,
      'is_primary': instance.isPrimary,
    };
