import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/package_provider.dart';
import '../../widgets/package_card.dart';
import '../ai_suggest/ai_form_screen.dart';
import '../profile/order_history_screen.dart';
import '../profile/profile_screen.dart';
import 'package_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  int _bannerIndex = 0;
  final _searchCtrl = TextEditingController();
  final _bannerController = PageController(viewportFraction: 0.94);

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

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildHomeTab(context),
      const AiFormScreen(),
      const OrderHistoryScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: pages),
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
    final banners = [
      (
        title: 'AI Thiết Kế Gói Sự Kiện',
        subtitle: 'Nhập ngân sách & số khách, AI gợi ý 2–3 phương án tối ưu!',
        buttonText: 'Thử ngay',
        colors: [Theme.of(context).colorScheme.primary, Colors.deepPurple.shade400],
        onTap: () => setState(() => _currentIndex = 1),
      ),
      (
        title: 'Ưu Đãi Mùa Cưới & Tiệc',
        subtitle: 'Đặt cọc chỉ 30% giữ lịch ngay với thanh toán VietQR tự động.',
        buttonText: 'Khám phá',
        colors: [Colors.pink.shade500, Colors.orange.shade400],
        onTap: () => pkgProvider.fetchPackages(category: 'Tiệc cưới'),
      ),
      (
        title: 'Hội Thảo & Year End Party',
        subtitle: 'Âm thanh Pro, màn hình LED P3 và MC song ngữ chuyên nghiệp.',
        buttonText: 'Xem gói',
        colors: [Colors.teal.shade600, Colors.indigo.shade500],
        onTap: () => pkgProvider.fetchPackages(category: 'Doanh nghiệp'),
      ),
    ];

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () => pkgProvider.fetchPackages(search: _searchCtrl.text),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Eventify AI',
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                    Text('Chọn gói sự kiện hoặc nhờ AI tư vấn'),
                  ],
                ),
                IconButton.filledTonal(
                  onPressed: () => setState(() => _currentIndex = 1),
                  icon: const Icon(Icons.auto_awesome),
                  tooltip: 'AI Gợi ý gói',
                ),
              ],
            ),
            const SizedBox(height: 14),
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
            // Banner Slider
            SizedBox(
              height: 148,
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
                      gradient: LinearGradient(colors: b.colors),
                      borderRadius: BorderRadius.circular(16),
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
                                style: const TextStyle(color: Colors.white70, fontSize: 13),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.amber,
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
          ],
        ),
      ),
    );
  }
}
