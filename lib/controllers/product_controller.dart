import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../core/constants/api_constants.dart';
import '../services/api/catalog_api_service.dart';

/// Lightweight document adapter compatible with existing UI widgets that expect .id and .data()
class ProductDoc {
  final String id;
  final Map<String, dynamic> _data;
  late final String searchText;

  ProductDoc({required this.id, required Map<String, dynamic> data})
      : _data = Map<String, dynamic>.from(data) {
    _data['id'] = id;

    final List<String> resolvedImages = [];
    if (_data['images'] is List) {
      for (final item in (_data['images'] as List)) {
        final resolved = ApiConstants.resolveMediaUrl(item?.toString() ?? '');
        if (resolved.isNotEmpty && !resolvedImages.contains(resolved)) {
          resolvedImages.add(resolved);
        }
      }
    }

    final rawPrimary = (_data['imageUrl'] ?? _data['image_url'] ?? '').toString();
    final resolvedPrimary = rawPrimary.isNotEmpty
        ? ApiConstants.resolveMediaUrl(rawPrimary)
        : (resolvedImages.isNotEmpty ? resolvedImages.first : '');

    if (resolvedPrimary.isNotEmpty && !resolvedImages.contains(resolvedPrimary)) {
      resolvedImages.insert(0, resolvedPrimary);
    }

    _data['imageUrl'] = resolvedPrimary;
    _data['image_url'] = resolvedPrimary;
    _data['images'] = resolvedImages;
    _data['supplierName'] =
        _data['supplierName'] ?? _data['supplier_name'] ?? 'Local Farmer';
    _data['supplierCountry'] =
        _data['supplierCountry'] ?? _data['supplier_country'] ?? 'India';
    _data['location'] = _data['location'] ??
        _data['supplierCountry'] ??
        _data['supplier_country'] ??
        'India';
    _data['minOrder'] = _data['minOrder'] ?? _data['min_order'] ?? 1;
    _data['bulkPrices'] = _data['bulkPrices'] ?? _data['bulk_prices'] ?? [];
    _data['isVerified'] = _data['isVerified'] ?? _data['is_verified'] ?? false;
    _data['hasTradeAssurance'] =
        _data['hasTradeAssurance'] ?? _data['has_trade_assurance'] ?? true;
    _data['reviewCount'] = _data['reviewCount'] ?? _data['review_count'] ?? 0;

    searchText = [
      _data['name'],
      _data['description'],
      _data['category'],
      _data['supplierName'],
    ].where((e) => e != null).join(' ').toLowerCase();
  }

  Map<String, dynamic> data() => _data;
  dynamic operator [](String key) => _data[key];
}

class _CategoryFeedCache {
  final List<ProductDoc> fresh;
  final List<ProductDoc> latest;
  final int pageFresh;
  final int pageLatest;
  final bool hasMoreFresh;
  final bool hasMoreLatest;
  final DateTime fetchedAt;

  _CategoryFeedCache({
    required this.fresh,
    required this.latest,
    required this.pageFresh,
    required this.pageLatest,
    required this.hasMoreFresh,
    required this.hasMoreLatest,
    required this.fetchedAt,
  });

  bool get isValid =>
      DateTime.now().difference(fetchedAt) < const Duration(minutes: 2);
}

class ProductController extends GetxController {
  static ProductController get to => Get.find();

  final CatalogApiService _catalogApi = CatalogApiService();

  // Observable state for UI
  final RxList<ProductDoc> freshProducts = <ProductDoc>[].obs;
  final RxList<ProductDoc> latestProducts = <ProductDoc>[].obs;
  final RxBool isLoadingFresh = true.obs;
  final RxBool isLoadingLatest = true.obs;
  final RxBool isFetchingMoreFresh = false.obs;
  final RxBool isFetchingMoreLatest = false.obs;
  final RxBool hasMoreFresh = true.obs;
  final RxBool hasMoreLatest = true.obs;
  final RxString selectedCategory = ''.obs;

  int _pageFresh = 1;
  int _pageLatest = 1;
  final int _pageSize = 10;

  // Independent per-feed in-flight futures so fresh and latest load in parallel
  Future<void>? _freshFetchInFlight;
  Future<void>? _latestFetchInFlight;
  int _fetchEpoch = 0;
  bool _initialLoadTriggered = false;
  final Map<String, _CategoryFeedCache> _cache = {};

  static bool isAddedWithin48Hours(Map<String, dynamic> data) {
    final raw = data['created_at'] ?? data['createdAt'];
    if (raw == null) return false;

    DateTime? createdAt;
    if (raw is DateTime) {
      createdAt = raw;
    } else if (raw is String) {
      createdAt = DateTime.tryParse(raw);
    } else if (raw is int) {
      createdAt = DateTime.fromMillisecondsSinceEpoch(raw);
    }

    if (createdAt == null) return false;
    final cutoff = DateTime.now().toUtc().subtract(const Duration(hours: 48));
    return !createdAt.toUtc().isBefore(cutoff);
  }

  @override
  void onInit() {
    super.onInit();
    ensureInitialLoaded();
  }

  /// Triggers the initial parallel fetch once; safe to call from multiple widgets.
  Future<void> ensureInitialLoaded({bool forceRefresh = false}) {
    if (_initialLoadTriggered && !forceRefresh) {
      return Future.wait([
        if (_freshFetchInFlight != null) _freshFetchInFlight!,
        if (_latestFetchInFlight != null) _latestFetchInFlight!,
      ]);
    }
    _initialLoadTriggered = true;
    return Future.wait([
      fetchBatch(isFresh: true, forceRefresh: forceRefresh),
      fetchBatch(isFresh: false, forceRefresh: forceRefresh),
    ]);
  }

  /// Independent parallel batch fetch for fresh / latest product feeds
  Future<void> fetchBatch({
    required bool isFresh,
    bool isMore = false,
    String? category,
    bool forceRefresh = false,
  }) async {
    if (category != null) {
      selectedCategory.value = category;
    }
    final activeCategory = selectedCategory.value.trim();
    final cacheKey = activeCategory.toLowerCase();

    if (!isMore && !forceRefresh) {
      final cached = _cache[cacheKey];
      if (cached != null && cached.isValid) {
        if (isFresh) {
          freshProducts.assignAll(cached.fresh);
          _pageFresh = cached.pageFresh;
          hasMoreFresh.value = cached.hasMoreFresh;
          isLoadingFresh.value = false;
        } else {
          latestProducts.assignAll(cached.latest);
          _pageLatest = cached.pageLatest;
          hasMoreLatest.value = cached.hasMoreLatest;
          isLoadingLatest.value = false;
        }
        return;
      }
    }

    final existingInFlight = isFresh ? _freshFetchInFlight : _latestFetchInFlight;
    if (existingInFlight != null) {
      if (isMore || !forceRefresh) {
        await existingInFlight;
        return;
      }
    }

    final epoch = _fetchEpoch;
    final future = _performFetch(
      isFresh: isFresh,
      isMore: isMore,
      activeCategory: activeCategory,
      epoch: epoch,
    );

    if (isFresh) {
      _freshFetchInFlight = future;
    } else {
      _latestFetchInFlight = future;
    }

    try {
      await future;
    } finally {
      if (isFresh && identical(_freshFetchInFlight, future)) {
        _freshFetchInFlight = null;
      } else if (!isFresh && identical(_latestFetchInFlight, future)) {
        _latestFetchInFlight = null;
      }
    }
  }

  Future<void> _performFetch({
    required bool isFresh,
    required bool isMore,
    required String activeCategory,
    required int epoch,
  }) async {
    final cat = activeCategory.isEmpty ? null : activeCategory;

    if (isFresh) {
      if (isMore) {
        if (!hasMoreFresh.value || isFetchingMoreFresh.value) return;
        isFetchingMoreFresh.value = true;
      } else {
        if (freshProducts.isEmpty) {
          isLoadingFresh.value = true;
        }
        _pageFresh = 1;
        hasMoreFresh.value = true;
      }
    } else {
      if (isMore) {
        if (!hasMoreLatest.value || isFetchingMoreLatest.value) return;
        isFetchingMoreLatest.value = true;
      } else {
        if (latestProducts.isEmpty) {
          isLoadingLatest.value = true;
        }
        _pageLatest = 1;
        hasMoreLatest.value = true;
      }
    }

    try {
      final targetPage =
          isFresh ? (isMore ? _pageFresh + 1 : 1) : (isMore ? _pageLatest + 1 : 1);
      final sortBy = isFresh ? 'latest' : 'rating_desc';

      final res = await _catalogApi.getProducts(
        page: targetPage,
        limit: _pageSize,
        category: cat,
        sortBy: sortBy,
        parseModels: false,
      );

      // Discard stale responses if the user switched category while in flight
      if (epoch != _fetchEpoch) return;

      final rawList = (res['raw'] as List?) ?? [];
      final docs = rawList.map((item) {
        final map = Map<String, dynamic>.from(item as Map);
        final id = map['id']?.toString() ?? '';
        return ProductDoc(id: id, data: map);
      }).toList();

      if (isFresh) {
        final recentDocs =
            docs.where((doc) => isAddedWithin48Hours(doc.data())).toList();
        if (isMore) {
          if (recentDocs.isNotEmpty) {
            _pageFresh++;
            freshProducts.addAll(recentDocs);
          }
        } else {
          freshProducts.assignAll(recentDocs);
        }
        if (recentDocs.length < docs.length || docs.length < _pageSize) {
          hasMoreFresh.value = false;
        }
      } else {
        if (isMore) {
          if (docs.isNotEmpty) {
            _pageLatest++;
            latestProducts.addAll(docs);
          }
        } else {
          latestProducts.assignAll(docs);
        }
        if (docs.length < _pageSize) hasMoreLatest.value = false;
      }

      final cacheKey = activeCategory.toLowerCase();
      _cache[cacheKey] = _CategoryFeedCache(
        fresh: List<ProductDoc>.from(freshProducts),
        latest: List<ProductDoc>.from(latestProducts),
        pageFresh: _pageFresh,
        pageLatest: _pageLatest,
        hasMoreFresh: hasMoreFresh.value,
        hasMoreLatest: hasMoreLatest.value,
        fetchedAt: DateTime.now(),
      );
    } catch (e) {
      debugPrint(
          "ProductController: Error fetching ${isFresh ? 'Fresh' : 'Latest'}: $e");
      if (!isMore && epoch == _fetchEpoch) {
        if (isFresh) {
          hasMoreFresh.value = false;
        } else {
          hasMoreLatest.value = false;
        }
      }
    } finally {
      if (epoch == _fetchEpoch) {
        if (isFresh) {
          isLoadingFresh.value = false;
          isFetchingMoreFresh.value = false;
        } else {
          isLoadingLatest.value = false;
          isFetchingMoreLatest.value = false;
        }
      }
    }
  }

  void updateCategory(String? category) {
    final normalized = (category ?? '').trim();
    if (selectedCategory.value == normalized &&
        _cache[normalized.toLowerCase()]?.isValid == true) {
      return;
    }

    selectedCategory.value = normalized;
    _fetchEpoch++;

    final cached = _cache[normalized.toLowerCase()];
    if (cached != null && cached.isValid) {
      freshProducts.assignAll(cached.fresh);
      latestProducts.assignAll(cached.latest);
      _pageFresh = cached.pageFresh;
      _pageLatest = cached.pageLatest;
      hasMoreFresh.value = cached.hasMoreFresh;
      hasMoreLatest.value = cached.hasMoreLatest;
      isLoadingFresh.value = false;
      isLoadingLatest.value = false;
      return;
    }

    freshProducts.clear();
    latestProducts.clear();
    fetchBatch(isFresh: true);
    fetchBatch(isFresh: false);
  }
}
