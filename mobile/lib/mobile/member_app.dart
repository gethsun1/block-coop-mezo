import 'package:blockcoop_mezo/core/web3_service.dart';
import 'package:blockcoop_mezo/screens/dashboard_screen.dart';
import 'package:blockcoop_mezo/state/dashboard_controller.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

class MemberApp extends StatelessWidget {
  const MemberApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<Web3Service>(
          create: (_) => Web3Service(),
          dispose: (_, service) => service.dispose(),
        ),
        ChangeNotifierProvider<DashboardController>(
          create: (context) =>
              DashboardController(web3Service: context.read<Web3Service>()),
        ),
      ],
      child: MaterialApp(
        title: 'BlockCoop Mezo',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: const Color(0xFF1B0408),
          textTheme: GoogleFonts.manropeTextTheme().apply(
            bodyColor: const Color(0xFFC8C2C7),
            displayColor: Colors.white,
          ),
          colorScheme: const ColorScheme.dark(
            primary: Color(0xFFD72245),
            secondary: Color(0xFFA26C76),
            surface: Color(0xFF3D0A15),
            onPrimary: Colors.white,
            onSecondary: Colors.white,
            onSurface: Color(0xFFC8C2C7),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: const Color(0xFF3D0A15),
            labelStyle: const TextStyle(color: Color(0xFFA26C76)),
            hintStyle: const TextStyle(color: Color(0x88524448)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0x44610F20)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: Color(0xFFD72245),
                width: 1.4,
              ),
            ),
          ),
        ),
        home: const DashboardScreen(),
      ),
    );
  }
}
