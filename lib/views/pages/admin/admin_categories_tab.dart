import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../controllers/category_controller.dart';
import '../../../models/category_model.dart';

class AdminCategoriesTab extends StatelessWidget {
  const AdminCategoriesTab({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = CategoryController.to;

    return Scaffold(
      body: Obx(() {
        if (controller.isLoading.value && controller.categories.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: controller.categories.length,
          itemBuilder: (context, index) {
            final category = controller.categories[index];
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: category.categoryColor.withOpacity(0.2),
                  child: Icon(category.categoryIcon, color: category.categoryColor),
                ),
                title: Text(category.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text("Icon: ${category.icon} | Color: ${category.color}"),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit, color: Colors.blue),
                      onPressed: () => _showCategoryDialog(context, category: category),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => _confirmDelete(context, category),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      }),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCategoryDialog(context),
        label: const Text("Add Category"),
        icon: const Icon(Icons.add),
        backgroundColor: Colors.blueAccent,
      ),
    );
  }

  void _showCategoryDialog(BuildContext context, {CategoryModel? category}) {
    final isEditing = category != null;
    final nameController = TextEditingController(text: category?.name ?? '');
    String selectedColor = category?.color ?? '#4CAF50';
    String selectedIcon = category?.icon ?? 'eco';

    final List<String> availableColors = [
      '#4CAF50', // Green
      '#F44336', // Red
      '#2196F3', // Blue
      '#FF9800', // Orange
      '#FFEB3B', // Yellow
      '#9C27B0', // Purple
      '#E91E63', // Pink
      '#795548', // Brown
      '#00BCD4', // Cyan
      '#607D8B', // Blue Grey
      '#8BC34A', // Light Green
      '#FFC107', // Amber
    ];

    final List<Map<String, dynamic>> availableIcons = [
      {'name': 'eco', 'icon': Icons.eco},
      {'name': 'apple', 'icon': Icons.apple},
      {'name': 'grains', 'icon': Icons.grass},
      {'name': 'dairy', 'icon': Icons.water_drop},
      {'name': 'flowers', 'icon': Icons.local_florist},
      {'name': 'poultry', 'icon': Icons.egg},
      {'name': 'lumber', 'icon': Icons.forest},
      {'name': 'livestock', 'icon': Icons.pets},
      {'name': 'seaweed', 'icon': Icons.waves},
      {'name': 'organic', 'icon': Icons.auto_awesome},
      {'name': 'spices', 'icon': Icons.flare},
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(isEditing ? "Edit Category" : "Add New Category"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: "Category Name", hintText: "e.g. Vegetables"),
                ),
                const SizedBox(height: 16),
                const Text("Select Color Palette:", style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: availableColors.map((hex) {
                    final bool isSelected = selectedColor == hex;
                    final color = Color(int.parse('FF${hex.replaceAll('#', '')}', radix: 16));
                    return GestureDetector(
                      onTap: () => setState(() => selectedColor = hex),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected ? Colors.black : Colors.transparent,
                            width: 2.5,
                          ),
                          boxShadow: [
                            if (isSelected)
                              BoxShadow(color: color.withOpacity(0.4), blurRadius: 8, spreadRadius: 2)
                          ],
                        ),
                        child: isSelected ? const Icon(Icons.check, color: Colors.white, size: 20) : null,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                const Text("Select Icon:", style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: availableIcons.map((i) {
                    final bool isSelected = selectedIcon == i['name'];
                    return GestureDetector(
                      onTap: () => setState(() => selectedIcon = i['name']),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: isSelected ? Colors.blue.withOpacity(0.2) : Colors.grey.withOpacity(0.1),
                          border: Border.all(color: isSelected ? Colors.blue : Colors.transparent, width: 2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(i['icon'], color: isSelected ? Colors.blue : Colors.grey),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
            ElevatedButton(
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isEmpty) return;

                bool success;
                if (isEditing) {
                  success = await CategoryController.to.updateCategory(category.id, name, selectedIcon, selectedColor);
                } else {
                  success = await CategoryController.to.addCategory(name, selectedIcon, selectedColor);
                }

                if (success && context.mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text("Category ${isEditing ? 'updated' : 'added'}!"), backgroundColor: Colors.green),
                  );
                }
              },
              child: Text(isEditing ? "Update" : "Add"),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, CategoryModel category) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete Category"),
        content: Text("Are you sure you want to delete '${category.name}'? This cannot be undone."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              final success = await CategoryController.to.deleteCategory(category.id);
              if (success && context.mounted) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Category deleted"), backgroundColor: Colors.red),
                );
              }
            },
            child: const Text("Delete", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
