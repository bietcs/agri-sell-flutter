import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:agri_sell/controllers/contact_controller.dart';
import 'package:agri_sell/views/fragments/footer.dart';


class ContactUsPage extends StatelessWidget {
  const ContactUsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = MediaQuery.of(context).size.width >= 900;

    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1E),
      body: CustomScrollView(
        slivers: [
          // 1. Hero / Header Section for Contact
          SliverToBoxAdapter(
            child: _buildContactHeader(),
          ),

          // 2. Main Content: Form and Info
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
            sliver: SliverToBoxAdapter(
              child: isDesktop
                  ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                   Expanded(flex: 2, child: ContactFormFragment()),
                  const SizedBox(width: 50),
                  Expanded(flex: 1, child: _buildContactInfoSide()),
                ],
              )
                  : Column(
                children: [
                   ContactFormFragment(),
                  const SizedBox(height: 40),
                  _buildContactInfoSide(),
                ],
              ),
            ),
          ),

          // 3. Footer (Visible only at the bottom)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Spacer(),
                FooterFragment(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.blueAccent.withOpacity(0.05),
        border: const Border(bottom: BorderSide(color: Colors.white10)),
      ),
      child: Column(
        children: [
          const Icon(Icons.alternate_email_rounded, size: 50, color: Colors.blueAccent),
          const SizedBox(height: 16),
          const Text(
            "Let's Connect",
            style: TextStyle(
              color: Colors.white,
              fontSize: 40,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            "Have questions about our Agri-Tech solutions? We're here to help.",
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white54, fontSize: 16),
          ),
        ],
      ),
    );
  }

  Widget _buildContactInfoSide() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Contact Information",
          style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 24),
        _buildInfoTile(Icons.location_on_outlined, "Headquarters", "Surat, Gujarat, India"),
        _buildInfoTile(Icons.phone_outlined, "Support Line", "+91 98765 43210"),
        _buildInfoTile(Icons.email_outlined, "Email Us", "support@agritech-ai.com"),
        const SizedBox(height: 40),
        const Text(
          "Follow Our Updates",
          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            _buildSocialIcon(Icons.link),
            _buildSocialIcon(Icons.camera_alt_outlined),
            _buildSocialIcon(Icons.business_outlined),
          ],
        )
      ],
    );
  }

  Widget _buildInfoTile(IconData icon, String title, String sub) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.blueAccent.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: Colors.blueAccent, size: 20),
          ),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(color: Colors.white38, fontSize: 12)),
              Text(sub, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildSocialIcon(IconData icon) {
    return Container(
      margin: const EdgeInsets.only(right: 12), // Correct
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.white10),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: Colors.white54, size: 18),
    );
  }
}

class ContactFormFragment extends StatelessWidget {
  final controller = Get.put(ContactController());

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 600), // Correct way
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 20,
            offset: const Offset(0, 10),
          )
        ],
      ),
      child: Form(
        key: controller.formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTextField("Full Name", Icons.person, (v) => v!.isEmpty ? "Enter your name" : null),
            const SizedBox(height: 20),
            _buildTextField("Email Address", Icons.email, (v) => !v!.contains("@") ? "Invalid email" : null),
            const SizedBox(height: 20),
            _buildTextField("Message", Icons.message, (v) => v!.length < 10 ? "Message too short" : null, maxLines: 4),
            const SizedBox(height: 32),
            _buildSubmitButton(),
            //const Spacer(),
            //const FooterFragment(),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(String label, IconData icon, String? Function(String?) validator, {int maxLines = 1}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 14)),
        const SizedBox(height: 8),
        TextFormField(
          maxLines: maxLines,
          validator: validator,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            prefixIcon: Icon(icon, color: Colors.blueAccent, size: 20),
            filled: true,
            fillColor: Colors.white.withOpacity(0.05),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Colors.blueAccent)),
          ),
        ),
      ],
    );
  }

  Widget _buildSubmitButton() {
    return Obx(() => SizedBox(
      width: double.infinity,
      height: 55,
      child: ElevatedButton(
        onPressed: controller.isSending.value ? null : controller.submitForm,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.blueAccent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: controller.isSending.value
            ? const CircularProgressIndicator(color: Colors.white)
            : const Text("Send Message", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white)),
      ),
    ));
  }
}