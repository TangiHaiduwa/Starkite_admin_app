// lib/screens/admin_dashboard.dart - WITH PROPER NAVIGATION
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'provider_verification_screen.dart';
import 'job_management_screen.dart';
import 'analytics_screen.dart';
import 'settings_screen.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  final _supabase = Supabase.instance.client;
  int _currentIndex = 0;
  bool _isLoading = true;

  // Dashboard statistics
  int _pendingVerifications = 0;
  int _totalProviders = 0;
  int _activeJobs = 0;
  double _todayRevenue = 0.0;
  int _totalCustomers = 0;
  int _completedJobs = 0;
  double _weeklyRevenue = 0.0;

  List<Map<String, dynamic>> _pendingProviders = [];
  List<Map<String, dynamic>> _recentJobs = [];

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    try {
      // Simulate API delay for smooth UI
      await Future.delayed(const Duration(milliseconds: 500));

      // Get pending verifications
      final pendingResponse = await _supabase
          .from('service_providers')
          .select('id, submitted_at, business_name, users!inner(full_name, email)')
          .eq('verification_status', 'submitted')
          .order('submitted_at', ascending: false)
          .limit(5);

      // Get total providers
      final providersResponse = await _supabase
          .from('service_providers')
          .select('id')
          .count();

      // Get active jobs
      final activeJobsResponse = await _supabase
          .from('bookings')
          .select('id')
          .inFilter('status', ['accepted', 'enroute', 'arrived', 'in_progress'])
          .count();

      // Get completed jobs
      final completedJobsResponse = await _supabase
          .from('bookings')
          .select('id')
          .eq('status', 'completed')
          .count();

      // Get today's revenue
      final todayStart = DateTime.now().toUtc();
      final todayEnd = todayStart.add(const Duration(days: 1));
      final revenueResponse = await _supabase
          .from('bookings')
          .select('platform_fee')
          .gte('created_at', todayStart.toIso8601String())
          .lt('created_at', todayEnd.toIso8601String())
          .eq('status', 'completed');

      // Get weekly revenue
      final weekStart = todayStart.subtract(const Duration(days: 7));
      final weeklyRevenueResponse = await _supabase
          .from('bookings')
          .select('platform_fee')
          .gte('created_at', weekStart.toIso8601String())
          .eq('status', 'completed');

      // Get total customers
      final customersResponse = await _supabase
          .from('users')
          .select('id')
          .eq('user_type', 'customer')
          .count();

      // Get recent jobs
      final recentJobsResponse = await _supabase
          .from('bookings')
          .select('*, service_categories(name), users!inner(full_name)')
          .order('created_at', ascending: false)
          .limit(5);

      // Calculate totals
      double todayTotal = 0;
      for (var booking in revenueResponse) {
        todayTotal += (booking['platform_fee'] ?? 0.0) as double;
      }

      double weeklyTotal = 0;
      for (var booking in weeklyRevenueResponse) {
        weeklyTotal += (booking['platform_fee'] ?? 0.0) as double;
      }

      setState(() {
        _pendingProviders = List<Map<String, dynamic>>.from(pendingResponse);
        _pendingVerifications = pendingResponse.length;
        _totalProviders = providersResponse.count;
        _activeJobs = activeJobsResponse.count;
        _completedJobs = completedJobsResponse.count;
        _todayRevenue = todayTotal;
        _weeklyRevenue = weeklyTotal;
        _totalCustomers = customersResponse.count;
        _recentJobs = List<Map<String, dynamic>>.from(recentJobsResponse);
        _isLoading = false;
      });
    } catch (e) {
      print('Error loading dashboard data: $e');
      setState(() => _isLoading = false);
    }
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    bool isCurrency = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '+12%',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            isCurrency ? 'N\$$value' : value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1A1A1A),
              height: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickAction({
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade100),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade800,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProviderCard(Map<String, dynamic> provider) {
    final fullName = provider['users']?['full_name'] ?? 'Unknown';
    final email = provider['users']?['email'] ?? 'No email';
    final businessName = provider['business_name'] ?? 'Individual';

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const ProviderVerificationScreen(),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade100),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFF0A5C36).withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.person_outline,
                color: Color(0xFF0A5C36),
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    fullName,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1A1A1A),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    email,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    businessName,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.orange.shade700,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'PENDING',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: Colors.orange,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildJobCard(Map<String, dynamic> job) {
    final serviceName = job['service_categories']?['name'] ?? 'Service';
    final customerName = job['users']?['full_name'] ?? 'Customer';
    final amount = (job['total_price'] ?? 0.0) as double;
    final status = job['status'] as String;

    Color statusColor;
    String statusText;

    switch (status) {
      case 'completed':
        statusColor = Colors.green;
        statusText = 'Completed';
        break;
      case 'in_progress':
        statusColor = Colors.blue;
        statusText = 'In Progress';
        break;
      case 'accepted':
        statusColor = Colors.orange;
        statusText = 'Accepted';
        break;
      default:
        statusColor = Colors.grey;
        statusText = status;
    }

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const JobManagementScreen(),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade100),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFF0A5C36).withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.work_outline,
                color: Color(0xFF0A5C36),
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    serviceName,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1A1A1A),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    customerName,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text(
                        'N\$${amount.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0A5C36),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          statusText.toUpperCase(),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeeklyStat({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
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
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1A1A1A),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: TextStyle(
              fontSize: 10,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  // Navigation methods
  void _navigateToPage(int index) {
    switch (index) {
      case 0:
      // Dashboard - already here
        break;
      case 1:
      // Providers
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const ProviderVerificationScreen(),
          ),
        );
        break;
      case 2:
      // Jobs
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const JobManagementScreen(),
          ),
        );
        break;
      case 3:
      // Analytics
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const AnalyticsScreen(),
          ),
        );
        break;
      case 4:
      // Settings
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const SettingsScreen(),
          ),
        );
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFD),
      body: _isLoading
          ? _buildLoadingScreen()
          : CustomScrollView(
        slivers: [
          // App Bar
          SliverAppBar(
            expandedHeight: 100,
            floating: false,
            pinned: true,
            backgroundColor: Colors.white,
            elevation: 0,
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
              title: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    DateFormat('EEEE, MMMM d').format(DateTime.now()),
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Admin Dashboard',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1A1A1A),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              IconButton(
                icon: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.notifications_outlined,
                    color: Color(0xFF0A5C36),
                    size: 20,
                  ),
                ),
                onPressed: () {},
              ),
              const SizedBox(width: 10),
            ],
          ),

          // Main Content
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // Stats Grid
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  childAspectRatio: 1.3,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  children: [
                    _buildStatCard(
                      title: 'Pending Verifications',
                      value: _pendingVerifications.toString(),
                      icon: Icons.person_add_outlined,
                      color: Colors.orange,
                    ),
                    _buildStatCard(
                      title: 'Active Jobs',
                      value: _activeJobs.toString(),
                      icon: Icons.work_outline,
                      color: Colors.blue,
                    ),
                    _buildStatCard(
                      title: 'Today\'s Revenue',
                      value: _todayRevenue.toStringAsFixed(0),
                      icon: Icons.attach_money_rounded,
                      color: Colors.purple,
                      isCurrency: true,
                    ),
                    _buildStatCard(
                      title: 'Total Providers',
                      value: _totalProviders.toString(),
                      icon: Icons.people_outline,
                      color: Colors.green,
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Quick Actions
                const Text(
                  'Quick Actions',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1A1A1A),
                  ),
                ),
                const SizedBox(height: 12),
                GridView.count(
                  crossAxisCount: 4,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  childAspectRatio: 0.8,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  children: [
                    _buildQuickAction(
                      title: 'Verify\nProviders',
                      icon: Icons.verified_outlined,
                      color: Colors.orange,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const ProviderVerificationScreen(),
                          ),
                        );
                      },
                    ),
                    _buildQuickAction(
                      title: 'Manage\nJobs',
                      icon: Icons.work_outline,
                      color: Colors.blue,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const JobManagementScreen(),
                          ),
                        );
                      },
                    ),
                    _buildQuickAction(
                      title: 'View\nAnalytics',
                      icon: Icons.bar_chart_outlined,
                      color: Colors.purple,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const AnalyticsScreen(),
                          ),
                        );
                      },
                    ),
                    _buildQuickAction(
                      title: 'Settings',
                      icon: Icons.settings_outlined,
                      color: Colors.green,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const SettingsScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Pending Verifications Section
                if (_pendingProviders.isNotEmpty) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Pending Verifications',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1A1A1A),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const ProviderVerificationScreen(),
                            ),
                          );
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFF0A5C36),
                        ),
                        child: const Text('View All'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${_pendingProviders.length} providers need review',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ..._pendingProviders
                      .map((provider) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _buildProviderCard(provider),
                  ))
                      .toList(),
                  const SizedBox(height: 24),
                ],

                // Recent Jobs Section
                if (_recentJobs.isNotEmpty) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Recent Jobs',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1A1A1A),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const JobManagementScreen(),
                            ),
                          );
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFF0A5C36),
                        ),
                        child: const Text('View All'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Latest job activities',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ..._recentJobs
                      .map((job) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _buildJobCard(job),
                  ))
                      .toList(),
                  const SizedBox(height: 24),
                ],

                // Weekly Stats
                const Text(
                  'Weekly Performance',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1A1A1A),
                  ),
                ),
                const SizedBox(height: 12),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  childAspectRatio: 0.9,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  children: [
                    _buildWeeklyStat(
                      title: 'Completed Jobs',
                      value: _completedJobs.toString(),
                      icon: Icons.check_circle_outline,
                      color: Colors.green,
                    ),
                    _buildWeeklyStat(
                      title: 'Weekly Revenue',
                      value: 'N\$${_weeklyRevenue.toStringAsFixed(0)}',
                      icon: Icons.currency_exchange_outlined,
                      color: Colors.purple,
                    ),
                    _buildWeeklyStat(
                      title: 'Total Customers',
                      value: _totalCustomers.toString(),
                      icon: Icons.person_outline,
                      color: Colors.blue,
                    ),
                  ],
                ),
                const SizedBox(height: 40),
              ]),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) {
            setState(() => _currentIndex = index);
            _navigateToPage(index);
          },
          type: BottomNavigationBarType.fixed,
          selectedItemColor: const Color(0xFF0A5C36),
          unselectedItemColor: Colors.grey.shade500,
          selectedLabelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
          unselectedLabelStyle: const TextStyle(fontSize: 11),
          backgroundColor: Colors.white,
          elevation: 0,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.dashboard_outlined, size: 22),
              activeIcon: Icon(Icons.dashboard, size: 22),
              label: 'Dashboard',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.people_outline, size: 22),
              activeIcon: Icon(Icons.people, size: 22),
              label: 'Providers',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.work_outline, size: 22),
              activeIcon: Icon(Icons.work, size: 22),
              label: 'Jobs',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.analytics_outlined, size: 22),
              activeIcon: Icon(Icons.analytics, size: 22),
              label: 'Analytics',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.settings_outlined, size: 22),
              activeIcon: Icon(Icons.settings, size: 22),
              label: 'Settings',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingScreen() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: Color(0xFF0A5C36)),
          const SizedBox(height: 20),
          Text(
            'Loading Dashboard...',
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }
}