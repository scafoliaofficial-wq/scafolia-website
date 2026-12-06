import 'package:freezed_annotation/freezed_annotation.dart';

part 'catalog_models.freezed.dart';
part 'catalog_models.g.dart';

/// Livestock (fish) or dry goods (food, equipment). Same values as the
/// `kind` check constraint in the database.
enum ItemKind {
  livestock,
  @JsonValue('dry_goods')
  dryGoods,
}

/// Coarse availability from the public views. Exact quantities are never
/// sent to visitors. An unrecognized value is treated as out of stock so the
/// UI never promises stock it cannot confirm.
@JsonEnum(alwaysCreate: true)
enum StockStatus {
  @JsonValue('in_stock')
  inStock,
  @JsonValue('low_stock')
  lowStock,
  @JsonValue('out_of_stock')
  outOfStock,
}

@freezed
abstract class Category with _$Category {
  const factory Category({
    required String id,
    required String name,
    required String slug,
    required ItemKind kind,
    @Default(0) int sortOrder,
  }) = _Category;

  factory Category.fromJson(Map<String, dynamic> json) =>
      _$CategoryFromJson(json);
}

/// A row of the `catalog_public` view.
@freezed
abstract class CatalogItem with _$CatalogItem {
  const factory CatalogItem({
    required String id,
    String? categoryId,
    required String name,
    required String slug,
    String? description,
    required ItemKind kind,
    double? basePrice,
    @Default(false) bool priceOnRequest,
    String? sku,
    String? packSpec,
    @Default(<String>[]) List<String> badges,
    @JsonKey(unknownEnumValue: StockStatus.outOfStock)
    required StockStatus stockStatus,
    DateTime? createdAt,

    /// Demo product (sample name, price and stock): shown with a "Sample" label.
    @Default(false) bool isSample,
  }) = _CatalogItem;

  factory CatalogItem.fromJson(Map<String, dynamic> json) =>
      _$CatalogItemFromJson(json);
}

/// A row of the `variants_public` view.
@freezed
abstract class Variant with _$Variant {
  const factory Variant({
    required String id,
    required String itemId,
    required String label,
    String? sizeClass,
    double? price,
    @Default(false) bool priceOnRequest,
    @Default(0) int sortOrder,
    @JsonKey(unknownEnumValue: StockStatus.outOfStock)
    required StockStatus stockStatus,
  }) = _Variant;

  factory Variant.fromJson(Map<String, dynamic> json) =>
      _$VariantFromJson(json);
}

/// A row of `item_images`. [path] is relative to the `public-media` bucket.
@freezed
abstract class ItemImage with _$ItemImage {
  const factory ItemImage({
    required String id,
    required String itemId,
    required String path,
    String? alt,
    @Default(0) int sortOrder,
    @Default(false) bool isPrimary,
  }) = _ItemImage;

  factory ItemImage.fromJson(Map<String, dynamic> json) =>
      _$ItemImageFromJson(json);
}
