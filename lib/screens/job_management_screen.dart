// lib/screens/job_management_screen.dart - COMPLETELY FIXED FOR SUPABASE 2.1.0
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

class JobManagementScreen extends StatefulWidget {
  const JobManagementScreen({super.key});

  @override
  State<JobManagementScreen> createState() => _JobManagementScreenState();
}

class _JobManagementScreenState extends State<JobManagementScreen> {
  final _supabase = Supabase.instance.client;
  final _searchController = TextEditingController();

  List<Map<String, dynamic>> _bookings = [];
  List<Map<String, dynamic>> _filteredBookings = [];
  List<Map<String, dynamic>> _availableProviders = [];
  List<Map<String, dynamic>> _categories = [];

  bool _isLoading = true;
  bool _isProcessing = false;
  String _selectedFilter = 'all';
  String _selectedSort = 'newest';
  DateTimeRange? _selectedDateRange;
  String? _selectedCategory;

  final Map<String, int> _statusCounts = {
    'pending': 0,
    'accepted': 0,
    'enroute': 0,
    'arrived': 0,
    'in_progress': 0,
    'completed': 0,
    'cancelled': 0,
    'rejected': 0,
  };

  final Map<String, Map<String, dynamic>> _statusConfig = {
    'pending': {
      'label': 'Pending',
      'color': Colors.orange,
      'icon': Icons.pending,
      'badge': Icons.pending,
      'actions': ['accept', 'reject', 'assign']
    },
    'accepted': {
      'label': 'Accepted',
      'color': Colors.blue,
      'icon': Icons.check_circle,
      'badge': Icons.check_circle,
      'actions': ['enroute', 'cancel']
    },
    'enroute': {
      'label': 'En Route',
      'color': Colors.purple,
      'icon': Icons.directions_car,
      'badge': Icons.directions_car,
      'actions': ['arrived', 'cancel']
    },
    'arrived': {
      'label': 'Arrived',
      'color': Colors.indigo,
      'icon': Icons.location_on,
      'badge': Icons.location_on,
      'actions': ['in_progress', 'cancel']
    },
    'in_progress': {
      'label': 'In Progress',
      'color': Colors.deepPurple,
      'icon': Icons.build,
      'badge': Icons.build,
      'actions': ['complete', 'cancel']
    },
    'completed': {
      'label': 'Completed',
      'color': Colors.green,
      'icon': Icons.task_alt,
      'badge': Icons.task_alt,
      'actions': ['payment']
    },
    'cancelled': {
      'label': 'Cancelled',
      'color': Colors.red,
      'icon': Icons.cancel,
      'badge': Icons.cancel,
      'actions': ['rebook']
    },
    'rejected': {
      'label': 'Rejected',
      'color': Colors.redAccent,
      'icon': Icons.close,
      'badge': Icons.close,
      'actions': ['reassign']
    },
  };

  @override
  void initState() {
    super.initState();
    _initializeData();
    _searchController.addListener(_onSearchChanged);
  }

  Future<void> _initializeData() async {
    try {
      await Future.wait([
        _loadBookings(),
        _loadCategories(),
        _loadStatistics(),
      ]);
    } catch (e) {
      _showErrorSnackBar('Failed to initialize data: $e');
      print('Initialize error: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _loadBookings() async {
    try {
      // SIMPLE APPROACH - Fetch bookings and related data separately
      // This avoids complex joins that cause type errors

      print('Loading bookings with simple approach...');

      // 1. First get all bookings (or filtered)
      dynamic query = _supabase.from('bookings').select();

      // Apply basic filters
      if (_selectedFilter != 'all') {
        query = query.eq('status', _selectedFilter);
      }

      if (_selectedCategory != null) {
        query = query.eq('category_id', _selectedCategory!);
      }

      // Apply date range if selected
      if (_selectedDateRange != null) {
        final startDate = _selectedDateRange!.start.toUtc().toIso8601String();
        final endDate = _selectedDateRange!.end.add(const Duration(days: 1)).toUtc().toIso8601String();
        query = query.gte('created_at', startDate).lte('created_at', endDate);
      }

      // Apply sorting
      if (_selectedSort == 'oldest') {
        query = query.order('created_at', ascending: true);
      } else if (_selectedSort == 'price_high') {
        query = query.order('total_price', ascending: false);
      } else if (_selectedSort == 'price_low') {
        query = query.order('total_price', ascending: true);
      } else {
        query = query.order('created_at', ascending: false);
      }

      // Execute the query - in Supabase 2.1.0, just calling the query executes it
      final bookingsResponse = await query;
      final bookingsData = bookingsResponse as List<dynamic>;

      print('Found ${bookingsData.length} bookings');

      // 2. Enrich bookings with related data
      final enrichedBookings = await _enrichBookingsData(bookingsData);

      setState(() {
        _bookings = enrichedBookings;
        _filteredBookings = _applyFilters(_bookings);
      });

    } catch (e) {
      _showErrorSnackBar('Failed to load bookings: ${e.toString()}');
      print('Load bookings error: $e');

      // Set empty data on error
      setState(() {
        _bookings = [];
        _filteredBookings = [];
      });
    }
  }

  Future<List<Map<String, dynamic>>> _enrichBookingsData(List<dynamic> bookingsData) async {
    final enrichedBookings = <Map<String, dynamic>>[];

    // Get all IDs for batch queries
    final categoryIds = <String>{};
    final subcategoryIds = <String>{};
    final customerIds = <String>{};
    final providerIds = <String>{};

    for (var booking in bookingsData) {
      final bookingMap = Map<String, dynamic>.from(booking);

      if (bookingMap['category_id'] != null) {
        categoryIds.add(bookingMap['category_id'].toString());
      }

      if (bookingMap['subcategory_id'] != null) {
        subcategoryIds.add(bookingMap['subcategory_id'].toString());
      }

      if (bookingMap['customer_id'] != null) {
        customerIds.add(bookingMap['customer_id'].toString());
      }

      if (bookingMap['provider_id'] != null) {
        providerIds.add(bookingMap['provider_id'].toString());
      }

      enrichedBookings.add(bookingMap);
    }

    // Batch fetch categories
    final categories = await _batchFetch('service_categories', categoryIds.toList());
    final subcategories = await _batchFetch('service_subcategories', subcategoryIds.toList());
    final customers = await _batchFetch('users', customerIds.toList());

    // Fetch providers and their user data
    final providersMap = <String, Map<String, dynamic>>{};
    if (providerIds.isNotEmpty) {
      final providers = await _supabase
          .from('service_providers')
          .select()
          .inFilter('id', providerIds.toList());

      // Get user data for providers
      final providerUserIds = <String>{};
      for (var provider in providers) {
        providersMap[provider['id'].toString()] = Map<String, dynamic>.from(provider);
        providerUserIds.add(provider['id'].toString());
      }

      if (providerUserIds.isNotEmpty) {
        final providerUsers = await _supabase
            .from('users')
            .select()
            .inFilter('id', providerUserIds.toList());

        for (var user in providerUsers) {
          final userId = user['id'].toString();
          if (providersMap.containsKey(userId)) {
            providersMap[userId]!['user'] = user;
          }
        }
      }
    }

    // Enrich each booking
    for (var booking in enrichedBookings) {
      // Add category
      if (booking['category_id'] != null) {
        final categoryId = booking['category_id'].toString();
        booking['service_categories'] = categories[categoryId];
      }

      // Add subcategory
      if (booking['subcategory_id'] != null) {
        final subcategoryId = booking['subcategory_id'].toString();
        booking['service_subcategories'] = subcategories[subcategoryId];
      }

      // Add customer
      if (booking['customer_id'] != null) {
        final customerId = booking['customer_id'].toString();
        booking['customer'] = customers[customerId];
      }

      // Add provider
      if (booking['provider_id'] != null) {
        final providerId = booking['provider_id'].toString();
        booking['provider'] = providersMap[providerId];
      }
    }

    return enrichedBookings;
  }

  Future<Map<String, dynamic>> _batchFetch(String tableName, List<String> ids) async {
    if (ids.isEmpty) return {};

    try {
      final response = await _supabase
          .from(tableName)
          .select()
          .inFilter('id', ids);

      final Map<String, dynamic> result = {};
      for (var item in response) {
        result[item['id'].toString()] = item;
      }
      return result;
    } catch (e) {
      print('Error fetching $tableName: $e');
      return {};
    }
  }

  Future<void> _loadStatistics() async {
    try {
      final response = await _supabase
          .from('bookings')
          .select('status');

      final counts = <String, int>{};
      for (var status in _statusConfig.keys) {
        counts[status] = 0;
      }

      for (var item in response) {
        final status = item['status'] as String?;
        if (status != null && counts.containsKey(status)) {
          counts[status] = (counts[status] ?? 0) + 1;
        }
      }

      setState(() {
        _statusCounts.clear();
        _statusCounts.addAll(counts);
      });
    } catch (e) {
      print('Statistics error: $e');
    }
  }

  Future<void> _loadCategories() async {
    try {
      final response = await _supabase
          .from('service_categories')
          .select('id, name, icon_name')
          .order('name');

      setState(() {
        _categories = List<Map<String, dynamic>>.from(response);
      });
    } catch (e) {
      print('Categories error: $e');
    }
  }

  List<Map<String, dynamic>> _applyFilters(List<Map<String, dynamic>> bookings) {
    var filtered = bookings;

    // Apply filter selection
    if (_selectedFilter != 'all') {
      filtered = filtered.where((booking) {
        final status = booking['status'] as String? ?? 'pending';
        return status == _selectedFilter;
      }).toList();
    }

    // Apply search
    if (_searchController.text.isNotEmpty) {
      final query = _searchController.text.toLowerCase();
      filtered = filtered.where((booking) {
        final customerName = booking['customer']?['full_name']?.toString().toLowerCase() ?? '';
        final customerEmail = booking['customer']?['email']?.toString().toLowerCase() ?? '';
        final providerName = booking['provider']?['user']?['full_name']?.toString().toLowerCase() ??
            booking['provider']?['business_name']?.toString().toLowerCase() ?? '';
        final serviceName = booking['service_categories']?['name']?.toString().toLowerCase() ?? '';
        final bookingId = booking['id']?.toString().toLowerCase() ?? '';
        final address = booking['location_address']?.toString().toLowerCase() ?? '';

        return customerName.contains(query) ||
            customerEmail.contains(query) ||
            providerName.contains(query) ||
            serviceName.contains(query) ||
            bookingId.contains(query) ||
            address.contains(query);
      }).toList();
    }

    // Apply date range (already filtered in query, but double-check)
    if (_selectedDateRange != null) {
      filtered = filtered.where((booking) {
        if (booking['created_at'] == null) return false;
        final createdAt = DateTime.parse(booking['created_at'] as String);
        return createdAt.isAfter(_selectedDateRange!.start.subtract(const Duration(days: 1))) &&
            createdAt.isBefore(_selectedDateRange!.end.add(const Duration(days: 1)));
      }).toList();
    }

    // Apply category filter (already filtered in query, but double-check)
    if (_selectedCategory != null) {
      filtered = filtered.where((booking) {
        return booking['category_id'] == _selectedCategory;
      }).toList();
    }

    // Apply sorting
    filtered.sort((a, b) {
      switch (_selectedSort) {
        case 'newest':
          final dateA = DateTime.parse(a['created_at'] ?? '2000-01-01');
          final dateB = DateTime.parse(b['created_at'] ?? '2000-01-01');
          return dateB.compareTo(dateA);
        case 'oldest':
          final dateA = DateTime.parse(a['created_at'] ?? '2000-01-01');
          final dateB = DateTime.parse(b['created_at'] ?? '2000-01-01');
          return dateA.compareTo(dateB);
        case 'price_high':
          final priceA = (a['total_price'] ?? 0.0).toDouble();
          final priceB = (b['total_price'] ?? 0.0).toDouble();
          return priceB.compareTo(priceA);
        case 'price_low':
          final priceA = (a['total_price'] ?? 0.0).toDouble();
          final priceB = (b['total_price'] ?? 0.0).toDouble();
          return priceA.compareTo(priceB);
        default:
          return 0;
      }
    });

    return filtered;
  }

  void _onSearchChanged() {
    setState(() {
      _filteredBookings = _applyFilters(_bookings);
    });
  }

  Future<void> _updateBookingStatus({
    required String bookingId,
    required String status,
    String? notes,
    String? providerId,
  }) async {
    setState(() => _isProcessing = true);

    try {
      final updateData = {
        'status': status,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

      if (notes != null && notes.isNotEmpty) {
        updateData['provider_notes'] = notes;
      }

      if (providerId != null) {
        updateData['provider_id'] = providerId;
      }

      switch (status) {
        case 'accepted':
          updateData['accepted_at'] = DateTime.now().toUtc().toIso8601String();
          break;
        case 'completed':
          updateData['completed_at'] = DateTime.now().toUtc().toIso8601String();
          break;
        case 'cancelled':
          updateData['cancelled_at'] = DateTime.now().toUtc().toIso8601String();
          if (notes != null) updateData['cancellation_reason'] = notes;
          break;
      }

      await _supabase
          .from('bookings')
          .update(updateData)
          .eq('id', bookingId);

      await _sendStatusNotification(bookingId, status, notes);
      await _loadBookings(); // Reload data

      _showSuccessSnackBar('Status updated to ${_statusConfig[status]?['label']}');
    } catch (e) {
      _showErrorSnackBar('Failed to update status: $e');
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _sendStatusNotification(
      String bookingId,
      String status,
      String? notes,
      ) async {
    try {
      final booking = _bookings.firstWhere(
            (b) => b['id'] == bookingId,
        orElse: () => {},
      );

      if (booking.isEmpty) return;

      final customerId = booking['customer_id'];
      final providerId = booking['provider_id'];

      final messages = {
        'pending': 'Your booking is awaiting provider assignment.',
        'accepted': 'Your booking has been accepted by a provider.',
        'enroute': 'Provider is en route to your location.',
        'arrived': 'Provider has arrived at your location.',
        'in_progress': 'Service is now in progress.',
        'completed': 'Service has been completed.',
        'cancelled': 'Your booking has been cancelled.',
        'rejected': 'Your booking has been rejected.',
      };

      if (customerId != null) {
        await _supabase.from('notifications').insert({
          'user_id': customerId,
          'title': 'Booking Status Update',
          'message': messages[status] ?? 'Your booking status has changed.',
          'type': 'booking_update',
          'data': {
            'booking_id': bookingId,
            'status': status,
          },
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
      }

      if (providerId != null) {
        await _supabase.from('notifications').insert({
          'user_id': providerId,
          'title': 'Booking Status Update',
          'message': 'Booking status changed to ${_statusConfig[status]?['label']}',
          'type': 'booking_update',
          'data': {
            'booking_id': bookingId,
            'status': status,
          },
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
      }
    } catch (e) {
      print('Notification error: $e');
    }
  }

  Widget _buildBookingCard(Map<String, dynamic> booking) {
    final serviceName = booking['service_categories']?['name'] ?? 'Service';
    final subcategoryName = booking['service_subcategories']?['name'] ?? 'Standard';
    final customerName = booking['customer']?['full_name'] ?? 'Customer';
    final providerName = booking['provider']?['user']?['full_name'] ??
        booking['provider']?['business_name'] ??
        'Not assigned';
    final status = booking['status'] as String? ?? 'pending';
    final totalPrice = (booking['total_price'] ?? 0.0).toDouble();
    final isUrgent = booking['is_urgent'] ?? false;
    final createdAt = booking['created_at'];

    final config = _statusConfig[status] ?? _statusConfig['pending']!;
    final statusColor = config['color'] as Color;
    final statusLabel = config['label'] as String;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: InkWell(
        onTap: () => _showBookingDetail(booking),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(config['icon'] as IconData, color: statusColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$serviceName - $subcategoryName',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (createdAt != null)
                          Text(
                            DateFormat('MMM d, h:mm a').format(
                              DateTime.parse(createdAt as String).toLocal(),
                            ),
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (isUrgent)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.red),
                      ),
                      child: const Icon(
                        Icons.warning,
                        size: 16,
                        color: Colors.red,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.person, size: 14, color: Colors.grey),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      customerName,
                      style: const TextStyle(fontSize: 14),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.verified_user, size: 14, color: Colors.grey),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      providerName,
                      style: TextStyle(
                        fontSize: 14,
                        color: providerName == 'Not assigned'
                            ? Colors.orange
                            : Colors.grey.shade700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(
                    'N\$${totalPrice.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0A5C36),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: statusColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(config['badge'] as IconData, size: 12, color: statusColor),
                        const SizedBox(width: 6),
                        Text(
                          statusLabel,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: statusColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatsCard(String status, int count) {
    final config = _statusConfig[status]!;
    final isSelected = _selectedFilter == status;

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedFilter = isSelected ? 'all' : status;
        });
        _loadBookings();
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? config['color'] as Color : (config['color'] as Color).withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? config['color'] as Color : (config['color'] as Color).withOpacity(0.3),
          ),
        ),
        child: Column(
          children: [
            Icon(
              config['icon'] as IconData,
              color: isSelected ? Colors.white : config['color'] as Color,
              size: 20,
            ),
            const SizedBox(height: 8),
            Text(
              count.toString(),
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: isSelected ? Colors.white : config['color'] as Color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              config['label'] as String,
              style: TextStyle(
                fontSize: 12,
                color: isSelected ? Colors.white : config['color'] as Color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Job Management'),
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: () => _showFilterDialog(),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _initializeData,
          ),
        ],
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search bookings...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchController.clear();
                    _onSearchChanged();
                  },
                )
                    : null,
                filled: true,
                fillColor: Colors.grey.shade50,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          // Status stats
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: _statusConfig.keys.map((status) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: SizedBox(
                    width: 100,
                    child: _buildStatsCard(status, _statusCounts[status] ?? 0),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),

          // Bookings list
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredBookings.isEmpty
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.work_outline, size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text(
                    'No bookings found',
                    style: TextStyle(fontSize: 18, color: Colors.grey),
                  ),
                  if (_selectedFilter != 'all' ||
                      _selectedDateRange != null ||
                      _selectedCategory != null)
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _selectedFilter = 'all';
                          _selectedDateRange = null;
                          _selectedCategory = null;
                          _selectedSort = 'newest';
                        });
                        _loadBookings();
                      },
                      child: const Text('Clear filters'),
                    ),
                ],
              ),
            )
                : RefreshIndicator(
              onRefresh: _loadBookings,
              child: ListView.builder(
                itemCount: _filteredBookings.length,
                itemBuilder: (context, index) =>
                    _buildBookingCard(_filteredBookings[index]),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showFilterDialog() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return Container(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Filters',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () async {
                      final initialDateRange = _selectedDateRange ??
                          DateTimeRange(
                            start: DateTime.now().subtract(const Duration(days: 30)),
                            end: DateTime.now(),
                          );

                      final picked = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                        initialDateRange: initialDateRange,
                      );

                      if (picked != null) {
                        setState(() => _selectedDateRange = picked);
                      }
                    },
                    child: Text(
                      _selectedDateRange == null
                          ? 'Select Date Range'
                          : '${DateFormat('MMM d').format(_selectedDateRange!.start)} - ${DateFormat('MMM d').format(_selectedDateRange!.end)}',
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (_categories.isNotEmpty) ...[
                    const Text('Category', style: TextStyle(fontWeight: FontWeight.w500)),
                    Wrap(
                      spacing: 8,
                      children: [
                        FilterChip(
                          label: const Text('All'),
                          selected: _selectedCategory == null,
                          onSelected: (_) => setState(() => _selectedCategory = null),
                        ),
                        ..._categories.map((category) => FilterChip(
                          label: Text(category['name'] ?? ''),
                          selected: _selectedCategory == category['id'],
                          onSelected: (_) => setState(() => _selectedCategory = category['id'] as String?),
                        )),
                      ],
                    ),
                    const SizedBox(height: 20),
                  ],
                  const Text('Sort By', style: TextStyle(fontWeight: FontWeight.w500)),
                  Wrap(
                    spacing: 8,
                    children: [
                      FilterChip(
                        label: const Text('Newest'),
                        selected: _selectedSort == 'newest',
                        onSelected: (_) => setState(() => _selectedSort = 'newest'),
                      ),
                      FilterChip(
                        label: const Text('Oldest'),
                        selected: _selectedSort == 'oldest',
                        onSelected: (_) => setState(() => _selectedSort = 'oldest'),
                      ),
                      FilterChip(
                        label: const Text('Price: High'),
                        selected: _selectedSort == 'price_high',
                        onSelected: (_) => setState(() => _selectedSort = 'price_high'),
                      ),
                      FilterChip(
                        label: const Text('Price: Low'),
                        selected: _selectedSort == 'price_low',
                        onSelected: (_) => setState(() => _selectedSort = 'price_low'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 30),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            setState(() {
                              _selectedDateRange = null;
                              _selectedCategory = null;
                              _selectedSort = 'newest';
                            });
                          },
                          child: const Text('Reset'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(context);
                            _loadBookings();
                          },
                          child: const Text('Apply'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  Future<void> _showBookingDetail(Map<String, dynamic> booking) async {
    // Implement your booking detail dialog here
    // Copy this from your working version
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Booking Details - ${booking['id']?.toString().substring(0, 8)}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Service: ${booking['service_categories']?['name'] ?? 'Unknown'}'),
              Text('Status: ${booking['status']}'),
              Text('Price: N\$${(booking['total_price'] ?? 0).toStringAsFixed(2)}'),
              if (booking['customer']?['full_name'] != null)
                Text('Customer: ${booking['customer']?['full_name']}'),
              if (booking['location_address'] != null)
                Text('Location: ${booking['location_address']}'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          if (booking['status'] != 'completed' && booking['status'] != 'cancelled')
            TextButton(
              onPressed: () async {
                final nextStatus = _getNextStatus(booking['status'] as String);
                await _updateBookingStatus(
                  bookingId: booking['id'] as String,
                  status: nextStatus,
                );
                Navigator.pop(context);
              },
              child: Text('Mark as ${_getNextStatus(booking['status'] as String)}'),
            ),
        ],
      ),
    );
  }

  String _getNextStatus(String currentStatus) {
    switch (currentStatus) {
      case 'pending': return 'accepted';
      case 'accepted': return 'enroute';
      case 'enroute': return 'arrived';
      case 'arrived': return 'in_progress';
      case 'in_progress': return 'completed';
      default: return 'completed';
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}