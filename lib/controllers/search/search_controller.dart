import 'dart:async';
import 'package:agri_sell/services/search/search_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:permission_handler/permission_handler.dart';

class SearchPageController extends GetxController {
  final SearchService _searchService = SearchService();
  final TextEditingController searchTextController = TextEditingController();
  final stt.SpeechToText _speech = stt.SpeechToText();

  var isLoading = false.obs;
  var isListening = false.obs;
  var searchResults = <Map<String, dynamic>>[].obs;
  var trendingCategories = <Map<String, dynamic>>[].obs;
  var recentSearches = <String>[].obs;
  var searchText = "".obs;

  @override
  void onInit() {
    super.onInit();
    trendingCategories.assignAll(_searchService.getTrendingCategories());
    _loadSearchHistory();
    _initSpeech();
    
    // Sync searchText observable with controller
    searchTextController.addListener(() {
      searchText.value = searchTextController.text;
    });
  }

  // --- SEARCH HISTORY LOGIC ---

  Future<void> _loadSearchHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final history = prefs.getStringList('search_history') ?? [];
    recentSearches.assignAll(history);
  }

  Future<void> _addToHistory(String query) async {
    if (query.trim().isEmpty) return;
    
    final prefs = await SharedPreferences.getInstance();
    List<String> history = prefs.getStringList('search_history') ?? [];
    
    // Remove if already exists (to move to top)
    history.remove(query.trim());
    history.insert(0, query.trim());
    
    // Keep last 10
    if (history.length > 10) {
      history = history.sublist(0, 10);
    }
    
    await prefs.setStringList('search_history', history);
    recentSearches.assignAll(history);
  }

  Future<void> clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('search_history');
    recentSearches.clear();
  }

  Future<void> removeFromHistory(String query) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> history = prefs.getStringList('search_history') ?? [];
    history.remove(query);
    await prefs.setStringList('search_history', history);
    recentSearches.assignAll(history);
  }

  // --- VOICE SEARCH LOGIC ---

  void _initSpeech() async {
    await _speech.initialize(
      onStatus: (status) {
        if (status == 'done' || status == 'notListening') {
          isListening.value = false;
        }
      },
      onError: (error) {
        isListening.value = false;
        if (error.errorMsg.contains('error_permission')) {
          Get.snackbar('Permission Denied', 'Please enable microphone access in settings.',
              snackPosition: SnackPosition.BOTTOM);
        }
      },
    );
  }

  void toggleListening() async {
    if (isListening.value) {
      _speech.stop();
      isListening.value = false;
    } else {
      var status = await Permission.microphone.status;
      if (status.isDenied) {
        status = await Permission.microphone.request();
      }

      if (status.isGranted) {
        isListening.value = true;
        await _speech.listen(
          onResult: (result) {
            searchTextController.text = result.recognizedWords;
            if (result.finalResult) {
              isListening.value = false;
              performSearch(result.recognizedWords);
            }
          },
        );
      } else {
        if (Get.context != null) {
          ScaffoldMessenger.of(Get.context!).showSnackBar(
            const SnackBar(content: Text('Microphone permission is required for voice search.'), backgroundColor: Colors.orange),
          );
        }
      }
    }
  }

  // --- CORE SEARCH LOGIC ---

  Timer? _debounce;

  void performSearch(String query) async {
    // Reset any existing timer
    if (_debounce?.isActive ?? false) _debounce?.cancel();

    if (query.isEmpty) {
      searchResults.clear();
      isLoading.value = false;
      return;
    }

    // Set loading immediately for better UI feedback
    isLoading.value = true;

    _debounce = Timer(const Duration(milliseconds: 300), () async {
      try {
        final results = await _searchService.searchProducts(query);
        searchResults.assignAll(results);
      } catch (e) {
        if (Get.context != null) {
          ScaffoldMessenger.of(Get.context!).showSnackBar(
            SnackBar(content: Text('Search Error: $e'), backgroundColor: Colors.redAccent),
          );
        }
      } finally {
        isLoading.value = false;
      }
    });
  }

  void clearSearch() {
    searchTextController.clear();
    searchResults.clear();
  }

  @override
  void onClose() {
    searchTextController.dispose();
    _speech.stop();
    super.onClose();
  }
}
