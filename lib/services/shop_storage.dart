import '../models/shop_item.dart';
import 'package:flutter/foundation.dart';
import 'supabase_config.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'wallet_service.dart';

class ShopPurchase {
  final String? placementId;
  final String itemId;
  final int price;
  final DateTime purchasedAt;
  final double x, y, rotation, scale;
  final bool isPlaced;
  const ShopPurchase({
    this.placementId,
    required this.itemId,
    required this.price,
    required this.purchasedAt,
    this.x = .5,
    this.y = .5,
    this.rotation = 0,
    this.scale = 1,
    this.isPlaced = true,
  });
}

class DreamWorldHistoryEntry {
  final String itemId;
  final double x, y, rotation, scale;
  final String action;
  final DateTime recordedAt;
  const DreamWorldHistoryEntry({required this.itemId, required this.x, required this.y, required this.rotation, required this.scale, required this.action, required this.recordedAt});
}

class ShopStorage {
  Future<List<ShopItem>> loadCatalog() async {
    final rows = await supabase
        .from('shop_items')
        .select('id, name, category, description, price, repeatable')
        .order('created_at');
    final loaded = rows.map((row) {
      final matches = shopCatalog.where((item) => item.id == row['id']);
      final visual = matches.isEmpty ? null : matches.first;
      return ShopItem(
        id: row['id'] as String,
        name: row['name'] as String,
        category: row['category'] as String,
        price: (row['price'] as num).toInt(),
        description:
            (row['description'] as String?) ?? visual?.description ?? '',
        icon: visual?.icon ?? '✨',
        repeatable: row['repeatable'] as bool? ?? false,
      );
    }).toList();
    shopCatalog = loaded;
    return loaded;
  }

  Future<List<ShopPurchase>> loadPurchases() async {
    final user = currentSupabaseUser;
    if (user == null) return [];
    final ownedRows = await supabase
        .from('user_items')
        .select('item_id, price_paid, purchased_at')
        .eq('user_id', user.id)
        .order('purchased_at', ascending: false);
    // Shop ownership is user_items only. Dream World placement is loaded separately.
    final purchases = ownedRows
        .map(
          (row) => ShopPurchase(
            itemId: row['item_id'] as String,
            price: row['price_paid'] as int,
            purchasedAt: DateTime.parse(
              row['purchased_at'] as String,
            ).toLocal(),
            isPlaced: true,
          ),
        )
        .toList();
    return purchases;
  }

  Future<int> loadBalance() => WalletService().loadBalance();

  /// Seeds history once from the user's current Dream World arrangement.
  /// This never changes the current-state table.
  Future<void> ensureDreamWorldHistoryBaseline() async {
    final user = currentSupabaseUser;
    if (user == null) return;
    final existing = await supabase.from('dream_world_item_history')
        .select('id').eq('user_id', user.id).eq('action', 'baseline').limit(1);
    if ((existing as List).isNotEmpty) return;

    final current = await supabase.from('dream_world_items').select(
      'id, item_id, position_x, position_y, rotation, scale',
    ).eq('user_id', user.id);
    if ((current as List).isEmpty) return;
    await supabase.from('dream_world_item_history').insert([
      for (final row in current)
        {
          'user_id': user.id,
          'dream_world_item_id': _uuidOrNull(row['id']?.toString()),
          'item_id': row['item_id'],
          'position_x': row['position_x'],
          'position_y': row['position_y'],
          'rotation': row['rotation'],
          'scale': row['scale'],
          'action': 'baseline',
        },
    ]);
    print('DREAM_WORLD_HISTORY_BASELINE_CREATED user=${user.id} count=${current.length}');
  }

  Future<List<ShopPurchase>> loadDreamWorldPurchases() async {
    final user = currentSupabaseUser;
    if (user == null) return [];
    debugPrint('[DREAM_DEBUG] current user id=${user.id}');
    final owned = await loadPurchases();
    print('DREAM_WORLD_QUERY_USER_ID=${user.id}');
    List<dynamic> rows;
    try {
      rows = await supabase.from('dream_world_items').select(
        'id, item_id, position_x, position_y, rotation, scale, created_at, is_placed',
      ).eq('user_id', user.id);
      print('DREAM_WORLD_ITEM_COUNT=${rows.length}');
    } on PostgrestException catch (e) {
      print('DREAM_WORLD_QUERY_FAILED user=${user.id} code=${e.code} message=${e.message}');
      rethrow;
    }
    final ownedById = {for (final p in owned) p.itemId: p};
    return rows.map((row) {
      final fallback = ownedById[row['item_id'] as String];
      return ShopPurchase(
        placementId: row['id']?.toString(), itemId: row['item_id'] as String,
        price: fallback?.price ?? 0,
        purchasedAt: row['created_at'] == null
            ? fallback?.purchasedAt ?? DateTime.now()
            : DateTime.parse(row['created_at'] as String).toLocal(),
        x: (row['position_x'] as num?)?.toDouble() ?? .5,
        y: (row['position_y'] as num?)?.toDouble() ?? .5,
        rotation: (row['rotation'] as num?)?.toDouble() ?? 0,
        scale: (row['scale'] as num?)?.toDouble() ?? 1,
        isPlaced: row['is_placed'] as bool? ?? true,
      );
    }).toList();
  }

  Future<int> purchase(String itemId) async {
    final user = currentSupabaseUser;
    if (user == null)
      throw StateError('Authentication required to purchase an item.');
    try {
      final result = await supabase.rpc(
        'purchase_shop_item',
        params: {'p_item_id': itemId},
      );
      final balance = ((result as Map)['new_balance'] as num).toInt();
      print(
        '[shop] purchase succeeded user=${user.id} item=$itemId persisted_balance=$balance',
      );
      return balance;
    } on PostgrestException catch (e) {
      print(
        '[shop] purchase failed user=${user.id} item=$itemId operation=purchase_shop_item message=${e.message} code=${e.code}',
      );
      rethrow;
    } catch (e) {
      rethrow;
    }
  }

  Future<void> savePlacement(ShopPurchase purchase) async {
    final user = currentSupabaseUser;
    if (user == null) throw StateError('Authentication required.');
    final values = {
          'user_id': user.id,
          'item_id': purchase.itemId,
          'position_x': purchase.x.clamp(.08, .92),
          'position_y': purchase.y.clamp(.08, .92),
          'rotation': purchase.rotation,
          'scale': purchase.scale.clamp(.7, 1.8),
          'is_placed': purchase.isPlaced,
        };
    try {
      if (purchase.placementId != null) {
        await supabase.from('dream_world_items').update(values)
            .eq('id', purchase.placementId!).eq('user_id', user.id);
      } else {
        await supabase.from('dream_world_items').upsert(values);
      }
      await _recordHistory(purchase, purchase.placementId == null ? 'added' : 'moved');
    } catch (error) {
      print('DREAM_WORLD_PLACEMENT_SAVE_FAILED item=${purchase.itemId} id=${purchase.placementId} error=$error');
      rethrow;
    }
  }

  Future<void> savePlacementPosition(ShopPurchase purchase) async {
    final user = currentSupabaseUser;
    if (user == null) throw StateError('Authentication required.');
    final values = {
      'position_x': purchase.x.clamp(.08, .92),
      'position_y': purchase.y.clamp(.08, .92),
    };
    final query = supabase.from('dream_world_items').update(values)
        .eq('user_id', user.id);
    final rows = await (purchase.placementId != null
        ? query.eq('id', purchase.placementId!).select('id')
        : query.eq('item_id', purchase.itemId).select('id'));
    if ((rows as List).isEmpty) {
      throw StateError('Dream World item row was not found.');
    }
  }

  Future<void> _recordHistory(ShopPurchase purchase, String action) async {
    try {
      await supabase.from('dream_world_item_history').insert({
        'user_id': currentSupabaseUser!.id,
        // Some deployed Dream World records use numeric identifiers. Keep
        // those in item_id; only populate the UUID foreign-reference field
        // when the value is actually a UUID.
        'dream_world_item_id': _uuidOrNull(purchase.placementId),
        'item_id': purchase.itemId,
        'position_x': purchase.x,
        'position_y': purchase.y,
        'rotation': purchase.rotation,
        'scale': purchase.scale,
        'action': action,
      });
    } catch (error) {
      print('DREAM_WORLD_HISTORY_WRITE_FAILED item=${purchase.itemId} action=$action error=$error');
    }
  }

  String? _uuidOrNull(String? value) {
    if (value == null) return null;
    final uuid = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
    );
    return uuid.hasMatch(value) ? value : null;
  }

  Future<void> removeFromWorld(ShopPurchase purchase) async {
    final user = currentSupabaseUser;
    if (user == null) throw StateError('Authentication required.');
    final rows = await supabase.from('dream_world_items').select(
      'id, item_id, position_x, position_y, rotation, scale',
    ).eq('user_id', user.id).eq('id', purchase.placementId!);
    if (rows.isNotEmpty) {
      final row = rows.first;
      await supabase.from('dream_world_item_history').insert({
        'user_id': user.id,
        'dream_world_item_id': _uuidOrNull(row['id']?.toString()),
        'item_id': purchase.itemId,
        'position_x': row['position_x'],
        'position_y': row['position_y'],
        'rotation': row['rotation'],
        'scale': row['scale'],
        'action': 'removed',
      }).catchError((error) {
        print('DREAM_WORLD_HISTORY_WRITE_FAILED item=${purchase.itemId} action=removed error=$error');
      });
    }
    await supabase.from('dream_world_items').delete()
        .eq('user_id', user.id).eq('id', purchase.placementId!);
  }

  Future<({int refund, int newBalance})> deleteDreamWorldItem(
    ShopPurchase purchase,
  ) async {
    final user = currentSupabaseUser;
    if (user == null) throw StateError('Authentication required.');
    if (purchase.placementId == null) {
      throw StateError('Dream World item instance was not found.');
    }
    final result = await supabase.rpc(
      'delete_dream_world_item',
      params: {'p_dream_world_item_id': purchase.placementId},
    );
    final values = result as Map;
    return (
      refund: (values['refund'] as num).toInt(),
      newBalance: (values['new_balance'] as num).toInt(),
    );
  }
}
