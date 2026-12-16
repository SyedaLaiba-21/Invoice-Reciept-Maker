import 'package:flutter/material.dart';
import '../../../onboarding/presentation/screens/business_profile_setup_screen.dart';

class BusinessProfileScreen extends StatelessWidget {
  const BusinessProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const BusinessProfileSetupScreen(isEdit: true);
  }
}
