import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';
import 'package:agri_sell/models/card_item.dart';

class ProfessionalDiscoveryPage extends StatefulWidget {
  const ProfessionalDiscoveryPage({super.key});

  @override
  State<ProfessionalDiscoveryPage> createState() => _ProfessionalDiscoveryPageState();
}

class _ProfessionalDiscoveryPageState extends State<ProfessionalDiscoveryPage> {
  int _current = 0;
  final CarouselSliderController _carouselController = CarouselSliderController();

  final List<CardItem> items = [
    CardItem(category: "ADVENTURE", title: "Mountain Trekking", image: "https://images.unsplash.com/photo-1464822759023-fed622ff2c3b"),
    CardItem(category: "RELAX", title: "Island Getaway", image: "https://images.unsplash.com/photo-1507525428034-b723cf961d3e"),
    CardItem(category: "EXPLORE", title: "Ancient Ruins", image: "https://images.unsplash.com/photo-1518709268805-4e9042af9f23"),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: CustomScrollView(
        // Use BouncingScrollPhysics to make it feel smoother on mobile
        physics: const BouncingScrollPhysics(),
        slivers: [
          const SliverAppBar(
            title: Text("Explore", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
            floating: true,
            backgroundColor: Colors.white,
            elevation: 0,
          ),

          // --- 2. HERO CAROUSEL ---
          SliverToBoxAdapter(
            child: Column(
              children: [
                CarouselSlider.builder(
                  itemCount: items.length,
                  itemBuilder: (context, index, realIndex) => _buildHeroSlide(items[index]),
                  carouselController: _carouselController,
                  options: CarouselOptions(
                    height: 200,
                    viewportFraction: 0.9,
                    enlargeCenterPage: true,
                    autoPlay: true,
                    onPageChanged: (index, reason) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) setState(() => _current = index);
                      });
                    },
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),

          // --- 3. HORIZONTAL SECTION ---
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionLabel("Featured Experiences"),
                const SizedBox(height: 10),
                SizedBox(
                  height: 150,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: items.length,
                    itemBuilder: (context, index) => _buildHorizontalCard(items[index]),
                  ),
                ),
              ],
            ),
          ),

          // --- 4. VERTICAL FEED SECTION ---
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 30, bottom: 10),
              child: _sectionTitleWithButton("Discovery Feed"),
            ),
          ),

          // 5. HIGH PERFORMANCE VERTICAL LIST
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverFixedExtentList(
              itemExtent: 146.0, // 130 height + 16 margin
              delegate: SliverChildBuilderDelegate(
                    (context, index) => _buildVerticalCard(items[index]),
                childCount: items.length,
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 50)),
        ],
      ),
    );
  }

  // --- REFINED CARD BUILDERS WITH ERROR HANDLING ---

  Widget _buildHeroSlide(CardItem item) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        fit: StackFit.expand,
        children: [
          _networkImage(item.image),
          _buildGradientOverlay(),
          _buildCardText(item.title, fontSize: 18),
        ],
      ),
    );
  }

  Widget _buildHorizontalCard(CardItem item) {
    return Container(
      width: 190,
      margin: const EdgeInsets.only(right: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _networkImage(item.image),
            _buildGradientOverlay(),
            _buildCardText(item.title, fontSize: 14),
          ],
        ),
      ),
    );
  }

  Widget _buildVerticalCard(CardItem item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _networkImage(item.image),
            _buildGradientOverlay(),
            _buildCardText(item.title, fontSize: 16),
          ],
        ),
      ),
    );
  }

  // Helper to prevent image loading freezes
  Widget _networkImage(String url) {
    return Image.network(
      url,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => Container(
        color: Colors.grey[300],
        child: const Icon(Icons.broken_image, color: Colors.grey),
      ),
    );
  }

  // Helper Methods (Same as before, keep them inside the class)
  Widget _buildGradientOverlay() => Container(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.transparent, Colors.black.withOpacity(0.75)],
      ),
    ),
  );

  Widget _buildCardText(String title, {required double fontSize}) => Positioned(
    bottom: 12, left: 12, right: 12,
    child: Text(title, style: TextStyle(color: Colors.white, fontSize: fontSize, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
  );

  Widget _buildSectionLabel(String text) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
  );

  Widget _sectionTitleWithButton(String title) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        TextButton(onPressed: () {}, child: const Text("See All")),
      ],
    ),
  );
}