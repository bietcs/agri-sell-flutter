import 'dart:async';
import 'package:flutter/foundation.dart';
import '../api/catalog_api_service.dart';

class RatingService {
  static final RatingService _instance = RatingService._internal();
  factory RatingService() => _instance;
  RatingService._internal();

  final CatalogApiService _catalogApi = CatalogApiService();

  /// Checks if the current user is eligible to rate a specific product.
  Future<bool> canUserRate(String productId) async {
    return await _catalogApi.canRateProduct(productId);
  }

  /// Submits a rating and review for a product via Go API.
  Future<void> submitRating({
    required String productId,
    required double rating,
    required String review,
  }) async {
    final success = await _catalogApi.submitReview(
      productId: productId,
      rating: rating,
      review: review,
    );
    if (!success) {
      throw Exception("Failed to submit review");
    }
  }

  /// Returns a stream of the latest ratings for a specific product.
  Stream<List<Map<String, dynamic>>> fetchReviews(String productId) async* {
    final list = await _catalogApi.getProductReviews(productId);
    yield list;
  }
}
