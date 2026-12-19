class AgriProduct {
  final String id;
  final String name;
  final String category;
  final List<String> images;
  final Map<String, String> tiers; // e.g., {"10-50 kg": "$12", "50+ kg": "$10"}
  final Map<String, String> specs; // e.g., {"Purity": "99%", "Origin": "India"}
  final String leadTime;
  final bool isVerified;

  AgriProduct({
    required this.id,
    required this.name,
    required this.category,
    required this.images,
    required this.tiers,
    required this.specs,
    required this.leadTime,
    this.isVerified = false,
  });
}