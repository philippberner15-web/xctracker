import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'services/flight_provider.dart';
import 'screens/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const XcTrackerApp());
}

class XcTrackerApp extends StatelessWidget {
  const XcTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => FlightProvider(),
      child: MaterialApp(
        title: 'XCTracker',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          useMaterial3: true,
          colorSchemeSeed: Colors.blue,
          scaffoldBackgroundColor: const Color(0xFF0D1117),
          cardColor: const Color(0xFF161B22),
          appBarTheme: const AppBarTheme(backgroundColor: Color(0xFF161B22)),
        ),
        home: const HomeScreen(),
      ),
    );
  }
}
