import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:get/get.dart';
import '../../../controllers/category_controller.dart';
import '../../../controllers/user_role_controller.dart';
import '../../../services/ImgBBService.dart';
import '../../../services/api/seller_api_service.dart';
import '../../../services/api/upload_api_service.dart';
import '../../../services/api/token_storage.dart';

class AddProductPage extends StatefulWidget {
  final Map<String, dynamic>? productData;
  const AddProductPage({super.key, this.productData});

  @override
  State<AddProductPage> createState() => _AddProductPageState();
}

class _AddProductPageState extends State<AddProductPage> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  String? _productId;
  List<String> _existingImageUrls = [];
  List<String> _existingDeleteUrls = [];

  // Controllers
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _originalPriceController = TextEditingController();
  final TextEditingController _stockController = TextEditingController();
  final TextEditingController _minOrderController = TextEditingController();
  final TextEditingController _imageUrlController = TextEditingController();
  
  // Image Upload
  final ImgBBService _imgBBService = ImgBBService();
  final ImagePicker _picker = ImagePicker();
  List<XFile> _selectedImages = [];
  
  // Bulk Pricing Controllers
  final TextEditingController _bulkQtyController = TextEditingController();
  final TextEditingController _bulkPriceController = TextEditingController();
  final List<Map<String, dynamic>> _bulkTiers = [];

  String _selectedCategory = 'Grains';

  String _selectedUnit = 'kg';
  final List<String> _units = ['piece', 'kg', 'gram', 'liter', 'dozen', 'box'];

  @override
  void initState() {
    super.initState();
    if (widget.productData != null) {
      final p = widget.productData!;
      _productId = p['id'];
      _nameController.text = p['name'] ?? '';
      _descriptionController.text = p['description'] ?? '';
      _priceController.text = p['price']?.toString() ?? '';
      _originalPriceController.text = p['originalPrice']?.toString() ?? '';
      _stockController.text = p['stock']?.toString() ?? '';
      _minOrderController.text = p['minOrder']?.toString() ?? '1';
      _selectedCategory = p['category'] ?? 'Grains';
      _selectedUnit = p['unit'] ?? 'kg';
      _existingImageUrls = List<String>.from(p['images'] ?? [p['imageUrl']]);
      _existingDeleteUrls = List<String>.from(p['deleteUrls'] ?? []);
      if (p['bulkPrices'] != null) {
        _bulkTiers.addAll(List<Map<String, dynamic>>.from(p['bulkPrices']));
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _originalPriceController.dispose();
    _stockController.dispose();
    _minOrderController.dispose();
    _imageUrlController.dispose();
    _bulkQtyController.dispose();
    _bulkPriceController.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    try {
      final List<XFile> images = await _picker.pickMultiImage();
      if (images.isNotEmpty) {
        setState(() {
          _selectedImages.addAll(images);
        });
      }
    } catch (e) {
      debugPrint("Error picking images: $e");
    }
  }

  void _removeImage(int index) {
    setState(() {
      _selectedImages.removeAt(index);
    });
  }

  void _removeExistingImage(int index) {
    setState(() {
      _existingImageUrls.removeAt(index);
      if (index < _existingDeleteUrls.length) {
        _existingDeleteUrls.removeAt(index);
      }
    });
  }

  Future<List<Map<String, String>>> _uploadImages(String sellerId, String productName) async {
    final List<Map<String, String>> result = [];
    final uploadApi = UploadApiService();
    for (var image in _selectedImages) {
      if (_imgBBService.isConfigured) {
        final data = await _imgBBService.uploadImage(image, sellerId, productName);
        if (data != null) {
          result.add(data);
          continue;
        }
      }
      final bytes = await image.readAsBytes();
      final url = await uploadApi.uploadProductImage(
        bytes: bytes,
        fileName: image.name,
      );
      if (url != null && url.isNotEmpty) {
        result.add({'url': url, 'delete_url': ''});
      }
    }
    return result;
  }

  Future<void> _saveProduct() async {
    if (!_formKey.currentState!.validate()) return;

    final roleCtrl = Get.find<UserRoleController>();
    final apiUser = roleCtrl.currentUser.value ?? await TokenStorage.getUserProfile();
    final firebaseUser = FirebaseAuth.instance.currentUser;
    final String? userId = apiUser?['id']?.toString() ?? firebaseUser?.uid;

    if (userId == null || userId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please sign in to publish products."), backgroundColor: Colors.red),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      // 1. Fetch seller details for supplierName
      String supplierName = "AgriSell Merchant";
      String supplierCountry = "India";

      final sellerProfile = await SellerApiService().getSellerProfile();
      if (sellerProfile != null) {
        supplierName = sellerProfile['business_name']?.toString() ?? supplierName;
        final addr = sellerProfile['address'];
        if (addr is Map) {
          supplierCountry = addr['State']?.toString() ?? addr['city']?.toString() ?? supplierCountry;
        }
      } else if (apiUser != null) {
        supplierName = apiUser['full_name']?.toString() ?? supplierName;
      }

      // 2. Upload images if selected
      List<Map<String, String>> uploadResults = [];
      if (_selectedImages.isNotEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Uploading product images..."), duration: Duration(seconds: 2)),
          );
        }
        uploadResults = await _uploadImages(userId, _nameController.text.trim());
      }

      final List<String> newUrls = uploadResults.map((e) => e['url']!).toList();
      final List<String> newDeleteUrls = uploadResults.map((e) => e['delete_url']!).toList();

      final List<String> finalImages = [..._existingImageUrls, ...newUrls];
      final List<String> finalDeleteUrls = [..._existingDeleteUrls, ...newDeleteUrls];

      final String primaryImageUrl = finalImages.isNotEmpty 
          ? finalImages[0] 
          : 'https://via.placeholder.com/300';

      // 3. Prepare product data
      final double price = double.parse(_priceController.text.trim());
      final double? originalPrice = _originalPriceController.text.isEmpty 
          ? null 
          : double.parse(_originalPriceController.text.trim());

      final productData = {
        'name': _nameController.text.trim(),
        'description': _descriptionController.text.trim(),
        'price': price,
        'originalPrice': originalPrice,
        'imageUrl': primaryImageUrl,
        'images': finalImages,
        'deleteUrls': finalDeleteUrls,
        'supplierName': supplierName,
        'supplierCountry': supplierCountry,
        'isVerified': false,
        'hasTradeAssurance': true,
        'rating': 0.0,
        'reviewCount': 0,
        'minOrder': int.parse(_minOrderController.text.trim()),
        'unit': _selectedUnit,
        'category': _selectedCategory,
        'stock': int.parse(_stockController.text.trim()),
        'bulkPrices': _bulkTiers, // list of {'minQty': int, 'price': double}
        'sellerId': userId,
      };

      // 4. Save via Go API
      final bool success;
      if (_productId != null) {
        success = await SellerApiService().updateProduct(_productId!, productData);
      } else {
        success = await SellerApiService().createProduct(productData);
      }

      if (!success) {
        throw Exception("Failed to publish product. Please check your seller permissions or network.");
      }

      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_productId != null ? "Product updated successfully!" : "Product published!"), 
            backgroundColor: Colors.green
          ),
        );
        context.go('/sellerProducts');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: ${e.toString()}"), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDesktop = MediaQuery.of(context).size.width > 800;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(_productId != null ? "Edit Product" : "List New Product"),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: isDesktop ? MediaQuery.of(context).size.width * 0.2 : 20,
          vertical: 30,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSectionTitle("Product Details"),
              _buildCard([
                _buildTextField(
                  controller: _nameController,
                  label: "Product Name",
                  hint: "e.g. Organic Basmati Rice",
                  icon: Icons.shopping_basket_outlined,
                  validator: (v) => (v == null || v.isEmpty) ? "Required" : null,
                ),
                _buildCategoryDropdown(),
                _buildTextField(
                  controller: _descriptionController,
                  label: "Product Description",
                  hint: "Highlight quality, freshness, and origins...",
                  icon: Icons.description_outlined,
                  maxLines: 4,
                  validator: (v) => (v == null || v.isEmpty) ? "Required" : null,
                ),
              ]),
              const SizedBox(height: 24),
              _buildSectionTitle("Pricing & Inventory"),
              _buildCard([
                LayoutBuilder(
                  builder: (context, constraints) {
                    final bool isCompact = constraints.maxWidth < 400;
                    if (isCompact) {
                      return Column(
                        children: [
                          _buildTextField(
                            controller: _priceController,
                            label: "Selling Price",
                            hint: "₹0.00",
                            keyboardType: TextInputType.number,
                            validator: (v) => (v == null || v.isEmpty) ? "Required" : null,
                          ),
                          _buildTextField(
                            controller: _originalPriceController,
                            label: "Original Price",
                            hint: "₹0.00",
                            keyboardType: TextInputType.number,
                          ),
                          _buildTextField(
                            controller: _minOrderController,
                            label: "Min Order",
                            hint: "1",
                            keyboardType: TextInputType.number,
                            validator: (v) => (v == null || v.isEmpty) ? "Required" : null,
                          ),
                          _buildUnitDropdown(),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _buildTextField(
                                controller: _priceController,
                                label: "Selling Price",
                                hint: "₹0.00",
                                keyboardType: TextInputType.number,
                                validator: (v) => (v == null || v.isEmpty) ? "Required" : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildTextField(
                                controller: _originalPriceController,
                                label: "Original Price",
                                hint: "₹0.00",
                                keyboardType: TextInputType.number,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: _buildTextField(
                                controller: _minOrderController,
                                label: "Min Order",
                                hint: "1",
                                keyboardType: TextInputType.number,
                                validator: (v) => (v == null || v.isEmpty) ? "Required" : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildUnitDropdown(),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
                _buildTextField(
                  controller: _stockController,
                  label: "Available Stock",
                  hint: "100",
                  keyboardType: TextInputType.number,
                  validator: (v) => (v == null || v.isEmpty) ? "Required" : null,
                ),
              ]),
              const SizedBox(height: 24),
              _buildSectionTitle("Bulk Pricing (Optional)"),
              _buildBulkPricingSection(),
              const SizedBox(height: 24),
              _buildSectionTitle("Media"),
              _buildCard([
                if (_existingImageUrls.length > 0 || _selectedImages.length > 0)
                  SizedBox(
                    height: 120,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _existingImageUrls.length + _selectedImages.length + 1,
                      itemBuilder: (context, index) {
                        if (index < _existingImageUrls.length) {
                          return _buildExistingImagePreview(index);
                        }
                        int selectedIdx = index - _existingImageUrls.length;
                        if (selectedIdx == _selectedImages.length) {
                          return _buildAddMoreButton();
                        }
                        return _buildPickedImagePreview(selectedIdx);
                      },
                    ),
                  )
                else
                  _buildInitialPicker(),
                const SizedBox(height: 12),
                const Text(
                  "Upload high-quality images of your product from different angles.",
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ]),
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _saveProduct,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green[700],
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(
                          _productId != null ? "Update Product" : "Publish Product",
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                ),
              ),
              const SizedBox(height: 50),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 12),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: Colors.green,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildCard(List<Widget> children) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(children: children),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    String? hint,
    IconData? icon,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: icon != null ? Icon(icon, color: Colors.green[700]) : null,
          filled: true,
          fillColor: Theme.of(context).cardColor.withOpacity(0.5),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          contentPadding: const EdgeInsets.all(16),
        ),
      ),
    );
  }

  Widget _buildCategoryDropdown() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Obx(() {
        final categories = CategoryController.to.categories;
        
        // Safety check to ensure the selected value exists in the fetched list
        if (categories.isNotEmpty) {
          final bool exists = categories.any((c) => c.name == _selectedCategory);
          if (!exists) {
            // Use post-frame callback to avoid 'setState() or markNeedsBuild() called during build'
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) setState(() => _selectedCategory = categories.first.name);
            });
          }
        }

        return DropdownButtonFormField<String>(
          value: (categories.isEmpty || !categories.any((c) => c.name == _selectedCategory)) 
              ? null 
              : _selectedCategory,
          decoration: InputDecoration(
            labelText: "Category",
            prefixIcon: Icon(Icons.category_outlined, color: Colors.green[700]),
            filled: true,
            fillColor: Theme.of(context).cardColor.withOpacity(0.5),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          hint: categories.isEmpty ? const Text("Loading categories...") : null,
          items: categories.map((cat) => DropdownMenuItem(
            value: cat.name, 
            child: Text(cat.name)
          )).toList(),
          onChanged: (v) => setState(() => _selectedCategory = v!),
        );
      }),
    );
  }

  Widget _buildUnitDropdown() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DropdownButtonFormField<String>(
        value: _selectedUnit,
        decoration: InputDecoration(
          labelText: "Unit",
          filled: true,
          fillColor: Theme.of(context).cardColor.withOpacity(0.5),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        items: _units.map((unit) => DropdownMenuItem(value: unit, child: Text(unit))).toList(),
        onChanged: (v) => setState(() => _selectedUnit = v!),
      ),
    );
  }

  Widget _buildBulkPricingSection() {
    return _buildCard([
      const Text(
        "Offer discounted prices for larger quantity orders.",
        style: TextStyle(fontSize: 12, color: Colors.grey),
      ),
      const SizedBox(height: 16),
      if (_bulkTiers.length > 0)
        Column(
          children: _bulkTiers.asMap().entries.map((entry) {
            int idx = entry.key;
            Map<String, dynamic> tier = entry.value;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.05),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.green.withOpacity(0.2)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.sell_outlined, size: 16, color: Colors.green),
                  const SizedBox(width: 10),
                  Text(
                    "${tier['minQty']}+ $_selectedUnit",
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  Text(
                    "₹${tier['price']}",
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
                  ),
                  const SizedBox(width: 10),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 20, color: Colors.redAccent),
                    onPressed: () => setState(() => _bulkTiers.removeAt(idx)),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      const SizedBox(height: 12),
      LayoutBuilder(
        builder: (context, constraints) {
          final bool isCompact = constraints.maxWidth < 420;
          if (isCompact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildTextField(
                  controller: _bulkQtyController,
                  label: "Min Qty",
                  hint: "50",
                  keyboardType: TextInputType.number,
                ),
                _buildTextField(
                  controller: _bulkPriceController,
                  label: "Price / $_selectedUnit",
                  hint: "₹35",
                  keyboardType: TextInputType.number,
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green[700],
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _addBulkTier,
                  icon: const Icon(Icons.add),
                  label: const Text("Add Tier"),
                ),
              ],
            );
          }
          return Row(
            children: [
              Expanded(
                child: _buildTextField(
                  controller: _bulkQtyController,
                  label: "Min Qty",
                  hint: "50",
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildTextField(
                  controller: _bulkPriceController,
                  label: "Price / $_selectedUnit",
                  hint: "₹35",
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 12),
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: CircleAvatar(
                  backgroundColor: Colors.green,
                  child: IconButton(
                    icon: const Icon(Icons.add, color: Colors.white),
                    onPressed: _addBulkTier,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ]);
  }

  void _addBulkTier() {
    final String qtyStr = _bulkQtyController.text.trim();
    final String priceStr = _bulkPriceController.text.trim();
    
    if (qtyStr.isEmpty || priceStr.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter both Quantity and Price")),
      );
      return;
    }

    final int? qty = int.tryParse(qtyStr);
    final double? price = double.tryParse(priceStr);

    if (qty != null && price != null && qty > 0 && price > 0) {
      setState(() {
        _bulkTiers.add({
          'minQty': qty,
          'price': price,
        });
        _bulkQtyController.clear();
        _bulkPriceController.clear();
        // Sort tiers by quantity automatically
        _bulkTiers.sort((a, b) => a['minQty'].compareTo(b['minQty']));
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter valid positive numbers")),
      );
    }
  }
  Widget _buildInitialPicker() {
    return InkWell(
      onTap: _pickImages,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 30),
        width: double.infinity,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.green.withOpacity(0.3), style: BorderStyle.solid),
          borderRadius: BorderRadius.circular(12),
          color: Colors.green.withOpacity(0.05),
        ),
        child: Column(
          children: [
            Icon(Icons.add_photo_alternate_outlined, size: 40, color: Colors.green[700]),
            const SizedBox(height: 8),
            const Text("Upload Product Images", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
            const Text("Select multiple images from gallery", style: TextStyle(fontSize: 12, color: Colors.grey)),
          ],
        ),
      ),
    );
  }

  Widget _buildAddMoreButton() {
    return InkWell(
      onTap: _pickImages,
      child: Container(
        width: 100,
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.green.withOpacity(0.3)),
          borderRadius: BorderRadius.circular(12),
          color: Colors.green.withOpacity(0.05),
        ),
        child: const Icon(Icons.add_a_photo_outlined, color: Colors.green),
      ),
    );
  }

  Widget _buildPickedImagePreview(int index) {
    return Stack(
      children: [
        Container(
          width: 100,
          margin: const EdgeInsets.only(right: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            image: DecorationImage(
              image: kIsWeb
                  ? NetworkImage(_selectedImages[index].path)
                  : FileImage(File(_selectedImages[index].path)) as ImageProvider,
              fit: BoxFit.cover,
            ),
          ),
        ),
        Positioned(
          top: 4,
          right: 16,
          child: GestureDetector(
            onTap: () => _removeImage(index),
            child: const CircleAvatar(
              radius: 12,
              backgroundColor: Colors.redAccent,
              child: Icon(Icons.close, size: 14, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildExistingImagePreview(int index) {
    return Stack(
      children: [
        Container(
          width: 100,
          margin: const EdgeInsets.only(right: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            image: DecorationImage(
              image: NetworkImage(_existingImageUrls[index]),
              fit: BoxFit.cover,
            ),
          ),
        ),
        Positioned(
          top: 4,
          right: 16,
          child: GestureDetector(
            onTap: () => _removeExistingImage(index),
            child: const CircleAvatar(
              radius: 12,
              backgroundColor: Colors.black54,
              child: Icon(Icons.close, size: 14, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}
