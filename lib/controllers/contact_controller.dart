import 'package:flutter/material.dart';
import 'package:get/get.dart';

class ContactController extends GetxController {
  final formKey = GlobalKey<FormState>();

  // Observables for state
  var isSending = false.obs;

  void submitForm() async {
    if (formKey.currentState!.validate()) {
      isSending.value = true;

      // Simulate API call
      await Future.delayed(const Duration(seconds: 2));

      isSending.value = false;
      Get.snackbar(
        "Success", "Message sent successfully!",
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.greenAccent,
        colorText: Colors.black,
      );
    }
  }
}