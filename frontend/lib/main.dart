import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'config/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/package_provider.dart';
import 'screens/admin/admin_navigation.dart';
import 'screens/home/home_screen.dart';
import 'screens/staff/staff_navigation.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const EventifyApp());
}

class EventifyApp extends StatelessWidget {
  const EventifyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()..initSession()),
        ChangeNotifierProvider(create: (_) => PackageProvider()),
        ChangeNotifierProvider(create: (_) => CartProvider()),
      ],
      child: Consumer<AuthProvider>(
        builder: (context, auth, _) {
          Widget homeWidget;
          if (!auth.isInitialized) {
            homeWidget = const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          } else if (!auth.isAuthenticated) {
            // Mới vào app luôn thấy Trang chủ (Guest Mode), khi đặt hàng mới yêu cầu đăng nhập
            homeWidget = const CustomerNavigation();
          } else {
            switch (auth.user?.role) {
              case 'admin':
                homeWidget = const AdminNavigation();
                break;
              case 'staff':
                homeWidget = const StaffNavigation();
                break;
              default:
                homeWidget = const CustomerNavigation();
            }
          }

          return MaterialApp(
            title: 'Eventify AI',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: auth.isDarkMode ? ThemeMode.dark : ThemeMode.light,
            home: homeWidget,
          );
        },
      ),
    );
  }
}
