// lib/screens/analytics_screen.dart - FINAL FIX FOR OVERFLOW
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:iconsax/iconsax.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> with SingleTickerProviderStateMixin {
  final _supabase = Supabase.instance.client;
  final List<String> _timePeriods = ['Today', 'Week', 'Month', 'Quarter', 'Year'];
  String _selectedPeriod = 'Month';
  late TabController _tabController;
  bool _isLoading = true;

  // Analytics Data
  double _totalRevenue = 0.0;
  double _totalPlatformFee = 0.0;
  int _totalBookings = 0;
  int _completedBookings = 0;
  int _pendingBookings = 0;
  int _cancelledBookings = 0;
  int _totalProviders = 0;
  int _verifiedProviders = 0;
  int _pendingVerifications = 0;
  int _totalCustomers = 0;
  double _averageBookingValue = 0.0;
  double _completionRate = 0.0;
  double _cancellationRate = 0.0;
  double _customerSatisfaction = 0.0;

  // Time Series Data
  List<RevenueData> _revenueData = [];
  List<BookingData> _bookingData = [];
  List<CategoryData> _categoryData = [];
  List<ProviderPerformance> _topProviders = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadAnalyticsData();
  }

  Future<void> _loadAnalyticsData() async {
    setState(() => _isLoading = true);

    try {
      final periodStart = _getPeriodStartDate();

      await Future.wait([
        _loadRevenueData(periodStart),
        _loadBookingStats(periodStart),
        _loadUserStats(),
        _loadCategoryData(periodStart),
        _loadTimeSeriesData(periodStart),
        _loadTopProviders(periodStart),
      ]);
    } catch (e) {
      print('Error loading analytics: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  DateTime _getPeriodStartDate() {
    final now = DateTime.now();
    switch (_selectedPeriod) {
      case 'Today':
        return DateTime(now.year, now.month, now.day);
      case 'Week':
        return now.subtract(const Duration(days: 7));
      case 'Month':
        return DateTime(now.year, now.month - 1, now.day);
      case 'Quarter':
        return DateTime(now.year, now.month - 3, now.day);
      case 'Year':
        return DateTime(now.year - 1, now.month, now.day);
      default:
        return now.subtract(const Duration(days: 30));
    }
  }

  Future<void> _loadRevenueData(DateTime periodStart) async {
    try {
      final bookingsResponse = await _supabase
          .from('bookings')
          .select('total_price, platform_fee')
          .gte('created_at', periodStart.toIso8601String())
          .eq('status', 'completed');

      double revenue = 0.0;
      double platformFee = 0.0;

      for (var booking in bookingsResponse) {
        revenue += (booking['total_price'] ?? 0.0).toDouble();
        platformFee += (booking['platform_fee'] ?? 0.0).toDouble();
      }

      setState(() {
        _totalRevenue = revenue;
        _totalPlatformFee = platformFee;
      });
    } catch (e) {
      print('Error loading revenue data: $e');
    }
  }

  Future<void> _loadBookingStats(DateTime periodStart) async {
    try {
      final bookingsResponse = await _supabase
          .from('bookings')
          .select('status, total_price')
          .gte('created_at', periodStart.toIso8601String());

      int total = 0;
      int completed = 0;
      int pending = 0;
      int cancelled = 0;
      double totalValue = 0.0;

      for (var booking in bookingsResponse) {
        total++;
        final status = booking['status'] as String?;
        final price = (booking['total_price'] ?? 0.0).toDouble();

        totalValue += price;

        switch (status) {
          case 'completed':
            completed++;
            break;
          case 'pending':
          case 'accepted':
          case 'enroute':
          case 'arrived':
          case 'in_progress':
            pending++;
            break;
          case 'cancelled':
          case 'rejected':
            cancelled++;
            break;
        }
      }

      final reviewsResponse = await _supabase
          .from('reviews')
          .select('rating')
          .gte('created_at', periodStart.toIso8601String());

      double totalRating = 0.0;
      int reviewCount = 0;

      for (var review in reviewsResponse) {
        final rating = review['rating'] as int?;
        if (rating != null) {
          totalRating += rating.toDouble();
          reviewCount++;
        }
      }

      setState(() {
        _totalBookings = total;
        _completedBookings = completed;
        _pendingBookings = pending;
        _cancelledBookings = cancelled;
        _averageBookingValue = total > 0 ? totalValue / total : 0.0;
        _completionRate = total > 0 ? (completed / total) * 100 : 0.0;
        _cancellationRate = total > 0 ? (cancelled / total) * 100 : 0.0;
        _customerSatisfaction = reviewCount > 0 ? (totalRating / reviewCount) : 0.0;
      });
    } catch (e) {
      print('Error loading booking stats: $e');
    }
  }

  Future<void> _loadUserStats() async {
    try {
      final providersResponse = await _supabase
          .from('service_providers')
          .select('verification_status');

      int totalProviders = 0;
      int verifiedProviders = 0;
      int pendingVerifications = 0;

      for (var provider in providersResponse) {
        totalProviders++;
        final status = provider['verification_status'] as String?;
        if (status == 'verified') {
          verifiedProviders++;
        } else if (status == 'pending' || status == 'submitted') {
          pendingVerifications++;
        }
      }

      final customersResponse = await _supabase
          .from('users')
          .select('user_type')
          .eq('user_type', 'customer')
          .count();

      final totalCustomers = customersResponse.count;

      setState(() {
        _totalProviders = totalProviders;
        _verifiedProviders = verifiedProviders;
        _pendingVerifications = pendingVerifications;
        _totalCustomers = totalCustomers;
      });
    } catch (e) {
      print('Error loading user stats: $e');
    }
  }

  Future<void> _loadCategoryData(DateTime periodStart) async {
    try {
      final bookingsResponse = await _supabase
          .from('bookings')
          .select('category_id, total_price')
          .gte('created_at', periodStart.toIso8601String())
          .eq('status', 'completed');

      final Map<String, CategoryData> categoryMap = {};

      for (var booking in bookingsResponse) {
        final categoryId = booking['category_id'] as String? ?? 'unknown';
        final price = (booking['total_price'] ?? 0.0).toDouble();

        String categoryName = 'Unknown';
        try {
          final category = await _supabase
              .from('service_categories')
              .select('name')
              .eq('id', categoryId)
              .maybeSingle();
          categoryName = category?['name'] ?? 'Unknown';
        } catch (_) {}

        if (!categoryMap.containsKey(categoryId)) {
          categoryMap[categoryId] = CategoryData(
            name: categoryName,
            bookings: 0,
            revenue: 0.0,
          );
        }

        final current = categoryMap[categoryId]!;
        categoryMap[categoryId] = CategoryData(
          name: categoryName,
          bookings: current.bookings + 1,
          revenue: current.revenue + price,
        );
      }

      setState(() {
        _categoryData = categoryMap.values.toList()
          ..sort((a, b) => b.revenue.compareTo(a.revenue));
      });
    } catch (e) {
      print('Error loading category data: $e');
    }
  }

  Future<void> _loadTimeSeriesData(DateTime periodStart) async {
    try {
      final response = await _supabase
          .from('bookings')
          .select('created_at, total_price, status')
          .gte('created_at', periodStart.toIso8601String())
          .order('created_at', ascending: true);

      final Map<String, DailyData> dailyData = {};

      for (var booking in response) {
        final date = DateTime.parse(booking['created_at'] as String);
        final dateKey = DateFormat('MMM d').format(date);
        final price = (booking['total_price'] ?? 0.0).toDouble();
        final status = booking['status'] as String? ?? '';

        if (!dailyData.containsKey(dateKey)) {
          dailyData[dateKey] = DailyData(
            date: dateKey,
            revenue: 0.0,
            bookings: 0,
          );
        }

        final current = dailyData[dateKey]!;
        dailyData[dateKey] = DailyData(
          date: dateKey,
          revenue: current.revenue + (status == 'completed' ? price : 0.0),
          bookings: current.bookings + 1,
        );
      }

      final revenueList = <RevenueData>[];
      final bookingList = <BookingData>[];

      dailyData.forEach((date, data) {
        revenueList.add(RevenueData(date: date, revenue: data.revenue));
        bookingList.add(BookingData(date: date, bookings: data.bookings));
      });

      setState(() {
        _revenueData = revenueList;
        _bookingData = bookingList;
      });
    } catch (e) {
      print('Error loading time series data: $e');
    }
  }

  Future<void> _loadTopProviders(DateTime periodStart) async {
    try {
      final response = await _supabase
          .from('bookings')
          .select('provider_id, total_price')
          .gte('created_at', periodStart.toIso8601String())
          .eq('status', 'completed');

      final Map<String, ProviderPerformance> providerMap = {};

      for (var booking in response) {
        final providerId = booking['provider_id'] as String?;
        final price = (booking['total_price'] ?? 0.0).toDouble();

        if (providerId != null) {
          if (!providerMap.containsKey(providerId)) {
            String providerName = 'Unknown';
            try {
              final user = await _supabase
                  .from('users')
                  .select('full_name')
                  .eq('id', providerId)
                  .maybeSingle();
              providerName = user?['full_name'] ?? 'Unknown';
            } catch (_) {}

            providerMap[providerId] = ProviderPerformance(
              name: providerName,
              revenue: 0.0,
              jobs: 0,
              rating: 4.5,
            );
          }

          final current = providerMap[providerId]!;
          providerMap[providerId] = ProviderPerformance(
            name: current.name,
            revenue: current.revenue + price,
            jobs: current.jobs + 1,
            rating: current.rating,
          );
        }
      }

      setState(() {
        _topProviders = providerMap.values.toList()
          ..sort((a, b) => b.revenue.compareTo(a.revenue));

        if (_topProviders.length > 5) {
          _topProviders = _topProviders.sublist(0, 5);
        }
      });
    } catch (e) {
      print('Error loading top providers: $e');
    }
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    String? subtitle,
    bool isCurrency = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const Spacer(),
              if (subtitle != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      color: Colors.green,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            isCurrency ? 'N\$$value' : value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1A1A1A),
              height: 1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required Color color,
    bool isPercentage = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 10,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Text(
                isPercentage ? '$value%' : value,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
              const Spacer(),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChartCard({
    required String title,
    required Widget chart,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1A1A1A),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 160, // Reduced from 200
            child: chart,
          ),
        ],
      ),
    );
  }

  Widget _buildRevenueChart() {
    if (_revenueData.isEmpty) {
      return const Center(
        child: Text(
          'No revenue data',
          style: TextStyle(color: Colors.grey, fontSize: 12),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(8),
      child: CustomPaint(
        painter: _RevenueChartPainter(_revenueData),
      ),
    );
  }

  Widget _buildBookingsChart() {
    if (_bookingData.isEmpty) {
      return const Center(
        child: Text(
          'No booking data',
          style: TextStyle(color: Colors.grey, fontSize: 12),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(8),
      child: CustomPaint(
        painter: _BookingsChartPainter(_bookingData),
      ),
    );
  }

  Widget _buildCategoryChart() {
    if (_categoryData.isEmpty) {
      return const Center(
        child: Text(
          'No category data',
          style: TextStyle(color: Colors.grey, fontSize: 12),
        ),
      );
    }

    return Center(
      child: SizedBox(
        width: 160,
        height: 160,
        child: CustomPaint(
          painter: _CategoryChartPainter(_categoryData),
        ),
      ),
    );
  }

  Widget _buildProviderList() {
    if (_topProviders.isEmpty) {
      return const Center(
        child: Text(
          'No provider data',
          style: TextStyle(color: Colors.grey, fontSize: 12),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _topProviders.length,
      itemBuilder: (context, index) {
        final provider = _topProviders[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.grey.shade100),
          ),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: const Color(0xFF0A5C36).withOpacity(0.1),
                radius: 16,
                child: Text(
                  provider.name.substring(0, 1).toUpperCase(),
                  style: const TextStyle(
                    color: Color(0xFF0A5C36),
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      provider.name,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${provider.jobs} jobs • N\$${provider.revenue.toStringAsFixed(0)}',
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  const Icon(Icons.star, size: 12, color: Colors.amber),
                  const SizedBox(width: 2),
                  Text(
                    provider.rating.toStringAsFixed(1),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLoadingScreen() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: Color(0xFF0A5C36)),
          const SizedBox(height: 16),
          Text(
            'Loading Analytics...',
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Analytics',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: false,
        actions: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(16),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedPeriod,
                icon: const Icon(Iconsax.arrow_down_1, size: 14),
                onChanged: (String? newValue) {
                  if (newValue != null) {
                    setState(() => _selectedPeriod = newValue);
                    _loadAnalyticsData();
                  }
                },
                items: _timePeriods.map((String period) {
                  return DropdownMenuItem<String>(
                    value: period,
                    child: Text(
                      period,
                      style: const TextStyle(fontSize: 12),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            icon: const Icon(Iconsax.refresh, size: 20),
            onPressed: _loadAnalyticsData,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: const Color(0xFF0A5C36),
          unselectedLabelColor: Colors.grey,
          indicatorColor: const Color(0xFF0A5C36),
          labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          unselectedLabelStyle: const TextStyle(fontSize: 12),
          tabs: const [
            Tab(text: 'Overview'),
            Tab(text: 'Revenue'),
            Tab(text: 'Bookings'),
            Tab(text: 'Providers'),
          ],
        ),
      ),
      body: _isLoading
          ? _buildLoadingScreen()
          : TabBarView(
        controller: _tabController,
        children: [
          // Overview Tab - COMPACT VERSION
          SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Key Metrics - COMPACT
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  childAspectRatio: 1.1,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  children: [
                    _buildStatCard(
                      title: 'Total Revenue',
                      value: _totalRevenue.toStringAsFixed(0),
                      icon: Iconsax.wallet_3,
                      color: Colors.green,
                      isCurrency: true,
                    ),
                    _buildStatCard(
                      title: 'Platform Fee',
                      value: _totalPlatformFee.toStringAsFixed(0),
                      icon: Iconsax.money_recive,
                      color: Colors.blue,
                      isCurrency: true,
                    ),
                    _buildStatCard(
                      title: 'Total Bookings',
                      value: _totalBookings.toString(),
                      icon: Iconsax.calendar_tick,
                      color: Colors.purple,
                    ),
                    _buildStatCard(
                      title: 'Active Providers',
                      value: _verifiedProviders.toString(),
                      icon: Iconsax.people,
                      color: Colors.orange,
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Performance Metrics - COMPACT
                const Text(
                  'Performance',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1A1A1A),
                  ),
                ),
                const SizedBox(height: 8),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  childAspectRatio: 2.5,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  children: [
                    _buildMetricCard(
                      title: 'Completion Rate',
                      value: _completionRate.toStringAsFixed(1),
                      color: Colors.green,
                      isPercentage: true,
                    ),
                    _buildMetricCard(
                      title: 'Avg. Value',
                      value: _averageBookingValue.toStringAsFixed(0),
                      color: Colors.blue,
                      isPercentage: false,
                    ),
                    _buildMetricCard(
                      title: 'Cancellation',
                      value: _cancellationRate.toStringAsFixed(1),
                      color: Colors.red,
                      isPercentage: true,
                    ),
                    _buildMetricCard(
                      title: 'Satisfaction',
                      value: _customerSatisfaction.toStringAsFixed(1),
                      color: Colors.amber,
                      isPercentage: false,
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Charts - COMPACT
                _buildChartCard(
                  title: 'Revenue Trend',
                  chart: _buildRevenueChart(),
                ),
                const SizedBox(height: 12),
                _buildChartCard(
                  title: 'Bookings Trend',
                  chart: _buildBookingsChart(),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),

          // Revenue Tab
          SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildChartCard(
                  title: 'Revenue by Category',
                  chart: _buildCategoryChart(),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Revenue Breakdown',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ..._categoryData.map((category) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  category.name,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              Text(
                                'N\$${category.revenue.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0A5C36),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '(${category.bookings})',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),

          // Bookings Tab
          SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  childAspectRatio: 1.1,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  children: [
                    _buildStatCard(
                      title: 'Completed',
                      value: _completedBookings.toString(),
                      icon: Iconsax.tick_circle,
                      color: Colors.green,
                      subtitle: '${_completionRate.toStringAsFixed(1)}%',
                    ),
                    _buildStatCard(
                      title: 'Pending',
                      value: _pendingBookings.toString(),
                      icon: Iconsax.clock,
                      color: Colors.orange,
                    ),
                    _buildStatCard(
                      title: 'Cancelled',
                      value: _cancelledBookings.toString(),
                      icon: Iconsax.close_circle,
                      color: Colors.red,
                      subtitle: '${_cancellationRate.toStringAsFixed(1)}%',
                    ),
                    _buildStatCard(
                      title: 'Avg. Value',
                      value: _averageBookingValue.toStringAsFixed(0),
                      icon: Iconsax.money,
                      color: Colors.blue,
                      isCurrency: true,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _buildChartCard(
                  title: 'Bookings Timeline',
                  chart: _buildBookingsChart(),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),

          // Providers Tab
          SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  childAspectRatio: 1.1,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  children: [
                    _buildStatCard(
                      title: 'Total Providers',
                      value: _totalProviders.toString(),
                      icon: Iconsax.people,
                      color: Colors.blue,
                    ),
                    _buildStatCard(
                      title: 'Verified',
                      value: _verifiedProviders.toString(),
                      icon: Iconsax.verify,
                      color: Colors.green,
                      subtitle: _totalProviders > 0
                          ? '${((_verifiedProviders / _totalProviders) * 100).toStringAsFixed(1)}%'
                          : '0%',
                    ),
                    _buildStatCard(
                      title: 'Pending',
                      value: _pendingVerifications.toString(),
                      icon: Iconsax.clock,
                      color: Colors.orange,
                    ),
                    _buildStatCard(
                      title: 'Customers',
                      value: _totalCustomers.toString(),
                      icon: Iconsax.profile_2user,
                      color: Colors.purple,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Top Providers',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 180,
                        child: _buildProviderList(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }
}

// Custom Painters (same as before, but more compact)
class _RevenueChartPainter extends CustomPainter {
  final List<RevenueData> data;

  _RevenueChartPainter(this.data);

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    final paint = Paint()
      ..color = const Color(0xFF0A5C36)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    final dotPaint = Paint()
      ..color = const Color(0xFF0A5C36)
      ..style = PaintingStyle.fill;

    final maxRevenue = data.map((d) => d.revenue).reduce((a, b) => a > b ? a : b);
    final xStep = size.width / (data.length - 1);
    final yScale = size.height / maxRevenue;

    final path = Path();
    for (int i = 0; i < data.length; i++) {
      final x = i * xStep;
      final y = size.height - (data[i].revenue * yScale);

      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }

      canvas.drawCircle(Offset(x, y), 2.5, dotPaint);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class _BookingsChartPainter extends CustomPainter {
  final List<BookingData> data;

  _BookingsChartPainter(this.data);

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    final paint = Paint()
      ..color = const Color(0xFF0A5C36)
      ..style = PaintingStyle.fill;

    final maxBookings = data.map((d) => d.bookings.toDouble()).reduce((a, b) => a > b ? a : b);
    final barWidth = size.width / data.length * 0.5;
    final xStep = size.width / data.length;
    final yScale = size.height / maxBookings;

    for (int i = 0; i < data.length; i++) {
      final x = i * xStep + (xStep - barWidth) / 2;
      final barHeight = data[i].bookings * yScale;
      final y = size.height - barHeight;

      final rect = Rect.fromLTWH(x, y, barWidth, barHeight);
      canvas.drawRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class _CategoryChartPainter extends CustomPainter {
  final List<CategoryData> data;

  _CategoryChartPainter(this.data);

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    final colors = [
      const Color(0xFF0A5C36),
      const Color(0xFF1E88E5),
      const Color(0xFFFF6B35),
      const Color(0xFF6F42C1),
      const Color(0xFF20C997),
      const Color(0xFF28A745),
    ];

    final total = data.fold(0.0, (sum, item) => sum + item.revenue);

    double startAngle = -90 * (3.14159 / 180);
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    for (int i = 0; i < data.length; i++) {
      final sweepAngle = (data[i].revenue / total) * 2 * 3.14159;

      final paint = Paint()
        ..color = colors[i % colors.length]
        ..style = PaintingStyle.fill;

      final path = Path()
        ..moveTo(center.dx, center.dy)
        ..arcTo(
          Rect.fromCircle(center: center, radius: radius),
          startAngle,
          sweepAngle,
          false,
        )
        ..close();

      canvas.drawPath(path, paint);
      startAngle += sweepAngle;
    }

    final centerPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, radius * 0.5, centerPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// Data Models (same as before)
class RevenueData {
  final String date;
  final double revenue;

  RevenueData({required this.date, required this.revenue});
}

class BookingData {
  final String date;
  final int bookings;

  BookingData({required this.date, required this.bookings});
}

class CategoryData {
  final String name;
  final int bookings;
  final double revenue;

  CategoryData({
    required this.name,
    required this.bookings,
    required this.revenue,
  });
}

class ProviderPerformance {
  final String name;
  final double revenue;
  final int jobs;
  final double rating;

  ProviderPerformance({
    required this.name,
    required this.revenue,
    required this.jobs,
    required this.rating,
  });
}

class DailyData {
  final String date;
  final double revenue;
  final int bookings;

  DailyData({
    required this.date,
    required this.revenue,
    required this.bookings,
  });
}