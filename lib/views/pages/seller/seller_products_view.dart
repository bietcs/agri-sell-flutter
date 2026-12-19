import 'package:agri_sell/models/product.dart';
import 'package:agri_sell/services/ImgBBService.dart';
import 'package:agri_sell/services/api/seller_api_service.dart';
import 'package:agri_sell/services/api/auth_api_service.dart';
import 'package:agri_sell/views/widgets/app_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class SellerProductsView extends StatefulWidget {
  const SellerProductsView({super.key});

  @override
  State<SellerProductsView> createState() => _SellerProductsViewState();
}

class _SellerProductsViewState extends State<SellerProductsView> {
  final SellerApiService _sellerApi = SellerApiService();
  late Future<List<ProductModel>> _productsFuture;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  void _loadProducts() {
    _productsFuture = _sellerApi.getSellerProducts();
  }

  void _refresh() {
    setState(() {
      _loadProducts();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text("My Products"),
        backgroundColor: theme.cardColor,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refresh,
          ),
        ],
      ),
      body: FutureBuilder<List<ProductModel>>(
        future: _productsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text("Error: ${snapshot.error}"));
          }

          final products = snapshot.data ?? [];

          if (products.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.inventory_2_outlined, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  const Text("No products found", style: TextStyle(color: Colors.grey)),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: () async {
                      await context.push('/addProduct');
                      _refresh();
                    },
                    icon: const Icon(Icons.add),
                    label: const Text("List Your First Product"),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: products.length,
            itemBuilder: (context, index) {
              final p = products[index];
              return _ProductListTile(
                product: {
                  'id': p.id,
                  'name': p.name,
                  'description': p.description,
                  'price': p.price,
                  'originalPrice': p.originalPrice,
                  'imageUrl': p.imageUrl,
                  'images': p.images,
                  'category': p.category,
                  'unit': p.unit,
                  'stock': p.stock,
                  'minOrder': p.minOrder,
                },
                onDeleted: _refresh,
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await context.push('/addProduct');
          _refresh();
        },
        backgroundColor: Colors.green[700],
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}

class _ProductListTile extends StatelessWidget {
  final Map<String, dynamic> product;
  final VoidCallback onDeleted;

  const _ProductListTile({
    required this.product,
    required this.onDeleted,
  });

  void _deleteProduct(BuildContext context) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete Product?"),
        content: SizedBox(
          width: 400,
          child: Text("Are you sure you want to delete '${product['name']}'? This action cannot be undone."),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Cancel")),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text("Delete"),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        final ImgBBService imgService = ImgBBService();
        final List<String> deleteUrls = List<String>.from(product['deleteUrls'] ?? []);

        if (deleteUrls.isNotEmpty && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Requesting image deletions..."), duration: Duration(seconds: 1)),
          );
          for (var url in deleteUrls) {
            await imgService.deleteImage(url);
          }
        }

        final success = await SellerApiService().deleteProduct(product['id']);
        if (success) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("Product deleted successfully"), backgroundColor: Colors.redAccent),
            );
          }
          onDeleted();
        } else {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("Failed to delete product")),
            );
          }
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Error deleting: $e")),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.withOpacity(0.2)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: (product['imageUrl'] != null && product['imageUrl'].isNotEmpty)
                  ? AppNetworkImage(
                      imageUrl: product['imageUrl'],
                      width: 70,
                      height: 70,
                      fit: BoxFit.cover,
                      errorWidget: Container(
                        width: 70,
                        height: 70,
                        color: Colors.grey[200],
                        child: const Icon(Icons.broken_image, color: Colors.grey),
                      ),
                    )
                  : Container(
                      width: 70,
                      height: 70,
                      color: Colors.grey[200],
                      child: const Icon(Icons.image, color: Colors.grey),
                    ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product['name'] ?? 'Unnamed Product',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "₹${product['price']} / ${product['unit'] ?? 'unit'}",
                    style: TextStyle(color: Colors.green[700], fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Stock: ${product['stock']} | Category: ${product['category']}",
                    style: TextStyle(color: Colors.grey[600], fontSize: 12),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.edit_outlined, color: Colors.blue),
              onPressed: () async {
                await context.push('/addProduct', extra: product);
                onDeleted();
              },
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              onPressed: () => _deleteProduct(context),
            ),
          ],
        ),
      ),
    );
  }
}
