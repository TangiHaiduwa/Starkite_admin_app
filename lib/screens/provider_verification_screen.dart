// lib/screens/provider_verification_screen.dart - FULLY FUNCTIONAL WITH MATERIAL ICONS
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

class ProviderVerificationScreen extends StatefulWidget {
  const ProviderVerificationScreen({super.key});

  @override
  State<ProviderVerificationScreen> createState() => _ProviderVerificationScreenState();
}

class _ProviderVerificationScreenState extends State<ProviderVerificationScreen> {
  final _supabase = Supabase.instance.client;
  final _searchController = TextEditingController();

  List<Map<String, dynamic>> _providers = [];
  List<Map<String, dynamic>> _filteredProviders = [];
  bool _isLoading = true;
  bool _isProcessing = false;
  String _selectedFilter = 'all';
  String _selectedSort = 'newest';

  final Map<String, Map<String, dynamic>> _statusConfig = {
    'pending': {
      'label': 'Pending',
      'color': Colors.orange,
      'icon': Icons.access_time,
      'badge': Icons.access_time,
    },
    'submitted': {
      'label': 'Submitted',
      'color': Colors.blue,
      'icon': Icons.upload_file,
      'badge': Icons.upload_file,
    },
    'verified': {
      'label': 'Verified',
      'color': Colors.green,
      'icon': Icons.verified,
      'badge': Icons.check_circle,
    },
    'rejected': {
      'label': 'Rejected',
      'color': Colors.red,
      'icon': Icons.cancel,
      'badge': Icons.cancel,
    }
  };

  @override
  void initState() {
    super.initState();
    _loadProviders();
    _searchController.addListener(_onSearchChanged);
  }

  Future<void> _loadProviders() async {
    try {
      setState(() => _isLoading = true);

      final response = await _supabase
          .from('service_providers')
          .select('''
            *,
            users!inner(
              full_name,
              email,
              phone,
              avatar_url,
              created_at,
              location_address
            )
          ''')
          .order('created_at', ascending: false);

      setState(() {
        _providers = List<Map<String, dynamic>>.from(response);
        _filteredProviders = _providers;
        _isLoading = false;
      });
      _applySorting();
    } catch (e) {
      print('Error loading providers: $e');
      _showSnackBar('Failed to load providers', isError: true);
      setState(() => _isLoading = false);
    }
  }

  void _onSearchChanged() {
    final query = _searchController.text.toLowerCase();

    setState(() {
      _filteredProviders = _providers.where((provider) {
        final name = provider['users']?['full_name']?.toString().toLowerCase() ?? '';
        final email = provider['users']?['email']?.toString().toLowerCase() ?? '';
        final phone = provider['users']?['phone']?.toString().toLowerCase() ?? '';
        final business = provider['business_name']?.toString().toLowerCase() ?? '';
        final status = provider['verification_status']?.toString() ?? 'pending';

        if (_selectedFilter != 'all' && status != _selectedFilter) {
          return false;
        }

        if (query.isNotEmpty) {
          return name.contains(query) ||
              email.contains(query) ||
              phone.contains(query) ||
              business.contains(query);
        }

        return true;
      }).toList();

      _applySorting();
    });
  }

  void _applySorting() {
    _filteredProviders.sort((a, b) {
      switch (_selectedSort) {
        case 'newest':
          final dateA = DateTime.parse(a['created_at'] ?? '2000-01-01');
          final dateB = DateTime.parse(b['created_at'] ?? '2000-01-01');
          return dateB.compareTo(dateA);
        case 'oldest':
          final dateA = DateTime.parse(a['created_at'] ?? '2000-01-01');
          final dateB = DateTime.parse(b['created_at'] ?? '2000-01-01');
          return dateA.compareTo(dateB);
        case 'name':
          final nameA = a['users']?['full_name']?.toString().toLowerCase() ?? '';
          final nameB = b['users']?['full_name']?.toString().toLowerCase() ?? '';
          return nameA.compareTo(nameB);
        default:
          return 0;
      }
    });
  }

  Future<void> _updateVerificationStatus({
    required String providerId,
    required String status,
    String notes = '',
  }) async {
    try {
      setState(() => _isProcessing = true);

      final user = _supabase.auth.currentUser;
      if (user == null) throw Exception('Not authenticated');

      final updateData = {
        'verification_status': status,
        'is_verified': status == 'verified',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

      if (status == 'verified') {
        updateData['id_verified_at'] = DateTime.now().toUtc().toIso8601String();
        updateData['id_verified_by'] = user.id;
        updateData['id_verification_notes'] = notes.isNotEmpty ? notes : 'Verified by admin';
      } else if (status == 'rejected') {
        updateData['id_verification_notes'] = notes.isNotEmpty ? notes : 'Rejected by admin';
      }

      await _supabase
          .from('service_providers')
          .update(updateData)
          .eq('id', providerId);

      await _createNotification(providerId, status, notes);
      await _loadProviders();

      _showSnackBar(
        status == 'verified' ? '✅ Provider verified successfully' : '❌ Provider rejected',
        isError: false,
      );
    } catch (e) {
      print('Error updating verification: $e');
      _showSnackBar('❌ Failed to update status', isError: true);
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  Future<void> _createNotification(
      String providerId,
      String status,
      String notes,
      ) async {
    try {
      await _supabase.from('notifications').insert({
        'user_id': providerId,
        'title': status == 'verified' ? '✅ Application Approved!' : '📝 Application Update',
        'message': status == 'verified'
            ? 'Your provider application has been approved. You can now start accepting jobs.'
            : 'Your application status has been updated. Please check your profile.',
        'type': 'verification',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (e) {
      print('Error creating notification: $e');
    }
  }

  void _showVerificationDialog(Map<String, dynamic> provider) {
    final providerId = provider['id'] as String;
    final fullName = provider['users']?['full_name'] ?? 'Unknown';
    final email = provider['users']?['email'] ?? 'No email';
    final phone = provider['users']?['phone'] ?? 'No phone';
    final businessName = provider['business_name'] ?? 'Individual';
    final status = provider['verification_status'] ?? 'pending';
    final notesController = TextEditingController(
        text: provider['id_verification_notes'] ?? ''
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Container(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Draggable handle
            Container(
              margin: const EdgeInsets.only(top: 8, bottom: 16),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header with avatar and info
                  Row(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0A5C36).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                          image: provider['users']?['avatar_url'] != null
                              ? DecorationImage(
                            image: NetworkImage(provider['users']!['avatar_url'] as String),
                            fit: BoxFit.cover,
                          )
                              : null,
                        ),
                        child: provider['users']?['avatar_url'] == null
                            ? const Icon(
                          Icons.person,
                          color: Color(0xFF0A5C36),
                          size: 30,
                        )
                            : null,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.person_outline, size: 16, color: Colors.grey),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    fullName,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(Icons.email_outlined, size: 16, color: Colors.grey),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    email,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            if (businessName.isNotEmpty) ...[
                              Row(
                                children: [
                                  const Icon(Icons.business_outlined, size: 16, color: Colors.grey),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      businessName,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: Colors.grey.shade700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Status card
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _statusConfig[status]?['color']?.withOpacity(0.1) ?? Colors.grey.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _statusConfig[status]?['color'] ?? Colors.grey,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _statusConfig[status]?['badge'] ?? Icons.info_outline,
                          color: _statusConfig[status]?['color'] ?? Colors.grey,
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Status: ${_statusConfig[status]?['label']?.toUpperCase() ?? status.toUpperCase()}',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: _statusConfig[status]?['color'] ?? Colors.grey,
                                ),
                              ),
                              if (provider['id_verified_at'] != null)
                                Row(
                                  children: [
                                    const Icon(Icons.calendar_today_outlined, size: 12, color: Colors.grey),
                                    const SizedBox(width: 4),
                                    Text(
                                      DateFormat('MMM d, yyyy').format(
                                        DateTime.parse(provider['id_verified_at'] as String).toLocal(),
                                      ),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade600,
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
                  const SizedBox(height: 24),

                  // Documents section
                  Row(
                    children: [
                      const Icon(Icons.description_outlined, size: 20, color: Color(0xFF0A5C36)),
                      const SizedBox(width: 8),
                      const Text(
                        'Verification Documents',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (provider['id_document_url'] != null)
                    _buildDocumentTile(
                      'ID Document',
                      provider['id_document_url'] as String,
                      Icons.credit_card_outlined,
                      Colors.blue,
                    ),

                  if (provider['profile_photo_url'] != null)
                    _buildDocumentTile(
                      'Profile Photo',
                      provider['profile_photo_url'] as String,
                      Icons.camera_alt_outlined,
                      Colors.purple,
                    ),

                  if ((provider['certificate_urls'] as List<dynamic>?)?.isNotEmpty == true)
                    _buildDocumentTile(
                      'Certificates (${provider['certificate_urls'].length})',
                      (provider['certificate_urls'] as List).first,
                      Icons.verified_outlined,
                      Colors.green,
                      isMultiple: true,
                      urls: List<String>.from(provider['certificate_urls']),
                    ),

                  const SizedBox(height: 24),

                  // Notes section
                  Row(
                    children: [
                      const Icon(Icons.note_outlined, size: 20, color: Color(0xFF0A5C36)),
                      const SizedBox(width: 8),
                      const Text(
                        'Verification Notes',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: notesController,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: 'Add notes about verification decision...',
                      prefixIcon: const Icon(Icons.edit_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Action buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close),
                          label: const Text('Cancel'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      if (status == 'submitted' || status == 'pending') ...[
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.pop(context);
                              _updateVerificationStatus(
                                providerId: providerId,
                                status: 'rejected',
                                notes: notesController.text.isNotEmpty
                                    ? notesController.text
                                    : 'Rejected by admin',
                              );
                            },
                            icon: const Icon(Icons.close),
                            label: const Text('Reject'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.orange.shade50,
                              foregroundColor: Colors.orange.shade700,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            _updateVerificationStatus(
                              providerId: providerId,
                              status: status == 'verified' ? 'rejected' : 'verified',
                              notes: notesController.text.isNotEmpty
                                  ? notesController.text
                                  : '${status == 'verified' ? 'Unverified' : 'Approved'} by admin',
                            );
                          },
                          icon: Icon(
                            status == 'verified' ? Icons.close : Icons.verified_outlined,
                          ),
                          label: Text(status == 'verified' ? 'Unverify' : 'Approve'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: status == 'verified'
                                ? Colors.orange.shade50
                                : const Color(0xFF0A5C36),
                            foregroundColor: status == 'verified'
                                ? Colors.orange.shade700
                                : Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDocumentTile(
      String title,
      String url,
      IconData icon,
      Color color, {
        bool isMultiple = false,
        List<String>? urls,
      }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: () => _viewDocument(url, title, urls: urls),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
        ),
        trailing: const Icon(
          Icons.arrow_forward_ios_outlined,
          color: Colors.grey,
          size: 16,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.grey.shade200),
        ),
      ),
    );
  }

  void _viewDocument(String url, String title, {List<String>? urls}) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        icon: Icon(
          title.contains('ID') ? Icons.credit_card_outlined :
          title.contains('Photo') ? Icons.camera_alt_outlined :
          Icons.verified_outlined,
          size: 32,
          color: const Color(0xFF0A5C36),
        ),
        title: Text(title),
        content: SizedBox(
          width: double.maxFinite,
          child: urls != null && urls.length > 1
              ? Column(
            mainAxisSize: MainAxisSize.min,
            children: urls.asMap().entries.map((entry) {
              return ListTile(
                leading: const Icon(Icons.verified_outlined),
                title: Text('Certificate ${entry.key + 1}'),
                trailing: IconButton(
                  icon: const Icon(Icons.remove_red_eye_outlined),
                  onPressed: () => _openImageDialog(entry.value),
                ),
              );
            }).toList(),
          )
              : Image.network(
            url,
            fit: BoxFit.contain,
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return Center(
                child: CircularProgressIndicator(
                  value: loadingProgress.expectedTotalBytes != null
                      ? loadingProgress.cumulativeBytesLoaded /
                      loadingProgress.expectedTotalBytes!
                      : null,
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
            label: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _openImageDialog(String url) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Icon(Icons.image_outlined, color: Color(0xFF0A5C36)),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            InteractiveViewer(
              maxScale: 5.0,
              child: Image.network(
                url,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildProviderCard(Map<String, dynamic> provider) {
    final fullName = provider['users']?['full_name'] ?? 'Unknown';
    final email = provider['users']?['email'] ?? 'No email';
    final businessName = provider['business_name'] ?? 'Individual';
    final status = provider['verification_status'] ?? 'pending';
    final submittedAt = provider['submitted_at'];
    final hasDocuments = provider['id_document_url'] != null ||
        provider['profile_photo_url'] != null ||
        ((provider['certificate_urls'] as List<dynamic>?)?.isNotEmpty == true);

    final config = _statusConfig[status] ?? _statusConfig['pending']!;
    final statusColor = config['color'] as Color;
    final statusLabel = config['label'] as String;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200, width: 1),
      ),
      child: InkWell(
        onTap: () => _showVerificationDialog(provider),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: const Color(0xFF0A5C36).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  image: provider['users']?['avatar_url'] != null
                      ? DecorationImage(
                    image: NetworkImage(provider['users']!['avatar_url'] as String),
                    fit: BoxFit.cover,
                  )
                      : null,
                ),
                child: provider['users']?['avatar_url'] == null
                    ? const Icon(
                  Icons.person,
                  color: Color(0xFF0A5C36),
                  size: 24,
                )
                    : null,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.person_outline, size: 14, color: Colors.grey),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            fullName,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: statusColor),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(config['badge'] as IconData, size: 12, color: statusColor),
                              const SizedBox(width: 4),
                              Text(
                                statusLabel.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: statusColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.email_outlined, size: 14, color: Colors.grey),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            email,
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    if (businessName.isNotEmpty)
                      Row(
                        children: [
                          const Icon(Icons.business_outlined, size: 14, color: Colors.grey),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              businessName,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          hasDocuments ? Icons.description : Icons.description_outlined,
                          color: hasDocuments ? Colors.green : Colors.grey,
                          size: 14,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          hasDocuments ? 'Documents uploaded' : 'No documents',
                          style: TextStyle(
                            fontSize: 12,
                            color: hasDocuments ? Colors.green : Colors.grey,
                          ),
                        ),
                        const Spacer(),
                        if (submittedAt != null) ...[
                          const Icon(Icons.calendar_today_outlined, size: 12, color: Colors.grey),
                          const SizedBox(width: 4),
                          Text(
                            DateFormat('MMM d').format(
                              DateTime.parse(submittedAt as String).toLocal(),
                            ),
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatsCard(int count, String label, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Text(
                count.toString(),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final submittedCount = _providers
        .where((p) => p['verification_status'] == 'submitted')
        .length;
    final pendingCount = _providers
        .where((p) => p['verification_status'] == 'pending')
        .length;
    final verifiedCount = _providers
        .where((p) => p['verification_status'] == 'verified')
        .length;
    final rejectedCount = _providers
        .where((p) => p['verification_status'] == 'rejected')
        .length;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.verified_outlined, color: Color(0xFF0A5C36)),
            const SizedBox(width: 12),
            const Text(
              'Provider Verification',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadProviders,
            tooltip: 'Refresh',
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              setState(() {
                _selectedSort = value;
                _applySorting();
              });
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'newest',
                child: Row(
                  children: [
                    Icon(Icons.sort, size: 18),
                    SizedBox(width: 8),
                    Text('Newest First'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'oldest',
                child: Row(
                  children: [
                    Icon(Icons.sort, size: 18),
                    SizedBox(width: 8),
                    Text('Oldest First'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'name',
                child: Row(
                  children: [
                    Icon(Icons.sort, size: 18),
                    SizedBox(width: 8),
                    Text('Name (A-Z)'),
                  ],
                ),
              ),
            ],
            icon: const Icon(Icons.sort),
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
                hintText: 'Search providers...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                  icon: const Icon(Icons.close),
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

          // Status filters with icons
          SizedBox(
            height: 50,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _statusConfig.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  final isSelected = _selectedFilter == 'all';
                  final count = _providers.length;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.people_outline, size: 16),
                          const SizedBox(width: 4),
                          Text('All ($count)'),
                        ],
                      ),
                      selected: isSelected,
                      onSelected: (_) => setState(() {
                        _selectedFilter = 'all';
                        _onSearchChanged();
                      }),
                      selectedColor: const Color(0xFF0A5C36),
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : Colors.grey.shade700,
                        fontWeight: FontWeight.w500,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  );
                }

                final status = _statusConfig.keys.toList()[index - 1];
                final config = _statusConfig[status]!;
                final isSelected = _selectedFilter == status;
                final count = _providers
                    .where((p) => p['verification_status'] == status)
                    .length;

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(config['badge'] as IconData, size: 16),
                        const SizedBox(width: 4),
                        Text('${config['label']} ($count)'),
                      ],
                    ),
                    selected: isSelected,
                    onSelected: (_) => setState(() {
                      _selectedFilter = status;
                      _onSearchChanged();
                    }),
                    selectedColor: config['color'] as Color,
                    backgroundColor: (config['color'] as Color).withOpacity(0.1),
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : config['color'] as Color,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),

          // Stats cards with icons
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: _buildStatsCard(
                    submittedCount,
                    'Submitted',
                    Colors.blue,
                    Icons.upload_file,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildStatsCard(
                    pendingCount,
                    'Pending',
                    Colors.orange,
                    Icons.access_time,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildStatsCard(
                    verifiedCount,
                    'Verified',
                    Colors.green,
                    Icons.verified_outlined,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildStatsCard(
                    rejectedCount,
                    'Rejected',
                    Colors.red,
                    Icons.cancel,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Providers list
          Expanded(
            child: _isLoading
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(color: Color(0xFF0A5C36)),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.access_time, color: Colors.grey),
                      const SizedBox(width: 8),
                      Text(
                        'Loading providers...',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ],
              ),
            )
                : _filteredProviders.isEmpty
                ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.people_outline,
                  size: 64,
                  color: Colors.grey,
                ),
                const SizedBox(height: 16),
                Text(
                  _selectedFilter != 'all'
                      ? 'No ${_statusConfig[_selectedFilter]?['label']?.toLowerCase()} providers'
                      : 'No providers found',
                  style: const TextStyle(
                    fontSize: 16,
                    color: Colors.grey,
                  ),
                ),
                if (_searchController.text.isNotEmpty)
                  TextButton.icon(
                    onPressed: () {
                      _searchController.clear();
                      _onSearchChanged();
                    },
                    icon: const Icon(Icons.close),
                    label: const Text('Clear search'),
                  ),
              ],
            )
                : RefreshIndicator(
              onRefresh: _loadProviders,
              color: const Color(0xFF0A5C36),
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _filteredProviders.length,
                itemBuilder: (context, index) =>
                    _buildProviderCard(_filteredProviders[index]),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: Colors.white,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}