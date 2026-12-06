import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase_client.dart';
import 'admin_item.dart';
import 'admin_category.dart';
import 'item_draft.dart';
import 'item_image_model.dart';
import 'restock_settings.dart';
import 'stock_movement.dart';
import 'variant_draft.dart';

typedef AdminItemRows = Future<List<Map<String, dynamic>>> Function();

/// Saving failed. [message] is safe to show.
class ItemSaveException implements Exception {
  const ItemSaveException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Admin-side catalog access: every item, published or not, with raw stock,
/// plus create and update. Only works for a signed-in admin (row-level
/// security blocks everyone else).
class AdminInventoryRepository {
  AdminInventoryRepository(
    this.fetch, {
    this.fetchOne,
    this.fetchCategories,
    this.save,
    this.fetchVariants,
    this.applyVariants,
    this.fetchImages,
    this.insertImage,
    this.deleteImageRow,
    this.upsertImages,
    this.fetchCategoryRows,
    this.saveCategoryRow,
    this.deleteCategoryRow,
    this.callRestock,
    this.fetchMovements,
    this.fetchRestockSettings,
    this.upsertRestockSettings,
    this.deleteRestockSettings,
  });

  final AdminItemRows fetch;
  final Future<Map<String, dynamic>?> Function(String id)? fetchOne;
  final Future<List<Map<String, dynamic>>> Function()? fetchCategories;
  final Future<String> Function(Map<String, dynamic> row, String? id)? save;
  final Future<List<Map<String, dynamic>>> Function(String itemId)?
  fetchVariants;

  /// Applies a variants change: delete [removedIds], update [existing] rows,
  /// insert [added] rows.
  final Future<void> Function({
    required List<String> removedIds,
    required List<Map<String, dynamic>> existing,
    required List<Map<String, dynamic>> added,
  })?
  applyVariants;

  /// All items, newest first.
  Future<List<AdminItem>> items() async =>
      (await fetch()).map(AdminItem.fromJson).toList();

  /// One item for editing, or null if it does not exist.
  Future<ItemDraft?> item(String id) async {
    final row = await fetchOne!(id);
    return row == null ? null : ItemDraft.fromRow(row);
  }

  Future<List<CategoryOption>> categories() async =>
      (await fetchCategories!()).map(CategoryOption.fromJson).toList();

  /// Variants of an item in their saved order.
  Future<List<VariantDraft>> variants(String itemId) async =>
      (await fetchVariants!(itemId)).map(VariantDraft.fromRow).toList();

  /// Saves the whole variants list for [itemId]: [variants] in the order given
  /// (position becomes the sort order) and [removedIds] deleted.
  Future<void> saveVariants(
    String itemId,
    List<VariantDraft> variants, {
    List<String> removedIds = const [],
  }) async {
    final labelClash = firstDuplicateLabel(variants.map((v) => v.label));
    if (labelClash != null) {
      throw ItemSaveException(
        'Two variants are called "$labelClash". Give each a different label.',
      );
    }
    final existing = <Map<String, dynamic>>[];
    final added = <Map<String, dynamic>>[];
    for (var i = 0; i < variants.length; i++) {
      final row = variants[i].toRow(itemId, i);
      (variants[i].isNew ? added : existing).add(row);
    }
    try {
      await applyVariants!(
        removedIds: removedIds,
        existing: existing,
        added: added,
      );
    } catch (_) {
      throw const ItemSaveException(
        'Could not save variants. Check your connection and try again.',
      );
    }
  }

  final Future<List<Map<String, dynamic>>> Function(String itemId)? fetchImages;
  final Future<void> Function(Map<String, dynamic> row)? insertImage;
  final Future<void> Function(String id)? deleteImageRow;
  final Future<void> Function(List<Map<String, dynamic>> rows)? upsertImages;

  final Future<List<Map<String, dynamic>>> Function()? fetchCategoryRows;
  final Future<void> Function(Map<String, dynamic> row, String? id)?
  saveCategoryRow;
  final Future<void> Function(String id)? deleteCategoryRow;

  /// Categories with item counts, in menu order.
  Future<List<AdminCategory>> categoryList() async =>
      (await fetchCategoryRows!()).map(AdminCategory.fromJson).toList();

  /// Creates ([id] null) or updates a category.
  Future<void> saveCategory(CategoryDraft draft, {String? id}) async {
    try {
      await saveCategoryRow!(draft.toRow(), id);
    } catch (e) {
      final text = e.toString();
      if (text.contains('23505') || text.contains('duplicate key')) {
        throw const ItemSaveException(
          'Another category already uses that URL name. Change it and save again.',
        );
      }
      throw const ItemSaveException(
        'Could not save the category. Please try again.',
      );
    }
  }

  /// Deletes a category. Its items are kept and become uncategorized.
  Future<void> deleteCategory(String id) async {
    try {
      await deleteCategoryRow!(id);
    } catch (_) {
      throw const ItemSaveException(
        'Could not delete the category. Please try again.',
      );
    }
  }

  final Future<List<Map<String, dynamic>>> Function(String itemId, int limit)?
  fetchMovements;

  final Future<Map<String, dynamic>?> Function(String itemId)?
  fetchRestockSettings;
  final Future<void> Function(Map<String, dynamic> row)? upsertRestockSettings;
  final Future<void> Function(String itemId)? deleteRestockSettings;

  /// Lead time and safety buffer of an item (the defaults if none were saved).
  Future<RestockSettings> restockSettings(String itemId) async =>
      RestockSettings.fromRow(await fetchRestockSettings!(itemId));

  /// Saves custom values for [itemId].
  Future<void> saveRestockSettings(
    String itemId, {
    required int leadTimeDays,
    required int safetyBuffer,
  }) async {
    final problem =
        validateLeadTime('$leadTimeDays') ??
        validateSafetyBuffer('$safetyBuffer');
    if (problem != null) throw ItemSaveException(problem);
    try {
      await upsertRestockSettings!({
        'item_id': itemId,
        'lead_time_days': leadTimeDays,
        'safety_buffer': safetyBuffer,
      });
    } catch (_) {
      throw const ItemSaveException(
        'Could not save. Check your connection and try again.',
      );
    }
  }

  /// Goes back to the defaults by removing the item's own settings.
  Future<void> resetRestockSettings(String itemId) async {
    try {
      await deleteRestockSettings!(itemId);
    } catch (_) {
      throw const ItemSaveException(
        'Could not reset. Check your connection and try again.',
      );
    }
  }

  /// Newest-first stock history of an item and its variants.
  Future<List<StockMovement>> movements(
    String itemId, {
    int limit = 100,
  }) async => (await fetchMovements!(
    itemId,
    limit,
  )).map(StockMovement.fromJson).toList();

  /// Calls the `restock_item` database function.
  final Future<void> Function({
    required String itemId,
    String? variantId,
    required int qty,
  })?
  callRestock;

  /// Adds [qty] units to an item, or to one of its variants when [variantId]
  /// is given. The database adds the stock and writes the history entry in
  /// one step.
  Future<void> restock(
    String itemId, {
    String? variantId,
    required int qty,
  }) async {
    final problem = validateRestockQty('$qty');
    if (problem != null) throw ItemSaveException(problem);
    try {
      await callRestock!(itemId: itemId, variantId: variantId, qty: qty);
    } catch (e) {
      final text = e.toString();
      if (text.contains('Not authorized')) {
        throw const ItemSaveException('You do not have permission to restock.');
      }
      if (text.contains('not found')) {
        throw const ItemSaveException(
          'That item or variant no longer exists. Reload and try again.',
        );
      }
      throw const ItemSaveException(
        'Could not restock. Check your connection and try again.',
      );
    }
  }

  /// Photos of an item, in display order.
  Future<List<AdminImage>> images(String itemId) async =>
      (await fetchImages!(itemId)).map(AdminImage.fromRow).toList();

  /// Adds the photo at [path] to the end of [current]. The first photo of an
  /// item becomes its primary photo.
  Future<void> addImage(
    String itemId,
    String path,
    List<AdminImage> current,
  ) async {
    try {
      await insertImage!({
        'item_id': itemId,
        'path': path,
        'sort_order': current.length,
        'is_primary': current.isEmpty,
      });
    } catch (_) {
      throw const ItemSaveException(
        'Could not add the photo. Please try again.',
      );
    }
  }

  /// Saves the order and primary flags of [images] (already normalized).
  Future<void> saveImageOrder(List<AdminImage> images) async {
    try {
      await upsertImages!([for (final i in images) i.toRow()]);
    } catch (_) {
      throw const ItemSaveException(
        'Could not save the photo order. Please try again.',
      );
    }
  }

  /// Deletes a photo row and renumbers [remaining] (the list without it).
  /// The file stays in storage: photos are shared by content hash, so another
  /// item may still use it.
  Future<void> removeImage(String id, List<AdminImage> remaining) async {
    try {
      await deleteImageRow!(id);
      if (remaining.isNotEmpty) {
        await upsertImages!([for (final i in remaining) i.toRow()]);
      }
    } catch (_) {
      throw const ItemSaveException(
        'Could not delete the photo. Please try again.',
      );
    }
  }

  /// Creates ([id] null) or updates an item and returns its id.
  /// Stock is only written when creating.
  Future<String> saveItem(ItemDraft draft, {String? id}) async {
    try {
      return await save!(draft.toRow(includeStock: id == null), id);
    } on ItemSaveException {
      rethrow;
    } catch (e) {
      final text = e.toString();
      if (text.contains('23505') || text.contains('duplicate key')) {
        throw const ItemSaveException(
          'Another item already uses that URL name. Change the URL name and save again.',
        );
      }
      throw const ItemSaveException(
        'Could not save. Check your connection and try again.',
      );
    }
  }
}

/// Throws when a write touched no rows (the row is gone, or row-level
/// security refused it; the database raises no error for that).
Future<void> _changed(Future<List<dynamic>> write) async {
  if ((await write).isEmpty) {
    throw StateError('no rows changed');
  }
}

final adminInventoryRepositoryProvider = Provider<AdminInventoryRepository>((
  ref,
) {
  final client = ref.watch(supabaseClientProvider);
  return AdminInventoryRepository(
    () async {
      final rows = await client
          .from('catalog_items')
          .select('*, categories(name), catalog_variants(stock_quantity)')
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(rows);
    },
    fetchOne: (id) =>
        client.from('catalog_items').select().eq('id', id).maybeSingle(),
    fetchCategories: () async {
      final rows = await client
          .from('categories')
          .select('id, name, kind')
          .order('sort_order');
      return List<Map<String, dynamic>>.from(rows);
    },
    fetchVariants: (itemId) async {
      final rows = await client
          .from('catalog_variants')
          .select()
          .eq('item_id', itemId)
          .order('sort_order');
      return List<Map<String, dynamic>>.from(rows);
    },
    applyVariants: ({required removedIds, required existing, required added}) async {
      if (removedIds.isNotEmpty) {
        await client
            .from('catalog_variants')
            .delete()
            .inFilter('id', removedIds);
      }
      // Existing rows carry no stock column, so upsert keeps their stock as is.
      if (existing.isNotEmpty) {
        await client.from('catalog_variants').upsert(existing);
      }
      if (added.isNotEmpty) await client.from('catalog_variants').insert(added);
    },
    fetchRestockSettings: (itemId) => client
        .from('restock_settings')
        .select()
        .eq('item_id', itemId)
        .maybeSingle(),
    upsertRestockSettings: (row) async {
      await client.from('restock_settings').upsert(row);
    },
    deleteRestockSettings: (itemId) async {
      await client.from('restock_settings').delete().eq('item_id', itemId);
    },
    fetchMovements: (itemId, limit) async {
      final rows = await client
          .from('stock_movements')
          .select('*, catalog_variants(label)')
          .eq('item_id', itemId)
          .order('created_at', ascending: false)
          .limit(limit);
      return List<Map<String, dynamic>>.from(rows);
    },
    callRestock: ({required itemId, variantId, required qty}) async {
      await client.rpc(
        'restock_item',
        params: {'p_item_id': itemId, 'p_variant_id': variantId, 'p_qty': qty},
      );
    },
    fetchCategoryRows: () async {
      final rows = await client
          .from('categories')
          .select('*, catalog_items(count)')
          .order('sort_order')
          .order('name');
      return List<Map<String, dynamic>>.from(rows);
    },
    saveCategoryRow: (row, id) async {
      if (id == null) {
        await client.from('categories').insert(row);
      } else {
        await _changed(
          client.from('categories').update(row).eq('id', id).select('id'),
        );
      }
    },
    deleteCategoryRow: (id) async {
      await _changed(
        client.from('categories').delete().eq('id', id).select('id'),
      );
    },
    fetchImages: (itemId) async {
      final rows = await client
          .from('item_images')
          .select()
          .eq('item_id', itemId)
          .order('sort_order');
      return List<Map<String, dynamic>>.from(rows);
    },
    insertImage: (row) async {
      await client.from('item_images').insert(row);
    },
    deleteImageRow: (id) async {
      await client.from('item_images').delete().eq('id', id);
    },
    upsertImages: (rows) async {
      await client.from('item_images').upsert(rows);
    },
    save: (row, id) async {
      if (id == null) {
        final created = await client
            .from('catalog_items')
            .insert(row)
            .select('id')
            .single();
        return created['id'] as String;
      }
      await _changed(
        client.from('catalog_items').update(row).eq('id', id).select('id'),
      );
      return id;
    },
  );
});

final adminItemsProvider = FutureProvider<List<AdminItem>>(
  (ref) => ref.watch(adminInventoryRepositoryProvider).items(),
);

final adminItemProvider = FutureProvider.family<ItemDraft?, String>(
  (ref, id) => ref.watch(adminInventoryRepositoryProvider).item(id),
);

final adminCategoriesProvider = FutureProvider<List<CategoryOption>>(
  (ref) => ref.watch(adminInventoryRepositoryProvider).categories(),
);

final adminVariantsProvider = FutureProvider.family<List<VariantDraft>, String>(
  (ref, itemId) => ref.watch(adminInventoryRepositoryProvider).variants(itemId),
);

final adminImagesProvider = FutureProvider.family<List<AdminImage>, String>(
  (ref, itemId) => ref.watch(adminInventoryRepositoryProvider).images(itemId),
);

final adminCategoryListProvider = FutureProvider<List<AdminCategory>>(
  (ref) => ref.watch(adminInventoryRepositoryProvider).categoryList(),
);

final stockMovementsProvider =
    FutureProvider.family<List<StockMovement>, String>(
      (ref, itemId) =>
          ref.watch(adminInventoryRepositoryProvider).movements(itemId),
    );

final adminRestockSettingsProvider =
    FutureProvider.family<RestockSettings, String>(
      (ref, itemId) =>
          ref.watch(adminInventoryRepositoryProvider).restockSettings(itemId),
    );
