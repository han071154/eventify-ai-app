import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../config/format_utils.dart';
import '../../models/event_package_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/package_provider.dart';
import '../../services/payment_service.dart';
import '../../widgets/category_style.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/floating_pill_nav.dart';
import '../../widgets/package_card.dart';
import '../ai_suggest/ai_form_screen.dart';
import '../profile/order_history_screen.dart';
import '../profile/profile_screen.dart';
import 'package_detail_screen.dart';

class CustomerNavigation extends StatefulWidget {
  const CustomerNavigation({super.key});

  @override
  State<CustomerNavigation> createState() => _CustomerNavigationState();
}

class _CustomerNavigationState extends State<CustomerNavigation> {
  int _currentIndex = 0;
  int _bannerIndex = 0;
  final _searchCtrl = TextEditingController();
  final _bannerController = PageController(viewportFraction: 0.94);
  final List<EventPackageModel> _compareList = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pkgProvider = context.read<PackageProvider>();
      pkgProvider.fetchPackages();
      pkgProvider.fetchServiceItems();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _bannerController.dispose();
    super.dispose();
  }

  void _toggleCompare(EventPackageModel pkg) {
    setState(() {
      final existingIdx = _compareList.indexWhere((p) => p.id == pkg.id);
      if (existingIdx >= 0) {
        _compareList.removeAt(existingIdx);
      } else {
        if (_compareList.length >= 2) _compareList.removeAt(0);
        _compareList.add(pkg);
      }
    });
  }

  Future<void> _showNotificationsSheet() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isAuthenticated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đăng nhập để nhận thông báo tiến độ đơn hàng.')),
      );
      return;
    }

    try {
      final orders = await PaymentService().getMyOrders();
      if (!mounted) return;
      showModalBottomSheet(
        context: context,
        backgroundColor: AppTheme.creamBg,
        builder: (_) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Thông báo đơn hàng', style: AppTheme.serifTitle(fontSize: 20)),
            const SizedBox(height: 12),
            if (orders.isEmpty)
              const EmptyStateView(
                icon: Icons.notifications_none,
                title: 'Chưa có thông báo mới',
              )
            else
              ...orders.take(6).map((o) {
                final msg = switch (o.status) {
                  'deposited' => 'Đã nhận cọc 30% cho đơn #${o.orderCode} — chờ phân công ekip.',
                  'in_progress' => 'Ekip đang thực hiện bước ${o.progressStep}/5 cho đơn #${o.orderCode}.',
                  'waiting_final_payment' => 'Đơn #${o.orderCode} sẵn sàng tất toán 70% còn lại!',
                  'completed' => 'Sự kiện #${o.orderCode} đã hoàn thành! Hãy đánh giá sao.',
                  'cancelled' => 'Đơn #${o.orderCode} đã hủy.',
                  _ => 'Đơn #${o.orderCode} đang chờ thanh toán cọc.',
                };
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: AppTheme.creamYellow,
                      child: Icon(Icons.notifications_active_outlined,
                          color: AppTheme.champagneGold, size: 18),
                    ),
                    title: Text(msg, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500)),
                    subtitle: Text('${FormatUtils.dateVi(o.eventDate)} • ${o.eventLocation}'),
                  ),
                );
              }),
          ],
        ),
      );
    } catch (_) {}
  }

  void _showCompareModal() {
    if (_compareList.length < 2) return;
    final p1 = _compareList[0];
    final p2 = _compareList[1];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.creamBg,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('So sánh nhanh 2 gói', style: AppTheme.serifTitle(fontSize: 20)),
            const SizedBox(height: 16),
            Table(
              border: TableBorder.all(color: AppTheme.stoneBorder),
              children: [
                TableRow(children: [
                  const Padding(padding: EdgeInsets.all(10), child: Text('Tiêu chí', style: TextStyle(fontWeight: FontWeight.bold))),
                  Padding(padding: const EdgeInsets.all(10), child: Text(p1.name, style: const TextStyle(fontWeight: FontWeight.bold))),
                  Padding(padding: const EdgeInsets.all(10), child: Text(p2.name, style: const TextStyle(fontWeight: FontWeight.bold))),
                ]),
                TableRow(children: [
                  const Padding(padding: EdgeInsets.all(10), child: Text('Giá gốc')),
                  Padding(padding: const EdgeInsets.all(10), child: Text(FormatUtils.currency(p1.basePrice))),
                  Padding(padding: const EdgeInsets.all(10), child: Text(FormatUtils.currency(p2.basePrice))),
                ]),
                TableRow(children: [
                  const Padding(padding: EdgeInsets.all(10), child: Text('Quy mô')),
                  Padding(padding: const EdgeInsets.all(10), child: Text(p1.guestRange)),
                  Padding(padding: const EdgeInsets.all(10), child: Text(p2.guestRange)),
                ]),
                TableRow(children: [
                  const Padding(padding: EdgeInsets.all(10), child: Text('Đánh giá')),
                  Padding(padding: const EdgeInsets.all(10), child: Text('${p1.rating} ★')),
                  Padding(padding: const EdgeInsets.all(10), child: Text('${p2.rating} ★')),
                ]),
                TableRow(children: [
                  const Padding(padding: EdgeInsets.all(10), child: Text('Hạng mục')),
                  Padding(padding: const EdgeInsets.all(10), child: Text('${p1.defaultItems.length} dịch vụ')),
                  Padding(padding: const EdgeInsets.all(10), child: Text('${p2.defaultItems.length} dịch vụ')),
                ]),
              ],
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _goldGlowButton({required String label, required VoidCallback onPressed}) {
    return Container(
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
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF18181B),
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildHomeTab(context),
      const AiFormScreen(),
      OrderHistoryScreen(onExplorePackages: () => setState(() => _currentIndex = 0)),
      const ProfileScreen(),
    ];

    return Scaffold(
      backgroundColor: AppTheme.creamBg,
      body: IndexedStack(index: _currentIndex, children: pages),
      floatingActionButton: _currentIndex == 0 && _compareList.length == 2
          ? FloatingActionButton.extended(
              backgroundColor: AppTheme.charcoal,
              foregroundColor: AppTheme.champagneBright,
              onPressed: _showCompareModal,
              icon: const Icon(Icons.compare_arrows),
              label: const Text('So sánh 2 gói'),
            )
          : null,
      bottomNavigationBar: FloatingPillNav(
        currentIndex: _currentIndex,
        onTap: (idx) => setState(() => _currentIndex = idx),
        activeColor: AppTheme.champagneGold,
        items: const [
          FloatingNavItem(icon: Icons.home_outlined, activeIcon: Icons.home, label: 'Trang chủ'),
          FloatingNavItem(
            icon: Icons.auto_awesome_outlined,
            activeIcon: Icons.auto_awesome,
            label: 'AI Gợi ý',
            highlightAi: true,
          ),
          FloatingNavItem(icon: Icons.receipt_long_outlined, activeIcon: Icons.receipt_long, label: 'Đơn hàng'),
          FloatingNavItem(icon: Icons.person_outline, activeIcon: Icons.person, label: 'Cá nhân'),
        ],
      ),
    );
  }

  Widget _buildHomeTab(BuildContext context) {
    final pkgProvider = context.watch<PackageProvider>();
    final userName = context.watch<AuthProvider>().user?.fullName;
    final greetingName = FormatUtils.firstName(userName);

    final banners = [
      (
        eyebrow: 'EVENTIFY CONCIERGE AI',
        title: 'Thiết kế sự kiện riêng theo ngân sách',
        subtitle: 'AI gợi ý 2–3 gói tối ưu & xuất kịch bản timeline.',
        buttonText: 'Hỏi AI ngay',
        gradient: const LinearGradient(
          colors: [Color(0xFF1E1B4B), Color(0xFF4C1D95), Color(0xFF831843)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        onTap: () => setState(() => _currentIndex = 1),
      ),
      (
        eyebrow: 'ƯU ĐÃI MÙA CƯỚI',
        title: 'Chỉ 30% giữ lịch ekip riêng',
        subtitle: 'Tất toán 70% còn lại sau khi test âm thanh & ánh sáng.',
        buttonText: 'Khám phá',
        gradient: const LinearGradient(
          colors: [Color(0xFF4C0519), Color(0xFF9F1239), Color(0xFFBE185D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        onTap: () => pkgProvider.fetchPackages(category: 'Tiệc cưới'),
      ),
      (
        eyebrow: 'GALA & DOANH NGHIỆP',
        title: 'Setup chuẩn mực, vận hành trọn gói',
        subtitle: 'Màn hình LED P3, âm thanh Pro & MC song ngữ.',
        buttonText: 'Xem gói',
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF312E81), Color(0xFF5B21B6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        onTap: () => pkgProvider.fetchPackages(category: 'Doanh nghiệp'),
      ),
    ];

    return RefreshIndicator(
      onRefresh: () => pkgProvider.fetchPackages(search: _searchCtrl.text),
      child: CustomScrollView(
        slivers: [
          SliverAppBar(
            floating: true,
            snap: true,
            titleSpacing: 16,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Chào $greetingName 👋',
                  style: AppTheme.serifTitle(fontSize: 22),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const Text(
                  'Khám phá không gian lễ hội tinh tế',
                  style: TextStyle(fontSize: 12, color: AppTheme.warmGray),
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.notifications_none_rounded, size: 25),
                tooltip: 'Thông báo',
                onPressed: _showNotificationsSheet,
              ),
              const SizedBox(width: 6),
            ],
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText: 'Tìm tiệc cưới, sinh nhật, hội thảo...',
                    prefixIcon: const Icon(Icons.search, color: AppTheme.mutedIcon),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchCtrl.clear();
                              pkgProvider.fetchPackages(search: '');
                            },
                          )
                        : null,
                  ),
                  onSubmitted: (val) => pkgProvider.fetchPackages(search: val),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 162,
                  child: PageView.builder(
                    controller: _bannerController,
                    itemCount: banners.length,
                    onPageChanged: (i) => setState(() => _bannerIndex = i),
                    itemBuilder: (_, index) {
                      final b = banners[index];
                      return Container(
                        margin: const EdgeInsets.only(right: 10),
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          gradient: b.gradient,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Stack(
                          children: [
                            // Vệt sáng tròn mờ (Radial Glow) màu Vàng Champagne
                            Positioned(
                              top: -40,
                              right: -40,
                              child: Container(
                                width: 150,
                                height: 150,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      AppTheme.champagneBright.withValues(alpha: 0.25),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            // Họa tiết sparkle mờ 10-12%
                            Positioned(
                              top: 10,
                              right: 14,
                              child: Icon(
                                Icons.auto_awesome,
                                size: 68,
                                color: Colors.white.withValues(alpha: 0.11),
                              ),
                            ),
                            Positioned(
                              top: 66,
                              right: 78,
                              child: Icon(
                                Icons.auto_awesome,
                                size: 28,
                                color: AppTheme.champagneBright.withValues(alpha: 0.16),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    b.eyebrow,
                                    style: const TextStyle(
                                      color: AppTheme.champagneBright,
                                      fontSize: 10,
                                      letterSpacing: 1.4,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    b.title,
                                    style: AppTheme.serifTitle(fontSize: 17.5, color: Colors.white),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          b.subtitle,
                                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      _goldGlowButton(
                                        label: b.buttonText,
                                        onPressed: b.onTap,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    banners.length,
                    (i) => Container(
                      width: _bannerIndex == i ? 20 : 6,
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: _bannerIndex == i ? const Color(0xFF4C1D95) : AppTheme.stoneBorder,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Category Color-Coded Chips
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: pkgProvider.categories.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, index) {
                      final cat = pkgProvider.categories[index];
                      final selected = cat == pkgProvider.selectedCategory;
                      final catStyle = CategoryStyle.forCategory(cat);

                      return GestureDetector(
                        onTap: () => pkgProvider.fetchPackages(
                          category: cat,
                          search: _searchCtrl.text,
                        ),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(horizontal: 13),
                          decoration: BoxDecoration(
                            color: selected ? catStyle.pastel : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: selected ? catStyle.accent : AppTheme.stoneBorder,
                              width: selected ? 1.4 : 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(catStyle.icon, size: 15, color: catStyle.accent),
                              const SizedBox(width: 6),
                              Text(
                                cat,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                  color: selected ? catStyle.accent : AppTheme.charcoal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 18),
                if (pkgProvider.isLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (pkgProvider.error != null)
                  EmptyStateView(
                    icon: Icons.cloud_off_outlined,
                    title: 'Không thể tải danh sách gói',
                    subtitle: pkgProvider.error,
                    actionLabel: 'Thử lại',
                    onAction: () => pkgProvider.fetchPackages(),
                  )
                else if (pkgProvider.packages.isEmpty)
                  const EmptyStateView(
                    icon: Icons.search_off_outlined,
                    title: 'Không tìm thấy gói phù hợp',
                    subtitle: 'Thử từ khóa khác hoặc chọn danh mục Tất cả.',
                  )
                else
                  ...pkgProvider.packages.map(
                    (pkg) => PackageCard(
                      package: pkg,
                      isCompared: _compareList.any((c) => c.id == pkg.id),
                      onToggleCompare: () => _toggleCompare(pkg),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PackageDetailScreen(package: pkg),
                          ),
                        );
                      },
                    ),
                  ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
