import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart' hide State;
import 'package:go_router/go_router.dart';
import 'package:hive_ce/hive.dart';
import 'package:intl/intl.dart';

import 'package:str_mobile/core/config/app_config.dart';
import 'package:str_mobile/core/config/app_endpoints.dart';
import 'package:str_mobile/core/error/failure.dart';
import 'package:str_mobile/core/error/failure_mapper.dart';
import 'package:str_mobile/core/error/failure_messages.dart';
import 'package:str_mobile/core/format/formatters.dart';
import 'package:str_mobile/core/motion/ds_motion.dart';
import 'package:str_mobile/core/network/api_exception.dart';
import 'package:str_mobile/core/network/dio_client.dart';
import 'package:str_mobile/core/network/idempotency.dart';
import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/storage/hive_boxes.dart';
import 'package:str_mobile/core/storage/prefs.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/validation/validators.dart';
import 'package:str_mobile/core/widgets/app_scaffold.dart';
import 'package:str_mobile/features/chat/chat_feature.dart';
import 'package:str_mobile/shared/domain/pagination.dart';
import 'package:str_mobile/shared/widgets/app_badge.dart';
import 'package:str_mobile/shared/widgets/app_empty_state.dart';
import 'package:str_mobile/shared/widgets/app_error_view.dart';
import 'package:str_mobile/shared/widgets/app_input.dart';
import 'package:str_mobile/shared/widgets/app_loading_view.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';
import 'package:str_mobile/shared/widgets/phone_field.dart';

// ═══════════════════════════════════════════════════════════════════
// CART ENTITIES
// ═══════════════════════════════════════════════════════════════════

@immutable
class CartItem {
  const CartItem({
    required this.offerId,
    required this.productId,
    required this.name,
    required this.price,
    required this.qty,
    required this.unit,
    this.imageUrl,
  });

  factory CartItem.fromMap(Map<dynamic, dynamic> map) => CartItem(
        offerId: map['offerId'] as String,
        productId: map['productId'] as String,
        name: map['name'] as String,
        price: (map['price'] as num).toDouble(),
        qty: (map['qty'] as num).toInt(),
        unit: (map['unit'] as String?) ?? 'шт',
        imageUrl: map['imageUrl'] as String?,
      );

  final String offerId;
  final String productId;
  final String name;
  final double price;
  final int qty;
  final String unit;
  final String? imageUrl;

  Map<String, dynamic> toMap() => {
        'offerId': offerId,
        'productId': productId,
        'name': name,
        'price': price,
        'qty': qty,
        'unit': unit,
        if (imageUrl != null) 'imageUrl': imageUrl,
      };

  CartItem copyWith({int? qty}) => CartItem(
        offerId: offerId,
        productId: productId,
        name: name,
        price: price,
        qty: qty ?? this.qty,
        unit: unit,
        imageUrl: imageUrl,
      );
}

// ═══════════════════════════════════════════════════════════════════
// CART CONTROLLER
// ═══════════════════════════════════════════════════════════════════

@immutable
class CartState {
  const CartState({this.items = const []});
  final List<CartItem> items;

  int get count => items.fold(0, (sum, i) => sum + i.qty);
  double get total => items.fold<double>(0, (sum, i) => sum + i.price * i.qty);
}

class CartController extends StateNotifier<CartState> {
  CartController(this._box) : super(const CartState()) {
    _load();
  }

  final Box<Map<dynamic, dynamic>> _box;

  void _load() {
    final items = _box.values.map(CartItem.fromMap).toList();
    state = CartState(items: items);
  }

  Future<void> add(CartItem item) async {
    final existing = _box.get(item.offerId);
    if (existing != null) {
      final current = CartItem.fromMap(existing);
      await _box.put(
        item.offerId,
        current.copyWith(qty: current.qty + item.qty).toMap(),
      );
    } else {
      await _box.put(item.offerId, item.toMap());
    }
    _load();
  }

  Future<void> updateQty(String offerId, int qty) async {
    if (qty <= 0) {
      await _box.delete(offerId);
    } else {
      final raw = _box.get(offerId);
      if (raw != null) {
        final current = CartItem.fromMap(raw);
        await _box.put(offerId, current.copyWith(qty: qty).toMap());
      }
    }
    _load();
  }

  Future<void> remove(String offerId) async {
    await _box.delete(offerId);
    _load();
  }

  Future<void> clear() async {
    await _box.clear();
    _load();
  }
}

final cartControllerProvider = StateNotifierProvider<CartController, CartState>(
  (ref) => CartController(ref.watch(cartBoxProvider)),
);

// ═══════════════════════════════════════════════════════════════════
// ORDERS DOMAIN
// ═══════════════════════════════════════════════════════════════════

double _parseDec(Object? v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? 0;
  return 0;
}

/// Tolerant String cast for nullable JSON fields. Some endpoints
/// occasionally return a list / object where we expect a scalar
/// (e.g. backend i18n shape, leftover relation arrays). Instead of
/// crashing the whole order deserializer with
/// `'List<dynamic>' is not a subtype of type 'String?' in type cast`,
/// treat anything non-string as missing.
String? _asNullableString(Object? v) {
  if (v == null) return null;
  if (v is String) return v;
  return null;
}

@immutable
class OrderItem {
  const OrderItem({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.price,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) => OrderItem(
        productId: (json['productId'] ?? '') as String,
        productName: (json['productName'] ?? '') as String,
        quantity: (json['quantity'] as num?)?.toInt() ?? 1,
        price: _parseDec(json['price']),
      );

  final String productId;
  final String productName;
  final int quantity;
  final double price;
}

@immutable
class CustomerOrder {
  const CustomerOrder({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.total,
    required this.createdAt,
    required this.items,
    this.address,
    this.phone,
    this.comment,
  });

  factory CustomerOrder.fromJson(Map<String, dynamic> json) {
    // POST /orders may return `{ orders: [Order, Order, ...] }` when
    // the cart spans several franchises (one row per franchise).
    // The mobile UI handles a single CustomerOrder downstream (opens
    // `/orders/:id` for the first one), so unwrap to the first row.
    final ordersWrap = json['orders'];
    if (ordersWrap is List && ordersWrap.isNotEmpty) {
      final first = ordersWrap.first;
      if (first is Map<String, dynamic>) return CustomerOrder.fromJson(first);
    }

    final itemsRaw = json['items'];
    final items = itemsRaw is List
        ? itemsRaw
            .whereType<Map<String, dynamic>>()
            .map(OrderItem.fromJson)
            .toList()
        : const <OrderItem>[];

    return CustomerOrder(
      id: (json['id'] ?? '') as String,
      orderNumber: (json['orderNumber'] ?? '') as String,
      status: (json['status'] ?? 'new') as String,
      total: _parseDec(json['total']),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '') as String) ??
          DateTime.now(),
      address: _asNullableString(json['address']),
      phone: _asNullableString(json['phone']),
      comment: _asNullableString(json['comment']),
      items: items,
    );
  }

  final String id;
  final String orderNumber;
  final String status;
  final double total;
  final DateTime createdAt;
  final String? address;
  final String? phone;
  final String? comment;
  final List<OrderItem> items;
}

const Map<String, String> _orderStatusLabels = {
  'new': 'Новый',
  'confirmed': 'Подтверждён',
  'assembling': 'Сборка',
  'shipped': 'Отправлен',
  'delivered': 'Доставлен',
  'completed': 'Завершён',
  'cancelled': 'Отменён',
};

const List<String> _orderStatusFlow = [
  'new',
  'confirmed',
  'assembling',
  'shipped',
  'delivered',
  'completed',
];

AppBadgeTone _orderStatusTone(String status) {
  switch (status) {
    case 'completed':
    case 'delivered':
      return AppBadgeTone.success;
    case 'cancelled':
      return AppBadgeTone.danger;
    case 'shipped':
    case 'assembling':
      return AppBadgeTone.info;
    case 'confirmed':
      return AppBadgeTone.copper;
    default:
      return AppBadgeTone.neutral;
  }
}

// ═══════════════════════════════════════════════════════════════════
// DATA LAYER
// ═══════════════════════════════════════════════════════════════════

class OrdersRemoteDatasource {
  OrdersRemoteDatasource(this._dio);
  final Dio _dio;

  Future<CustomerOrder> createOrder({
    required List<CartItem> items,
    required String address,
    required String phone,
    required String idempotencyKey,
    String? comment,
  }) async {
    // Backend ожидает в поле `productId` именно `offer.id`, а не product.id —
    // см. order-service/.../orders.service.ts:42 «Корзина фронта хранит
    // OFFER.id (а не product.id) — так устроен текущий каталог». SQL внутри
    // `SELECT ... FROM offers WHERE id = ANY($1)` ищет именно offer.id.
    // Если отправить product.id — запрос вернёт 0 строк и сервер
    // выкинет 500 «Не удалось определить франчайзи для заказа».
    final res = await _dio.post<dynamic>(
      OrderEndpoints.create,
      data: {
        'items': items
            .map((i) => {'productId': i.offerId, 'quantity': i.qty})
            .toList(),
        'address': address,
        'phone': phone,
        if (comment != null && comment.isNotEmpty) 'comment': comment,
      },
      options: Options(headers: {'Idempotency-Key': idempotencyKey}),
    );
    return CustomerOrder.fromJson(res.data as Map<String, dynamic>);
  }

  Future<Pagination<CustomerOrder>> myOrders({
    required int page,
    required int limit,
  }) async {
    final res = await _dio.get<dynamic>(
      OrderEndpoints.myList,
      queryParameters: {'page': page, 'limit': limit},
    );
    final data = res.data;
    if (data is Map<String, dynamic>) {
      return Pagination.fromJson(
        data,
        (raw) => CustomerOrder.fromJson(raw! as Map<String, dynamic>),
      );
    }
    return Pagination(
      data: const [],
      meta: PageMeta(page: 1, limit: limit, total: 0, totalPages: 0),
    );
  }

  Future<CustomerOrder?> orderById(String id) async {
    final res = await _dio.get<dynamic>(OrderEndpoints.byId(id));
    final data = res.data;
    if (data is Map<String, dynamic>) return CustomerOrder.fromJson(data);
    return null;
  }
}

final ordersRemoteDatasourceProvider = Provider<OrdersRemoteDatasource>(
  (ref) => OrdersRemoteDatasource(ref.watch(dioProvider)),
);

class OrdersRepository {
  OrdersRepository(this._remote);
  final OrdersRemoteDatasource _remote;

  Future<Either<Failure, CustomerOrder>> createOrder({
    required List<CartItem> items,
    required String address,
    required String phone,
    required String idempotencyKey,
    String? comment,
  }) async {
    try {
      return Right(
        await _remote.createOrder(
          items: items,
          address: address,
          phone: phone,
          idempotencyKey: idempotencyKey,
          comment: comment,
        ),
      );
    } on Object catch (e) {
      return Left(mapException(e));
    }
  }
}

final ordersRepositoryProvider = Provider<OrdersRepository>(
  (ref) => OrdersRepository(ref.watch(ordersRemoteDatasourceProvider)),
);

final orderByIdProvider =
    FutureProvider.family<CustomerOrder?, String>((ref, id) {
  return ref.watch(ordersRemoteDatasourceProvider).orderById(id);
});

/// True when the error stems from a 403 backend response — used to switch
/// «Что-то пошло не так / Повторить» (which only spams the same 403) into a
/// quiet «Нет доступа» state.
bool _isForbidden(Object error) {
  if (error is ApiException) return error.httpStatus == 403;
  if (error is DioException) {
    final inner = error.error;
    if (inner is ApiException) return inner.httpStatus == 403;
    return error.response?.statusCode == 403;
  }
  return false;
}

// ═══════════════════════════════════════════════════════════════════
// CART PAGE
// ═══════════════════════════════════════════════════════════════════

class CartFeaturePage extends ConsumerWidget {
  const CartFeaturePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartControllerProvider);
    final notifier = ref.read(cartControllerProvider.notifier);

    Future<void> clearCart() async {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Очистить корзину?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Отмена'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Очистить'),
            ),
          ],
        ),
      );
      if (confirmed ?? false) await notifier.clear();
    }

    return AppScaffold(
      backgroundColor: AppColors.pageBg,
      body: cart.items.isEmpty
          ? Column(
              children: [
                const _CartTopBar(
                  title: 'Корзина',
                  subtitle: 'Пока пусто',
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.xl,
                      AppSpacing.lg,
                      AppSpacing.xl,
                    ),
                    child: Column(
                      children: [
                        const SizedBox(height: AppSpacing.md),
                        const DsMascot(
                          emotion: DsMascotEmotion.neutral,
                          size: 140,
                          onYellow: true,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'В корзине пусто',
                          textAlign: TextAlign.center,
                          style: AppTypography.headingLG.copyWith(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: AppColors.black,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Соберите заказ из материалов и инструмента — '
                          'привезём по адресу за 1–2 дня.',
                          textAlign: TextAlign.center,
                          style: AppTypography.bodySM.copyWith(
                            fontSize: 13,
                            height: 1.5,
                            color: AppColors.darkGrey,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        DsPrimaryButton(
                          label: 'Открыть каталог',
                          icon: Icons.storefront_rounded,
                          onPressed: () =>
                              context.goNamed(AppRoutes.catalogName),
                          expanded: true,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            )
          : Stack(
              children: [
                ListView(
                  padding: const EdgeInsets.only(bottom: 220),
                  children: [
                    _CartTopBar(
                      title: 'Корзина',
                      subtitle:
                          '${cart.items.length} позиц${_plural(cart.items.length)} · ${formatPrice(cart.total)}',
                      trailingIcon: Icons.delete_outline_rounded,
                      onTrailing: clearCart,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    // Items
                    for (var i = 0; i < cart.items.length; i++)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          0,
                          AppSpacing.md,
                          AppSpacing.xs + 2,
                        ),
                        child: _CartItemCard(item: cart.items[i]),
                      ),
                    const SizedBox(height: AppSpacing.sm),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                      child: _PromoCard(
                        onTap: () async {
                          final code = await showDialog<String>(
                            context: context,
                            builder: (_) => const _PromoDialog(),
                          );
                          if (code == null) return;
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                code.isEmpty
                                    ? 'Промокод удалён'
                                    : 'Промокод $code сохранён',
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                      child: _CartBreakdown(
                        total: cart.total,
                        items: cart.items,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _CartStickyCta(
                    total: cart.total,
                    itemsCount: cart.items.length,
                    onTap: () => context.pushNamed(AppRoutes.checkoutName),
                  ),
                ),
              ],
            ),
    );
  }

  String _plural(int n) {
    if (n % 10 == 1 && n % 100 != 11) return 'ия';
    if (n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 10 || n % 100 >= 20)) {
      return 'ии';
    }
    return 'ий';
  }
}

class _CartTopBar extends StatelessWidget {
  const _CartTopBar({
    required this.title,
    required this.subtitle,
    this.trailingIcon,
    this.onTrailing,
  });

  final String title;
  final String subtitle;
  final IconData? trailingIcon;
  final VoidCallback? onTrailing;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.sm,
        ),
        child: Row(
          children: [
            _CircleIconBtn(
              icon: Icons.chevron_left_rounded,
              onTap: () => dsDefaultBack(context),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.headingLG.copyWith(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: AppTypography.caption.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.darkGrey,
                    ),
                  ),
                ],
              ),
            ),
            if (trailingIcon != null)
              _CircleIconBtn(icon: trailingIcon!, onTap: onTrailing),
          ],
        ),
      ),
    );
  }
}

class _CircleIconBtn extends StatelessWidget {
  const _CircleIconBtn({required this.icon, this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: AppColors.cloud,
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.center,
        child: Icon(icon, size: 18, color: AppColors.black),
      ),
    );
  }
}

class _CartSectionCaption extends StatelessWidget {
  const _CartSectionCaption({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      child: Text(
        title.toUpperCase(),
        style: AppTypography.caption.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: AppColors.darkGrey,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

class _CartItemCard extends ConsumerStatefulWidget {
  const _CartItemCard({required this.item});
  final CartItem item;

  @override
  ConsumerState<_CartItemCard> createState() => _CartItemCardState();
}

class _CartItemCardState extends ConsumerState<_CartItemCard> {
  // Guards against overlapping writes to Hive when the user spams +/- faster
  // than the previous put() completes — otherwise two reads see the same
  // "current" qty and one of the increments is silently dropped.
  bool _mutating = false;

  Future<void> _changeQty(int delta) async {
    if (_mutating) return;
    _mutating = true;
    try {
      final target = widget.item.qty + delta;
      await ref
          .read(cartControllerProvider.notifier)
          .updateQty(widget.item.offerId, target);
    } finally {
      if (mounted) _mutating = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final notifier = ref.read(cartControllerProvider.notifier);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm + 2),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.mist),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Branded thumbnail — same backdrop the catalog uses, so users
          // see the exact tile they tapped to add.
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 76,
              height: 76,
              child: DsProductImage(
                imageUrl: item.imageUrl,
                variant: DsProductImageVariant.rail,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm + 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        item.name,
                        style: AppTypography.bodySM.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                          color: AppColors.black,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    DsPressable(
                      onTap: () => notifier.remove(item.offerId),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: const BoxDecoration(
                          color: AppColors.cloud,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.close_rounded,
                          size: 14,
                          color: AppColors.darkGrey,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${formatPrice(item.price)} / ${item.unit}',
                  style: AppTypography.caption.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkGrey,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Qty pill
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: AppColors.pageBg,
                        borderRadius: AppRadii.borderFull,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _QtyBtn(
                            icon: Icons.remove_rounded,
                            onTap: () => _changeQty(-1),
                            disabled: item.qty <= 1,
                          ),
                          SizedBox(
                            width: 30,
                            child: Text(
                              '${item.qty}',
                              textAlign: TextAlign.center,
                              style: AppTypography.bodySM.copyWith(
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          _QtyBtn(
                            icon: Icons.add_rounded,
                            onTap: () => _changeQty(1),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Text(
                      formatPrice(item.price * item.qty),
                      style: AppTypography.headingSM.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QtyBtn extends StatelessWidget {
  const _QtyBtn({
    required this.icon,
    required this.onTap,
    this.disabled = false,
  });
  final IconData icon;
  final VoidCallback onTap;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: disabled ? null : onTap,
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: disabled ? AppColors.cloud : AppColors.white,
          shape: BoxShape.circle,
          boxShadow: disabled
              ? null
              : [
                  BoxShadow(
                    color: AppColors.black.withValues(alpha: 0.06),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        alignment: Alignment.center,
        child: Icon(
          icon,
          size: 15,
          color: disabled ? AppColors.lightGrey : AppColors.black,
        ),
      ),
    );
  }
}

class _PromoCard extends StatelessWidget {
  const _PromoCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.sm,
          AppSpacing.sm + 2,
          AppSpacing.md,
          AppSpacing.sm + 2,
        ),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.yellow.withValues(alpha: 0.5),
            width: 1.2,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.yellow,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.yellow.withValues(alpha: 0.4),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.local_offer_rounded,
                size: 18,
                color: AppColors.black,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Есть промокод?',
                    style: AppTypography.bodySM.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.black,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    'Добавьте код и получите скидку',
                    style: AppTypography.caption.copyWith(
                      fontSize: 11,
                      color: AppColors.darkGrey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_rounded,
              size: 16,
              color: AppColors.black,
            ),
          ],
        ),
      ),
    );
  }
}

class _PromoDialog extends StatefulWidget {
  const _PromoDialog();

  @override
  State<_PromoDialog> createState() => _PromoDialogState();
}

class _PromoDialogState extends State<_PromoDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Промокод'),
      content: AppInput(
        controller: _ctrl,
        label: 'Код',
        hint: 'MEBEL20',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(''),
          child: const Text('Удалить'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text.trim()),
          child: const Text('Применить'),
        ),
      ],
    );
  }
}

class _CartBreakdown extends StatelessWidget {
  const _CartBreakdown({required this.total, required this.items});
  final double total;
  final List<CartItem> items;

  @override
  Widget build(BuildContext context) {
    final count = items.fold<int>(0, (s, i) => s + i.qty);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.mist),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm + 2,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: _BreakdownRow(
              label: 'Товары · $count шт',
              value: formatPrice(total),
            ),
          ),
          Container(height: 1, color: AppColors.cloud),
          const Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.sm + 2,
            ),
            child: _BreakdownRow(
              label: 'Доставка',
              value: 'Бесплатно',
              positive: true,
            ),
          ),
          // Highlighted total — yellow strip pulls the eye to the final
          // amount and reinforces brand recognition without screaming.
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm + 2,
            ),
            color: AppColors.yellow,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  'К оплате',
                  style: AppTypography.bodyMD.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.black,
                  ),
                ),
                Text(
                  formatPrice(total),
                  style: AppTypography.headingLG.copyWith(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: AppColors.black,
                    letterSpacing: -0.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
    required this.label,
    required this.value,
    this.positive = false,
  });
  final String label;
  final String value;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppTypography.bodySM.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.darkGrey,
          ),
        ),
        Text(
          value,
          style: AppTypography.bodySM.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: positive ? AppColors.success : AppColors.black,
          ),
        ),
      ],
    );
  }
}

class _CartStickyCta extends StatelessWidget {
  const _CartStickyCta({
    required this.total,
    required this.itemsCount,
    required this.onTap,
  });
  final double total;
  final int itemsCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 30,
            offset: const Offset(0, -12),
          ),
        ],
      ),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        MediaQuery.of(context).padding.bottom + AppSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Trust row — three micro-promises that defuse "should I really
          // commit?" anxiety right next to the action button. Tiny dot
          // separators keep them readable in one line on narrow screens.
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _TrustChip(
                icon: Icons.local_shipping_outlined,
                label: 'Бесплатно',
              ),
              _TrustChip(
                icon: Icons.shield_outlined,
                label: 'Гарантия',
              ),
              _TrustChip(
                icon: Icons.verified_outlined,
                label: 'Возврат 14 дн',
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'К ОПЛАТЕ',
                      style: AppTypography.caption.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppColors.darkGrey,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatPrice(total),
                      style: AppTypography.displayLG.copyWith(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        height: 1,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.cloud,
                  borderRadius: AppRadii.borderFull,
                ),
                child: Text(
                  '$itemsCount поз.',
                  style: AppTypography.caption.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.black,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          DsPrimaryButton(
            label: 'Оформить заказ',
            trailingIcon: Icons.arrow_forward_rounded,
            onPressed: onTap,
            expanded: true,
          ),
        ],
      ),
    );
  }
}

class _TrustChip extends StatelessWidget {
  const _TrustChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: AppColors.darkGrey),
        const SizedBox(width: 5),
        Text(
          label,
          style: AppTypography.caption.copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppColors.darkGrey,
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// CHECKOUT PAGE
// ═══════════════════════════════════════════════════════════════════

class CheckoutFeaturePage extends ConsumerStatefulWidget {
  const CheckoutFeaturePage({super.key});

  @override
  ConsumerState<CheckoutFeaturePage> createState() =>
      _CheckoutFeaturePageState();
}

class _CheckoutFeaturePageState extends ConsumerState<CheckoutFeaturePage> {
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _comment = TextEditingController();
  bool _submitting = false;
  String? _error;
  // Stable per-attempt idempotency key. Regenerated after success so the
  // next checkout is a brand-new order — but preserved across retries of
  // the same form so the server can dedupe duplicate posts.
  String _idempotencyKey = newIdempotencyKey();

  @override
  void dispose() {
    _address.dispose();
    _phone.dispose();
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final cart = ref.read(cartControllerProvider);
    if (cart.items.isEmpty) return;

    final addressError = validateRequired(
      _address.text,
      emptyMessage: 'Укажите адрес доставки',
      maxLength: 500,
    );
    if (addressError != null) {
      setState(() => _error = addressError);
      return;
    }
    final phoneError = validatePhone(_phone.text);
    if (phoneError != null) {
      setState(() => _error = phoneError);
      return;
    }
    final commentError = validateMaxLength(_comment.text, maxLength: 2000);
    if (commentError != null) {
      setState(() => _error = commentError);
      return;
    }
    final phone = PhoneField.normalize(_phone.text);

    setState(() {
      _submitting = true;
      _error = null;
    });

    final result = await ref.read(ordersRepositoryProvider).createOrder(
          items: cart.items,
          address: _address.text.trim(),
          phone: phone,
          idempotencyKey: _idempotencyKey,
          comment: _comment.text.trim().isEmpty ? null : _comment.text.trim(),
        );

    if (!mounted) return;
    result.fold(
      (f) => setState(() {
        _submitting = false;
        _error = failureMessage(f, fallback: 'Не удалось создать заказ');
      }),
      (order) async {
        // Корзина чистится. Если упало — не показываем ошибку юзеру:
        // заказ на бэке уже создан и отображается в /orders/me.
        try {
          await ref.read(cartControllerProvider.notifier).clear();
        } on Object {
          // ignore — best-effort
        }
        if (!mounted) return;
        _idempotencyKey = newIdempotencyKey();

        // Освежим списки заказов, чтобы новый заказ сразу был на месте.
        ref.invalidate(orderByIdProvider(order.id));

        // Не уходим в /orders/:id сразу — у бэка бывает лаг репликации,
        // и GET /orders/:id возвращает 404, что выглядит как «ошибка».
        // Ведём пользователя в его список заказов, где новый заказ —
        // первый в активных, а оттуда он перейдёт в детали.
        final landingPath = ref.read(prefsProvider).userRole == 'master'
            ? AppRoutes.masterShopPath
            : AppRoutes.ordersPath;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.black,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(16),
            duration: const Duration(seconds: 4),
            content: Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.yellow,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Заказ ${order.orderNumber} создан',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        context.go(landingPath);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartControllerProvider);
    return AppScaffold(
      backgroundColor: AppColors.pageBg,
      appBar: const DsAppBar(title: 'Оформление'),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.only(bottom: 140),
            children: [
              // Stepper
              const Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: _CheckoutStepper(currentStep: 1),
              ),
              // Address
              const _CheckoutSectionHeader(title: 'Адрес доставки'),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                ),
                child: _CheckoutInputCard(
                  icon: Icons.home_rounded,
                  title: 'Адрес',
                  child: AppInput(
                    controller: _address,
                    hint: 'Улица, дом, квартира',
                  ),
                ),
              ),
              // Time
              const _CheckoutSectionHeader(title: 'Контакт'),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                ),
                child: _CheckoutInputCard(
                  icon: Icons.phone_rounded,
                  title: 'Телефон',
                  child: PhoneField(controller: _phone),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                ),
                child: _CheckoutInputCard(
                  icon: Icons.edit_note_rounded,
                  title: 'Комментарий',
                  child: AppInput(
                    controller: _comment,
                    hint: 'Необязательно',
                  ),
                ),
              ),
              // Summary
              const _CheckoutSectionHeader(title: 'Ваш заказ'),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                ),
                child: _CheckoutSummary(
                  items: cart.items,
                  total: cart.total,
                  itemsCount: cart.count,
                ),
              ),
              // Оферта
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  0,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      margin: const EdgeInsets.only(top: 1),
                      decoration: BoxDecoration(
                        color: AppColors.yellow,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: AppColors.black, width: 1.5),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.check_rounded,
                        size: 14,
                        color: AppColors.black,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          style: AppTypography.caption.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            height: 1.45,
                          ),
                          children: [
                            const TextSpan(text: 'Согласен с '),
                            TextSpan(
                              text: 'условиями оферты',
                              style: AppTypography.caption.copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                            const TextSpan(
                              text: ' и обработкой персональных данных',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    0,
                  ),
                  child: Text(
                    _error!,
                    style:
                        AppTypography.bodySM.copyWith(color: AppColors.danger),
                  ),
                ),
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(24),
                  topRight: Radius.circular(24),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 30,
                    offset: const Offset(0, -12),
                  ),
                ],
              ),
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                MediaQuery.of(context).padding.bottom + AppSpacing.md,
              ),
              child: DsPrimaryButton(
                label: 'Оплатить ${formatPrice(cart.total)}',
                trailingIcon: Icons.arrow_forward_rounded,
                expanded: true,
                loading: _submitting,
                onPressed: _submitting ? null : _submit,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckoutStepper extends StatelessWidget {
  const _CheckoutStepper({required this.currentStep});
  final int currentStep;

  @override
  Widget build(BuildContext context) {
    const labels = ['Корзина', 'Доставка', 'Оплата', 'Готово'];
    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < labels.length; i++) ...[
              _StepperDot(index: i, current: currentStep),
              if (i != labels.length - 1)
                Expanded(
                  child: Container(
                    height: 2,
                    color: i < currentStep ? AppColors.black : AppColors.mist,
                    margin: const EdgeInsets.only(bottom: 20),
                  ),
                ),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            for (var i = 0; i < labels.length; i++) ...[
              Expanded(
                child: Text(
                  labels[i].toUpperCase(),
                  textAlign: TextAlign.center,
                  style: AppTypography.caption.copyWith(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color:
                        i <= currentStep ? AppColors.black : AppColors.darkGrey,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _StepperDot extends StatelessWidget {
  const _StepperDot({required this.index, required this.current});
  final int index;
  final int current;

  @override
  Widget build(BuildContext context) {
    final isDone = index < current;
    final isCurrent = index == current;
    final bg = isDone
        ? AppColors.black
        : isCurrent
            ? AppColors.yellow
            : AppColors.cloud;
    final fg = isDone
        ? AppColors.yellow
        : isCurrent
            ? AppColors.black
            : AppColors.darkGrey;
    return Column(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: bg,
            shape: BoxShape.circle,
            boxShadow: isCurrent
                ? [
                    BoxShadow(
                      color: AppColors.yellow.withValues(alpha: 0.35),
                      blurRadius: 0,
                      spreadRadius: 4,
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: isDone
              ? Icon(Icons.check_rounded, size: 14, color: fg)
              : Text(
                  '${index + 1}',
                  style: AppTypography.caption.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: fg,
                  ),
                ),
        ),
      ],
    );
  }
}

class _CheckoutSectionHeader extends StatelessWidget {
  const _CheckoutSectionHeader({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      child: Text(
        title.toUpperCase(),
        style: AppTypography.caption.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: AppColors.darkGrey,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

class _CheckoutInputCard extends StatelessWidget {
  const _CheckoutInputCard({
    required this.icon,
    required this.title,
    required this.child,
  });
  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.mist),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.yellow,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 20, color: AppColors.black),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.caption.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGrey,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 2),
                child,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckoutSummary extends StatelessWidget {
  const _CheckoutSummary({
    required this.items,
    required this.total,
    required this.itemsCount,
  });
  final List<CartItem> items;
  final double total;
  final int itemsCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.cloud,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          for (final item in items.take(6))
            _SummaryRow(
              label: '${item.name} × ${item.qty}',
              value: formatPrice(item.price * item.qty),
            ),
          if (items.length > 6)
            _SummaryRow(
              label: 'Ещё позиций: ${items.length - 6}',
              value: '',
            ),
          const _SummaryRow(
            label: 'Доставка',
            value: 'Бесплатно',
            positive: true,
          ),
          _SummaryRow(
            label: 'Итого · $itemsCount шт',
            value: formatPrice(total),
            total: true,
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.positive = false,
    this.total = false,
  });
  final String label;
  final String value;
  final bool positive;
  final bool total;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: total
                ? AppColors.mist
                : AppColors.black.withValues(alpha: 0.08),
            width: total ? 1 : 0.5,
          ),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodySM.copyWith(
                fontSize: total ? 14 : 13,
                fontWeight: total ? FontWeight.w800 : FontWeight.w600,
                color: total ? AppColors.black : AppColors.darkGrey,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(
            value,
            style: total
                ? AppTypography.headingLG.copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  )
                : AppTypography.caption.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: positive ? AppColors.success : AppColors.black,
                  ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// ORDERS LIST PAGE
// ═══════════════════════════════════════════════════════════════════

class OrdersFeaturePage extends ConsumerStatefulWidget {
  const OrdersFeaturePage({super.key});

  @override
  ConsumerState<OrdersFeaturePage> createState() => _OrdersFeaturePageState();
}

class _OrdersFeaturePageState extends ConsumerState<OrdersFeaturePage> {
  final List<CustomerOrder> _items = [];
  final _scrollController = ScrollController();
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
          _scrollController.position.maxScrollExtent - 200) {
        _loadMore();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadFirst());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadFirst() async {
    setState(() {
      _items.clear();
      _page = 0;
      _hasMore = true;
      _error = null;
    });
    await _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    setState(() => _loading = true);
    try {
      final config = ref.read(appConfigProvider);
      final result = await ref.read(ordersRemoteDatasourceProvider).myOrders(
            page: _page + 1,
            limit: config.defaultPageSize,
          );
      if (!mounted) return;
      setState(() {
        _items.addAll(result.data);
        _page = result.meta.page;
        _hasMore = result.meta.hasMore;
        _loading = false;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
        _hasMore = false;
      });
    }
  }

  bool _isActive(String status) =>
      status != 'completed' && status != 'delivered' && status != 'cancelled';

  @override
  Widget build(BuildContext context) {
    final active = _items.where((o) => _isActive(o.status)).toList();
    final history = _items.where((o) => !_isActive(o.status)).toList();
    final total = _items.length;

    final completed = _items.length - active.length;
    return AppScaffold(
      backgroundColor: AppColors.pageBg,
      body: Column(
        children: [
          SafeArea(
            bottom: false,
            child: _OrdersHeroBanner(
              total: total,
              active: active.length,
              completed: completed,
            ),
          ),
          Expanded(
            child: _error != null && _items.isEmpty
                ? AppErrorView(
                    message: 'Не удалось загрузить заказы',
                    onRetry: _loadFirst,
                  )
                : _items.isEmpty && _loading
                    ? const DsSkeletonList()
                    : _items.isEmpty
                        ? AppEmptyState(
                            title: 'Пока\nни одного заказа',
                            message: 'Соберите корзину в каталоге — '
                                'материалы и инструмент привезём по адресу.',
                            action: DsPrimaryButton(
                              label: 'Открыть каталог',
                              icon: Icons.storefront_rounded,
                              onPressed: () =>
                                  context.goNamed(AppRoutes.catalogName),
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: _loadFirst,
                            child: ListView(
                              controller: _scrollController,
                              padding: EdgeInsets.zero,
                              children: [
                                if (active.isNotEmpty) ...[
                                  const _OrdersSectionHeader(
                                    title: 'Сейчас в работе',
                                    withLive: true,
                                  ),
                                  for (final o in active)
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        AppSpacing.md,
                                        0,
                                        AppSpacing.md,
                                        AppSpacing.xs + 2,
                                      ),
                                      child: DsMotion.fadeUp(
                                        child: _ActiveOrderTile(
                                          order: o,
                                          onTap: () => context.push(
                                            AppRoutes.orderDetail(o.id),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                                if (history.isNotEmpty) ...[
                                  _OrdersSectionHeader(
                                    title: 'История заказов',
                                    countLabel: '${history.length} заказов',
                                  ),
                                  for (var i = 0; i < history.length; i++)
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        AppSpacing.md,
                                        0,
                                        AppSpacing.md,
                                        AppSpacing.xs + 2,
                                      ),
                                      child: DsMotion.fadeUp(
                                        delay: DsMotion.stagger(i, ms: 40),
                                        child: _HistoryOrderCard(
                                          order: history[i],
                                          onDetails: () => context.push(
                                            AppRoutes.orderDetail(
                                              history[i].id,
                                            ),
                                          ),
                                          onRepeat: () =>
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Позиции добавим в корзину',
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                                if (_hasMore)
                                  const Padding(
                                    padding: EdgeInsets.all(AppSpacing.md),
                                    child: AppLoadingView(),
                                  ),
                                const SizedBox(height: AppSpacing.xl),
                              ],
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}

/// Hero banner на странице «Мои заказы».
///
/// Чёрная плашка с жёлтым свечением, сводкой по заказам и крупным
/// маскотом справа — те же графические приёмы, что и на главной
/// (см. `SignatureMasterBannerCard`), чтобы экран оставался в одной
/// языковой системе.
class _OrdersHeroBanner extends StatelessWidget {
  const _OrdersHeroBanner({
    required this.total,
    required this.active,
    required this.completed,
  });

  final int total;
  final int active;
  final int completed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm + 2,
      ),
      child: Container(
        height: 156,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.xl),
          gradient: const LinearGradient(
            begin: Alignment(-0.9, -0.9),
            end: Alignment(0.9, 0.9),
            colors: [Color(0xFF0B0B0C), Color(0xFF1A1A1E)],
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Жёлтое свечение в правом верхнем углу — фирменный приём
            // тёмных hero-плашек.
            Positioned(
              top: -90,
              right: -70,
              child: IgnorePointer(
                child: Container(
                  width: 220,
                  height: 220,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.yellow.withValues(alpha: 0.32),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.yellow.withValues(alpha: 0.18),
                        blurRadius: 80,
                        spreadRadius: 30,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Маскот-молоток справа — лёгкий наклон, отсылающий к
            // диагонали в логотипе.
            Positioned(
              right: -8,
              bottom: -8,
              child: IgnorePointer(
                child: Image.asset(
                  BrandMascots.happy,
                  width: 130,
                  height: 130,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
            // Контент.
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _CircleIconBtn(
                        icon: Icons.chevron_left_rounded,
                        onTap: () => dsDefaultBack(context),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.yellow.withValues(alpha: 0.16),
                          borderRadius: AppRadii.borderFull,
                          border: Border.all(
                            color: AppColors.yellow.withValues(alpha: 0.30),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const DsLiveDot(
                              color: AppColors.yellow,
                              size: 6,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'МОИ ЗАКАЗЫ',
                              style: AppTypography.caption.copyWith(
                                color: AppColors.yellow,
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w800,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    total == 0
                        ? 'Закажите\nматериалы'
                        : '$total ${_pluralOrders(total)}',
                    style: AppTypography.displayLG.copyWith(
                      color: AppColors.white,
                      fontSize: 26,
                      height: 1,
                      letterSpacing: -0.5,
                      fontWeight: FontWeight.w900,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _MiniStat(
                        label: 'в работе',
                        value: active,
                        color: AppColors.warning,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      _MiniStat(
                        label: 'завершено',
                        value: completed,
                        color: AppColors.success,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _pluralOrders(int n) {
    final mod10 = n % 10;
    final mod100 = n % 100;
    if (mod10 == 1 && mod100 != 11) return 'заказ';
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 10 || mod100 >= 20)) {
      return 'заказа';
    }
    return 'заказов';
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          '$value',
          style: AppTypography.headingSM.copyWith(
            color: AppColors.white,
            fontSize: 14,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: AppTypography.caption.copyWith(
            color: AppColors.white.withValues(alpha: 0.6),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _OrdersSectionHeader extends StatelessWidget {
  const _OrdersSectionHeader({
    required this.title,
    this.countLabel,
    this.withLive = false,
  });
  final String title;
  final String? countLabel;
  final bool withLive;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md + 4,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          if (withLive) ...[
            const DsLiveDot(color: AppColors.warning, size: 6),
            const SizedBox(width: 6),
            Text(
              title.toUpperCase(),
              style: AppTypography.caption.copyWith(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: AppColors.darkGrey,
                letterSpacing: 0.8,
              ),
            ),
          ] else
            Expanded(
              child: Text(
                title,
                style: AppTypography.headingMD.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          if (countLabel != null)
            Text(
              countLabel!,
              style: AppTypography.caption.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.darkGrey,
              ),
            ),
        ],
      ),
    );
  }
}

/// Renders an active customer order: status pill, progress stepper, address
/// + total, two CTAs. Visual hierarchy follows brandbook page 25 — colored
/// pill for current stage, segmented progress beneath, primary action
/// (chat) in brand-yellow, secondary (track) in cloud.
class _ActiveOrderTile extends ConsumerWidget {
  const _ActiveOrderTile({required this.order, required this.onTap});
  final CustomerOrder order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visual = _orderStatusVisual(order.status);
    final stepIndex = _orderStatusStepIndex(order.status);
    return DsPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.mist),
          boxShadow: [
            BoxShadow(
              color: AppColors.black.withValues(alpha: 0.06),
              blurRadius: 22,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _OrderStatusPill(visual: visual),
                Text(
                  '#${order.orderNumber}',
                  style: AppTypography.mono.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGrey,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm + 2),
            Text(
              order.address == null
                  ? 'Заказ № ${order.orderNumber}'
                  : order.address!,
              style: AppTypography.headingMD.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                height: 1.2,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(
                  Icons.event_outlined,
                  size: 13,
                  color: AppColors.darkGrey,
                ),
                const SizedBox(width: 4),
                Text(
                  DateFormat('d MMM, HH:mm', 'ru').format(order.createdAt),
                  style: AppTypography.caption.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkGrey,
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 3,
                  height: 3,
                  decoration: const BoxDecoration(
                    color: AppColors.lightGrey,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${order.items.length} поз.',
                  style: AppTypography.caption.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkGrey,
                  ),
                ),
                const Spacer(),
                Text(
                  formatPrice(order.total),
                  style: AppTypography.headingSM.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _OrderProgressStepper(
              currentIndex: stepIndex,
              accent: visual.fg,
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: AppColors.cloud,
                      borderRadius: AppRadii.borderFull,
                    ),
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.place_outlined,
                          size: 14,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Отследить',
                          style: AppTypography.bodySM.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: DsPressable(
                    onTap: () => openSupportChat(context, ref),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.yellow,
                        borderRadius: AppRadii.borderFull,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.yellow.withValues(alpha: 0.45),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.chat_bubble_rounded,
                            size: 14,
                            color: AppColors.black,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Поддержка',
                            style: AppTypography.bodySM.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AppColors.black,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Status visualisation derived from `CustomerOrder.status`. Follows
/// the brandbook 5-stage palette but adapted to the e-commerce flow
/// (new/confirmed are "blue", assembling+shipped are "soon"-orange,
/// delivered+completed are "done"-green, cancelled is danger-red).
class _OrderStatusVisual {
  const _OrderStatusVisual({
    required this.label,
    required this.icon,
    required this.bg,
    required this.fg,
  });
  final String label;
  final IconData icon;
  final Color bg;
  final Color fg;
}

_OrderStatusVisual _orderStatusVisual(String status) {
  switch (status) {
    case 'new':
      return const _OrderStatusVisual(
        label: 'Новый',
        icon: Icons.fiber_new_rounded,
        bg: AppColors.statusAcceptedBg,
        fg: AppColors.statusAcceptedFg,
      );
    case 'confirmed':
      return const _OrderStatusVisual(
        label: 'Подтверждён',
        icon: Icons.check_rounded,
        bg: AppColors.statusAcceptedBg,
        fg: AppColors.statusAcceptedFg,
      );
    case 'assembling':
      return const _OrderStatusVisual(
        label: 'Сборка',
        icon: Icons.inventory_2_rounded,
        bg: AppColors.statusFoundBg,
        fg: AppColors.statusFoundFg,
      );
    case 'shipped':
      return const _OrderStatusVisual(
        label: 'В пути',
        icon: Icons.local_shipping_rounded,
        bg: AppColors.statusSoonBg,
        fg: AppColors.statusSoonFg,
      );
    case 'delivered':
      return const _OrderStatusVisual(
        label: 'Доставлен',
        icon: Icons.check_rounded,
        bg: AppColors.statusDoneBg,
        fg: AppColors.statusDoneFg,
      );
    case 'completed':
      return const _OrderStatusVisual(
        label: 'Завершён',
        icon: Icons.check_circle_rounded,
        bg: AppColors.statusDoneBg,
        fg: AppColors.statusDoneFg,
      );
    case 'cancelled':
      return const _OrderStatusVisual(
        label: 'Отменён',
        icon: Icons.close_rounded,
        bg: AppColors.statusWorkingBg,
        fg: AppColors.statusWorkingFg,
      );
    default:
      return _OrderStatusVisual(
        label: status,
        icon: Icons.info_outline_rounded,
        bg: AppColors.cloud,
        fg: AppColors.darkGrey,
      );
  }
}

int _orderStatusStepIndex(String status) {
  switch (status) {
    case 'new':
      return 0;
    case 'confirmed':
      return 1;
    case 'assembling':
      return 2;
    case 'shipped':
      return 3;
    case 'delivered':
    case 'completed':
      return 4;
    case 'cancelled':
      return -1;
    default:
      return 0;
  }
}

class _OrderStatusPill extends StatelessWidget {
  const _OrderStatusPill({required this.visual});
  final _OrderStatusVisual visual;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
      decoration: BoxDecoration(
        color: visual.bg,
        borderRadius: AppRadii.borderFull,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(color: visual.fg, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Icon(visual.icon, size: 13, color: visual.bg),
          ),
          const SizedBox(width: 7),
          Text(
            visual.label,
            style: AppTypography.bodySM.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: visual.fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// 5-segment progress strip — done segments in [accent], remaining in
/// [AppColors.cloud]. When [currentIndex] == -1 (cancelled) the whole
/// strip greys out.
class _OrderProgressStepper extends StatelessWidget {
  const _OrderProgressStepper({
    required this.currentIndex,
    required this.accent,
  });
  final int currentIndex;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < 5; i++) ...[
          Expanded(
            child: Container(
              height: 5,
              decoration: BoxDecoration(
                color: currentIndex < 0
                    ? AppColors.cloud
                    : (i <= currentIndex ? accent : AppColors.cloud),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          if (i != 4) const SizedBox(width: 4),
        ],
      ],
    );
  }
}

class _HistoryOrderCard extends StatelessWidget {
  const _HistoryOrderCard({
    required this.order,
    required this.onDetails,
    required this.onRepeat,
  });
  final CustomerOrder order;
  final VoidCallback onDetails;
  final VoidCallback onRepeat;

  @override
  Widget build(BuildContext context) {
    final visual = _orderStatusVisual(order.status);
    final firstItem =
        order.items.isNotEmpty ? order.items.first.productName : null;
    final extraCount = order.items.length > 1 ? order.items.length - 1 : 0;
    return DsPressable(
      onTap: onDetails,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.mist),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _OrderStatusPill(visual: visual),
                Text(
                  '#${order.orderNumber}',
                  style: AppTypography.mono.copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGrey,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _OrderItemsPreview(itemsCount: order.items.length),
                const SizedBox(width: AppSpacing.sm + 2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        firstItem ?? 'Заказ № ${order.orderNumber}',
                        style: AppTypography.bodySM.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                          color: AppColors.black,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        extraCount > 0
                            ? 'и ещё $extraCount ${_pluralPositions(extraCount)}'
                            : '${order.items.length} ${_pluralPositions(order.items.length)}',
                        style: AppTypography.caption.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.darkGrey,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.event_outlined,
                            size: 12,
                            color: AppColors.lightGrey,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              DateFormat('d MMM yyyy', 'ru')
                                  .format(order.createdAt),
                              style: AppTypography.caption.copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.darkGrey,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  formatPrice(order.total),
                  style: AppTypography.headingSM.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm + 2),
            Row(
              children: [
                Expanded(
                  child: DsPressable(
                    onTap: onDetails,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: AppColors.cloud,
                        borderRadius: AppRadii.borderFull,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'Детали',
                        style: AppTypography.bodySM.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: DsPressable(
                    onTap: onRepeat,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: AppColors.yellow,
                        borderRadius: AppRadii.borderFull,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.yellow.withValues(alpha: 0.4),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.refresh_rounded,
                            size: 14,
                            color: AppColors.black,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Повторить',
                            style: AppTypography.bodySM.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _pluralPositions(int n) {
    final mod10 = n % 10;
    final mod100 = n % 100;
    if (mod10 == 1 && mod100 != 11) return 'позиция';
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 10 || mod100 >= 20)) {
      return 'позиции';
    }
    return 'позиций';
  }
}

/// Quick visual signature for a customer order — a stack of 1–3 brand-blue
/// squircles with a "+N" badge when the order spans more SKUs. The order
/// items endpoint doesn't expose product images, so we fall back to a
/// branded silhouette instead of generic icons.
class _OrderItemsPreview extends StatelessWidget {
  const _OrderItemsPreview({required this.itemsCount});
  final int itemsCount;

  @override
  Widget build(BuildContext context) {
    final tiles = itemsCount.clamp(1, 3);
    final extra = itemsCount > 3 ? itemsCount - 3 : 0;
    return SizedBox(
      width: 64,
      height: 64,
      child: Stack(
        children: [
          for (var i = 0; i < tiles; i++)
            Positioned(
              left: i * 8.0,
              top: i * 6.0,
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFB7D7EE), Color(0xFFF1ECE5)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.white, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.black.withValues(alpha: 0.06),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.inventory_2_rounded,
                  size: 18,
                  color: AppColors.black.withValues(alpha: 0.4),
                ),
              ),
            ),
          if (extra > 0)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.black,
                  borderRadius: AppRadii.borderFull,
                ),
                child: Text(
                  '+$extra',
                  style: AppTypography.caption.copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: AppColors.yellow,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// ORDER DETAIL PAGE
// ═══════════════════════════════════════════════════════════════════

class OrderDetailFeaturePage extends ConsumerWidget {
  const OrderDetailFeaturePage({required this.id, super.key});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(orderByIdProvider(id));
    return AppScaffold(
      backgroundColor: AppColors.pageBg,
      appBar: const DsAppBar(title: 'Заказ'),
      body: async.when(
        loading: () => const AppLoadingView(),
        error: (e, __) => _isForbidden(e)
            ? const AppEmptyState(
                title: 'Нет доступа',
                message: 'У вас нет прав на просмотр этого заказа.',
                mascot: DsMascotEmotion.angry,
              )
            : AppErrorView(
                message: 'Не удалось загрузить заказ',
                onRetry: () => ref.invalidate(orderByIdProvider(id)),
              ),
        data: (order) {
          if (order == null) {
            return const AppEmptyState(title: 'Заказ не найден');
          }
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.mist),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '№ ${order.orderNumber}',
                          style: AppTypography.headingLG.copyWith(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        AppBadge(
                          label:
                              _orderStatusLabels[order.status] ?? order.status,
                          tone: _orderStatusTone(order.status),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      DateFormat('d MMMM, HH:mm', 'ru').format(order.createdAt),
                      style: AppTypography.caption.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.darkGrey,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _OrderStatusStepper(status: order.status),
                  ],
                ),
              ),
              const _CartSectionCaption(title: 'Позиции'),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.mist),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < order.items.length; i++) ...[
                      if (i > 0)
                        const Divider(height: 1, color: AppColors.cloud),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                order.items[i].productName,
                                style: AppTypography.bodySM.copyWith(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              '${order.items[i].quantity} × ${formatPrice(order.items[i].price)}',
                              style: AppTypography.caption.copyWith(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: AppColors.cloud,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Итого',
                      style: AppTypography.headingSM.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      formatPrice(order.total),
                      style: AppTypography.displayLG.copyWith(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              if (order.address != null ||
                  order.phone != null ||
                  (order.comment != null && order.comment!.isNotEmpty)) ...[
                const _CartSectionCaption(title: 'Доставка'),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.mist),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (order.address != null)
                        _DetailRow(label: 'Адрес', value: order.address!),
                      if (order.phone != null)
                        _DetailRow(label: 'Телефон', value: order.phone!),
                      if (order.comment != null && order.comment!.isNotEmpty)
                        _DetailRow(
                          label: 'Комментарий',
                          value: order.comment!,
                        ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: AppTypography.caption.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: AppColors.darkGrey,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppTypography.bodyMD.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderStatusStepper extends StatelessWidget {
  const _OrderStatusStepper({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    if (status == 'cancelled') {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.dangerBg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            const Icon(Icons.cancel_rounded, color: AppColors.danger),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'Заказ отменён',
              style: AppTypography.bodyMD.copyWith(
                color: AppColors.danger,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
    }
    final currentIndex = _orderStatusFlow.indexOf(status).clamp(
          0,
          _orderStatusFlow.length - 1,
        );
    return Column(
      children: [
        DsStepBar(
          totalSteps: _orderStatusFlow.length,
          currentStep: currentIndex,
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            for (var i = 0; i < _orderStatusFlow.length; i++)
              Expanded(
                child: Text(
                  _orderStatusLabels[_orderStatusFlow[i]] ??
                      _orderStatusFlow[i],
                  textAlign: TextAlign.center,
                  style: AppTypography.caption.copyWith(
                    fontSize: 9.5,
                    fontWeight:
                        i == currentIndex ? FontWeight.w900 : FontWeight.w700,
                    color: i == currentIndex
                        ? AppColors.black
                        : AppColors.darkGrey,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
