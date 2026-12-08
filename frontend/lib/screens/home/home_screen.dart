import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../models/event_package_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/package_provider.dart';
import '../../services/payment_service.dart';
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
        builder: (_) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text('Thông báo đơn hàng',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            if (orders.isEmpty)
              const Text('Chưa có thông báo mới nào.')
            else
              ...orders.take(5).map((o) {
                final msg = switch (o.status) {
                  'confirmed' => 'Admin đã xác nhận đơn #${o.orderCode}',
                  'in_progress' => 'Ekip đang thực hiện bước ${o.progressStep}/5 cho đơn #${o.orderCode}',
                  'completed' => 'Sự kiện #${o.orderCode} đã hoàn thành! Hãy đánh giá sao.',
                  'paid' => 'Đã nhận thanh toán đơn #${o.orderCode}',
                  _ => 'Đơn #${o.orderCode} đang chờ thanh toán',
                };
                return ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.notifications_active, size: 18)),
                  title: Text(msg, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                  subtitle: Text('${o.eventDate} • ${o.eventLocation}'),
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
    final fmt = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'So sánh nhanh 2 gói sự kiện',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Table(
              border: TableBorder.all(color: Colors.grey.shade300),
              children: [
                TableRow(children: [
                  const Padding(padding: EdgeInsets.all(8), child: Text('Tiêu chí', style: TextStyle(fontWeight: FontWeight.bold))),
                  Padding(padding: const EdgeInsets.all(8), child: Text(p1.name, style: const TextStyle(fontWeight: FontWeight.bold))),
                  Padding(padding: const EdgeInsets.all(8), child: Text(p2.name, style: const TextStyle(fontWeight: FontWeight.bold))),
                ]),
                TableRow(children: [
                  const Padding(padding: EdgeInsets.all(8), child: Text('Giá gốc')),
                  Padding(padding: const EdgeInsets.all(8), child: Text(fmt.format(p1.basePrice))),
                  Padding(padding: const EdgeInsets.all(8), child: Text(fmt.format(p2.basePrice))),
                ]),
                TableRow(children: [
                  const Padding(padding: EdgeInsets.all(8), child: Text('Quy mô')),
                  Padding(padding: const EdgeInsets.all(8), child: Text(p1.guestRange)),
                  Padding(padding: const EdgeInsets.all(8), child: Text(p2.guestRange)),
                ]),
                TableRow(children: [
                  const Padding(padding: EdgeInsets.all(8), child: Text('Đánh giá')),
                  Padding(padding: const EdgeInsets.all(8), child: Text('${p1.rating} ★')),
                  Padding(padding: const EdgeInsets.all(8), child: Text('${p2.rating} ★')),
                ]),
                TableRow(children: [
                  const Padding(padding: EdgeInsets.all(8), child: Text('Hạng mục')),
                  Padding(padding: const EdgeInsets.all(8), child: Text('${p1.defaultItems.length} dịch vụ')),
                  Padding(padding: const EdgeInsets.all(8), child: Text('${p2.defaultItems.length} dịch vụ')),
                ]),
              ],
            ),
            const SizedBox(height: 16),
          ],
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
      body: IndexedStack(index: _currentIndex, children: pages),
      floatingActionButton: _currentIndex == 0 && _compareList.length == 2
          ? FloatingActionButton.extended(
              onPressed: _showCompareModal,
              icon: const Icon(Icons.compare_arrows),
              label: const Text('So sánh 2 gói'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Trang chủ'),
          NavigationDestination(icon: Icon(Icons.auto_awesome), label: 'AI Gợi ý'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: 'Đơn hàng'),
          NavigationDestination(icon: Icon(Icons.person_outline), label: 'Cá nhân'),
        ],
      ),
    );
  }

  Widget _buildHomeTab(BuildContext context) {
    final pkgProvider = context.watch<PackageProvider>();
    final userName = context.watch<AuthProvider>().user?.fullName;
    final shortName = (userName != null && userName.trim().isNotEmpty)
        ? userName.trim().split(' ').last
        : 'bạn';

    final banners = [
      (
        title: 'AI Thiết Kế Gói Sự Kiện',
        subtitle: 'Nhập ngân sách & số khách, AI gợi ý 2–3 phương án tối ưu!',
        buttonText: 'Thử ngay',
        gradient: AppTheme.customerGradient,
        onTap: () => setState(() => _currentIndex = 1),
      ),
      (
        title: 'Ưu Đãi Mùa Cưới & Tiệc',
        subtitle: 'Đặt cọc chỉ 30% giữ lịch ngay với thanh toán VietQR tự động.',
        buttonText: 'Khám phá',
        gradient: LinearGradient(colors: [Colors.pink.shade500, Colors.orange.shade400]),
        onTap: () => pkgProvider.fetchPackages(category: 'Tiệc cưới'),
      ),
      (
        title: 'Hội Thảo & Year End Party',
        subtitle: 'Âm thanh Pro, màn hình LED P3 và MC song ngữ chuyên nghiệp.',
        buttonText: 'Xem gói',
        gradient: AppTheme.staffGradient,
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
            title: Text('Chào $shortName 👋'),
            actions: [
              IconButton(
                icon: const Icon(Icons.notifications_none_rounded),
                tooltip: 'Thông báo',
                onPressed: _showNotificationsSheet,
              ),
              const SizedBox(width: 4),
            ],
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText: 'Tìm gói tiệc cưới, sinh nhật, hội thảo...',
                    prefixIcon: const Icon(Icons.search),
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
                  height: 144,
                  child: PageView.builder(
                    controller: _bannerController,
                    itemCount: banners.length,
                    onPageChanged: (i) => setState(() => _bannerIndex = i),
                    itemBuilder: (_, index) {
                      final b = banners[index];
                      return Container(
                        margin: const EdgeInsets.only(right: 10),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: b.gradient,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    b.title,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    b.subtitle,
                                    style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppTheme.goldAccent,
                                foregroundColor: Colors.black87,
                              ),
                              onPressed: b.onTap,
                              child: Text(b.buttonText),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    banners.length,
                    (i) => Container(
                      width: _bannerIndex == i ? 18 : 7,
                      height: 7,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: _bannerIndex == i
                            ? Theme.of(context).colorScheme.primary
                            : Colors.grey.shade400,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: pkgProvider.categories.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, index) {
                      final cat = pkgProvider.categories[index];
                      final selected = cat == pkgProvider.selectedCategory;
                      return ChoiceChip(
                        label: Text(cat),
                        selected: selected,
                        onSelected: (_) => pkgProvider.fetchPackages(
                          category: cat,
                          search: _searchCtrl.text,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
                if (pkgProvider.isLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (pkgProvider.error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text(pkgProvider.error!)),
                  )
                else if (pkgProvider.packages.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: Text('Không tìm thấy gói sự kiện phù hợp.')),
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
