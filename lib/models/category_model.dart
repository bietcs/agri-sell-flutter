import 'package:flutter/material.dart';

class CategoryModel {
  final String id;
  final String name;
  final String icon; // Icon name/key for mapping
  final String color; // Hex color code (e.g., #4CAF50)

  CategoryModel({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
  });

  factory CategoryModel.fromFirestore(String id, Map<String, dynamic> data) {
    return CategoryModel(
      id: id,
      name: data['name'] ?? '',
      icon: data['icon'] ?? 'grid_view',
      color: data['color'] ?? '#9E9E9E',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'icon': icon,
      'color': color,
    };
  }

  // Helper to convert hex string to Color
  Color get categoryColor {
    try {
      final hex = color.replaceAll('#', '');
      return Color(int.parse('FF$hex', radix: 16));
    } catch (e) {
      return Colors.grey;
    }
  }

  // Mapper for IconData based on string name
  IconData get categoryIcon {
    switch (icon.toLowerCase()) {
      case 'eco': return Icons.eco;
      case 'apple': return Icons.apple;
      case 'grains': return Icons.grass;
      case 'dairy': return Icons.water_drop;
      case 'flowers': return Icons.local_florist;
      case 'poultry': return Icons.egg;
      case 'lumber': return Icons.forest;
      case 'livestock': return Icons.pets;
      case 'seaweed': return Icons.waves;
      case 'organic': return Icons.auto_awesome;
      case 'spices': return Icons.flare;
      case 'vegetables': return Icons.eco;
      case 'grid_view':
      default:
        return Icons.grid_view_rounded;
    }
  }
}
