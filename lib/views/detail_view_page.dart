import 'package:flutter/material.dart';
import 'package:agri_sell/views/fragments/chart_fragment.dart'; // Reuse the chart we built!

class DetailViewPage extends StatelessWidget {
  final String dataId;
  const DetailViewPage({super.key, required this.dataId});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: CustomScrollView(
        slivers: [
          // 1. Animated Header
          SliverAppBar(
            expandedHeight: 200,
            pinned: true,
            backgroundColor: theme.cardColor,
            flexibleSpace: FlexibleSpaceBar(
              title: Text(dataId, style: TextStyle(color: theme.textTheme.bodyLarge?.color, fontSize: 16)),
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.blueAccent.withOpacity(0.8), Colors.blue.withOpacity(0.4)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Icon(Icons.sensors, size: 80, color: Colors.white.withOpacity(0.2)),
              ),
            ),
          ),

          // 2. Data Summary Grid
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  _buildQuickStat(context, "Status", "Active", Colors.green),
                  _buildQuickStat(context, "Battery", "84%", Colors.orange),
                  _buildQuickStat(context, "Signal", "Strong", Colors.blue),
                ],
              ),
            ),
          ),

          // 3. The Main Chart Section
          SliverToBoxAdapter(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: theme.dividerColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("7-Day Biomass Trend", style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 30),
                  const SizedBox(height: 250, child: BiomassChartFragment()),
                ],
              ),
            ),
          ),

          // 4. Detailed Logs
          SliverList(
            delegate: SliverChildBuilderDelegate(
                  (context, index) => Material(
                color: Colors.transparent,
                child: ListTile(
                  leading: const Icon(Icons.history, size: 18),
                  title: Text("Reading at 1${index}:00 AM"),
                  subtitle: const Text("1.2 kg/ha measured"),
                  trailing: const Text("Normal", style: TextStyle(color: Colors.green, fontSize: 12)),
                ),
              ),
              childCount: 10,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickStat(BuildContext context, String label, String value, Color color) {
    return Expanded(
      child: Card(
        color: Theme.of(context).cardColor,
        elevation: 0,
        shape: RoundedRectangleBorder(side: BorderSide(color: Theme.of(context).dividerColor), borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
              Text(value, style: TextStyle(fontWeight: FontWeight.bold, color: color)),
            ],
          ),
        ),
      ),
    );
  }
}