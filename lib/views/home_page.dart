import 'package:flutter/material.dart';
import 'package:agri_sell/views/fragments/chart_fragment.dart';
import 'package:agri_sell/views/fragments/footer.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    // Accessing current theme data
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // 1. Hero Section
          SliverToBoxAdapter(
            child: _buildHeroSection(context),
          ),

          // 2. Stats/Metrics Grid
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: MediaQuery.of(context).size.width > 900 ? 4 : 2,
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                childAspectRatio: 1.3,
              ),
              delegate: SliverChildListDelegate([
                _buildStatCard(context, "Biomass Yield", "1.2k kg/ha", Icons.grass, Colors.greenAccent),
                _buildStatCard(context, "Sensor Health", "98%", Icons.sensors, Colors.blueAccent),
                _buildStatCard(context, "Active Fields", "12", Icons.map, Colors.orangeAccent),
                _buildStatCard(context, "AI Confidence", "94.5%", Icons.psychology, Colors.purpleAccent),
              ]),
            ),
          ),

          // 3. Main Content Area
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: _buildMainContentArea(context),
            ),
          ),

          // 4. Footer
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Spacer(flex: 1),
                SizedBox(height: 50),
                FooterFragment(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- UI Components with Context ---

  Widget _buildHeroSection(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(24),
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: LinearGradient(
          colors: [Colors.blueAccent.withOpacity(0.8), Colors.deepPurple.withOpacity(0.8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: Stack(
          children: [
            Positioned(
              right: -30,
              bottom: -30,
              child: Icon(Icons.agriculture, size: 250, color: Colors.white.withOpacity(0.1)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 50),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Intelligent Agriculture\nAt Your Fingertips",
                    style: TextStyle(
                        color: Colors.white, // Keep white for Hero as it's over a dark gradient
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        height: 1.1
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    "Leveraging AI to monitor pasture biomass\nand optimize field performance in real-time.",
                    style: TextStyle(color: Colors.white70, fontSize: 15),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () {},
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.blueAccent,
                      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text("Explore Dashboards", style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(BuildContext context, String title, String value, IconData icon, Color color) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        // Use cardColor from theme (White in Light, Navy in Dark)
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        // Subtle border using dividerColor
        border: Border.all(color: theme.dividerColor),
        boxShadow: isDark ? [] : [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 30),
          const SizedBox(height: 10),
          Text(
              value,
              style: TextStyle(
                  color: theme.textTheme.bodyLarge?.color,
                  fontSize: 22,
                  fontWeight: FontWeight.bold
              )
          ),
          Text(
              title,
              style: TextStyle(
                  color: theme.textTheme.bodyMedium?.color?.withOpacity(0.6),
                  fontSize: 12
              )
          ),
        ],
      ),
    );
  }

  Widget _buildMainContentArea(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 400,
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Biomass Growth Trends",
            style: TextStyle(
              color: theme.textTheme.bodyLarge?.color,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 32),
          const Expanded(child: BiomassChartFragment()),
        ],
      ),
    );
  }
}