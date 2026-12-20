import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../config/format_utils.dart';
import '../../providers/auth_provider.dart';
import '../../services/payment_service.dart';
import '../../widgets/empty_state_view.dart';
import '../auth/login_screen.dart';
import '../home/package_detail_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _showEditProfileDialog(BuildContext context, AuthProvider auth) async {
    final nameCtrl = TextEditingController(
      text: FormatUtils.capitalizeWords(auth.user?.fullName),
    );
    final phoneCtrl = TextEditingController(text: auth.user?.phone ?? '');
    String? pickedAvatarPath;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Cập nhật thông tin'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Họ và tên')),
              const SizedBox(height: 12),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Số điện thoại'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.photo_camera_outlined),
                label: Text(pickedAvatarPath == null ? 'Chọn ảnh đại diện' : 'Đã chọn ảnh mới'),
                onPressed: () async {
                  final file = await ImagePicker().pickImage(source: ImageSource.gallery);
                  if (file != null) setDialogState(() => pickedAvatarPath = file.path);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
            FilledButton(
              onPressed: () async {
                final ok = await auth.updateProfile(
                  fullName: FormatUtils.capitalizeWords(nameCtrl.text.trim()),
                  phone: phoneCtrl.text.trim(),
                  avatarPath: pickedAvatarPath,
                );
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(ok ? 'Cập nhật hồ sơ thành công' : (auth.error ?? 'Lỗi'))),
                  );
                }
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showMyVouchers(BuildContext context) async {
    final vouchers = await PaymentService().getActiveVouchers();
    if (!context.mounted) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.creamBg,
      builder: (_) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Mã giảm giá của tôi', style: AppTheme.serifTitle(fontSize: 19)),
          const SizedBox(height: 12),
          if (vouchers.isEmpty)
            const EmptyStateView(
              icon: Icons.confirmation_number_outlined,
              title: 'Chưa có mã giảm giá',
            )
          else
            ...vouchers.map(
              (v) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: const Icon(Icons.confirmation_number_outlined, color: AppTheme.champagneGold),
                  title: Text(v.code, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('Giảm ${v.discountPercent}% (tối đa ${FormatUtils.currency(v.maxDiscount)})'),
                  trailing: TextButton(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: v.code));
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Đã sao chép mã ${v.code}')),
                      );
                    },
                    child: const Text('Sao chép'),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _showMyFavorites(BuildContext context) async {
    final favs = await PaymentService().getMyFavorites();
    if (!context.mounted) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.creamBg,
      builder: (_) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Gói đã lưu (Yêu thích)', style: AppTheme.serifTitle(fontSize: 19)),
          const SizedBox(height: 12),
          if (favs.isEmpty)
            const EmptyStateView(
              icon: Icons.favorite_border,
              title: 'Chưa lưu gói nào',
            )
          else
            ...favs.map(
              (pkg) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: const Icon(Icons.favorite, color: Colors.redAccent),
                  title: Text(pkg.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(FormatUtils.currency(pkg.basePrice)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => PackageDetailScreen(package: pkg)),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;

    if (!auth.isAuthenticated) {
      return Scaffold(
        appBar: AppBar(title: const Text('Tài khoản')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF18181B), Color(0xFF4C0519)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: AppTheme.champagneGold.withValues(alpha: 0.28),
                  width: 1.2,
                ),
              ),
              child: Column(
                children: [
                  const CircleAvatar(
                    radius: 34,
                    backgroundColor: Colors.white12,
                    child: Icon(Icons.person_outline, size: 36, color: AppTheme.champagneBright),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Chào mừng đến Eventify AI',
                    style: AppTheme.serifTitle(fontSize: 20, color: Colors.white),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Đăng nhập để đặt dịch vụ, lưu gói yêu thích và nhận ưu đãi Voucher.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x40F59E0B),
                          blurRadius: 12,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const LoginScreen(popOnSuccess: true)),
                          );
                        },
                        child: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 14),
                          child: Center(
                            child: Text(
                              'Đăng nhập / Đăng ký',
                              style: TextStyle(
                                color: Color(0xFF18181B),
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: SwitchListTile(
                secondary: const Icon(Icons.dark_mode_outlined),
                title: const Text('Chế độ tối (Dark Mode)'),
                value: auth.isDarkMode,
                onChanged: (_) => auth.toggleTheme(),
              ),
            ),
          ],
        ),
      );
    }

    final displayName = FormatUtils.capitalizeWords(user?.fullName);

    return Scaffold(
      appBar: AppBar(title: const Text('Tài khoản')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppTheme.editorialDarkGradient,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundImage: (user?.avatarUrl != null && user!.avatarUrl!.isNotEmpty)
                      ? NetworkImage(user.avatarUrl!)
                      : null,
                  backgroundColor: Colors.white12,
                  child: (user?.avatarUrl == null || user!.avatarUrl!.isEmpty)
                      ? Text(
                          displayName.isNotEmpty ? displayName[0] : 'U',
                          style: AppTheme.serifTitle(fontSize: 22, color: AppTheme.champagneBright),
                        )
                      : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName.isNotEmpty ? displayName : 'Khách hàng',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.serifTitle(fontSize: 18, color: Colors.white),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user?.email ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.champagneGold.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    user?.role ?? 'customer',
                    style: const TextStyle(
                      color: AppTheme.champagneBright,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text('Cập nhật thông tin cá nhân'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showEditProfileDialog(context, auth),
                ),
                const Divider(height: 1, color: AppTheme.stoneBorder),
                ListTile(
                  leading: const Icon(Icons.confirmation_number_outlined, color: AppTheme.champagneGold),
                  title: const Text('Mã giảm giá của tôi'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showMyVouchers(context),
                ),
                const Divider(height: 1, color: AppTheme.stoneBorder),
                ListTile(
                  leading: const Icon(Icons.favorite_border, color: Colors.redAccent),
                  title: const Text('Gói đã lưu (Yêu thích)'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showMyFavorites(context),
                ),
                const Divider(height: 1, color: AppTheme.stoneBorder),
                SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_outlined),
                  title: const Text('Chế độ tối (Dark Mode)'),
                  value: auth.isDarkMode,
                  onChanged: (_) => auth.toggleTheme(),
                ),
                const Divider(height: 1, color: AppTheme.stoneBorder),
                ListTile(
                  leading: const Icon(Icons.logout, color: Color(0xFFDC2626)),
                  title: const Text(
                    'Đăng xuất',
                    style: TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.w600),
                  ),
                  onTap: () => auth.logout(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
