import 'dart:convert';

import 'package:flutter/material.dart';

import '../../services/api_service.dart';

class AdminConductorsScreen extends StatefulWidget {
  const AdminConductorsScreen({super.key});

  @override
  State<AdminConductorsScreen> createState() => _AdminConductorsScreenState();
}

class _AdminConductorsScreenState extends State<AdminConductorsScreen> {
  bool loading = true;
  bool saving = false;

  List<Map<String, dynamic>> conductors = [];
  String searchQuery = '';

  // Draggable Add Conductor button position
  double fabRight = 16;
  double fabBottom = 20;

  @override
  void initState() {
    super.initState();
    fetchConductors();
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Map<String, dynamic> decodeResponse(String body) {
    final decoded = jsonDecode(body);

    if (decoded is Map<String, dynamic>) {
      return decoded;
    }

    return {};
  }

  Future<void> fetchConductors() async {
    if (mounted) {
      setState(() => loading = true);
    }

    try {
      final response = await ApiService.get('/admin/conductors');

      final data = decodeResponse(response.body);

      if (response.statusCode == 200) {
        final result = data['conductors'];

        if (!mounted) return;

        setState(() {
          conductors = result is List
              ? result
                    .whereType<Map>()
                    .map((item) => Map<String, dynamic>.from(item))
                    .toList()
              : [];
        });
      } else {
        showMessage(
          data['message']?.toString() ?? 'Failed to load conductors.',
        );
      }
    } catch (e) {
      showMessage('Unable to connect to the server.');
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  List<Map<String, dynamic>> get filteredConductors {
    final query = searchQuery.trim().toLowerCase();

    if (query.isEmpty) return conductors;

    return conductors.where((conductor) {
      final name = conductor['full_name']?.toString().toLowerCase() ?? '';

      final email = conductor['email']?.toString().toLowerCase() ?? '';

      final phone = conductor['phone']?.toString().toLowerCase() ?? '';

      return name.contains(query) ||
          email.contains(query) ||
          phone.contains(query);
    }).toList();
  }

  Future<void> showConductorForm({Map<String, dynamic>? conductor}) async {
    final isEditing = conductor != null;

    final nameController = TextEditingController(
      text: conductor?['full_name']?.toString() ?? '',
    );

    final emailController = TextEditingController(
      text: conductor?['email']?.toString() ?? '',
    );

    final phoneController = TextEditingController(
      text: conductor?['phone']?.toString() ?? '',
    );

    final passwordController = TextEditingController();

    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      barrierDismissible: !saving,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, dialogSetState) {
            return AlertDialog(
              title: Text(isEditing ? 'Edit Conductor' : 'Add Conductor'),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: 'Full name',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Enter full name'
                            : null,
                      ),

                      const SizedBox(height: 12),

                      TextFormField(
                        controller: emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Enter email';
                          }

                          if (!RegExp(
                            r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                          ).hasMatch(value.trim())) {
                            return 'Enter a valid email';
                          }

                          return null;
                        },
                      ),

                      const SizedBox(height: 12),

                      TextFormField(
                        controller: phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone number (optional)',
                          prefixIcon: Icon(Icons.phone_outlined),
                        ),
                      ),

                      if (!isEditing) ...[
                        const SizedBox(height: 12),

                        TextFormField(
                          controller: passwordController,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'Initial password',
                            prefixIcon: Icon(Icons.lock_outline),
                          ),
                          validator: (value) {
                            if (value == null || value.length < 6) {
                              return 'Password must be at least 6 characters';
                            }

                            return null;
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),

                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) {
                            return;
                          }

                          dialogSetState(() => saving = true);

                          final success = await saveConductor(
                            conductorId: conductor?['conductor_id'],
                            fullName: nameController.text.trim(),
                            email: emailController.text.trim(),
                            phone: phoneController.text.trim(),
                            password: passwordController.text,
                            isEditing: isEditing,
                          );

                          if (!mounted) return;

                          dialogSetState(() => saving = false);

                          if (success && dialogContext.mounted) {
                            Navigator.pop(dialogContext);

                            if (mounted) {
                              await fetchConductors();
                            }
                          }
                        },
                  child: saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(isEditing ? 'Save Changes' : 'Create'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<bool> saveConductor({
    dynamic conductorId,
    required String fullName,
    required String email,
    required String phone,
    required String password,
    required bool isEditing,
  }) async {
    try {
      final body = {
        'full_name': fullName,
        'email': email,
        'phone': phone.isEmpty ? null : phone,
        if (!isEditing) 'password': password,
      };

      final response = isEditing
          ? await ApiService.put('/admin/conductors/$conductorId', body: body)
          : await ApiService.post('/admin/conductors', body);

      final data = decodeResponse(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        showMessage(
          data['message']?.toString() ?? 'Conductor saved successfully.',
        );

        return true;
      }

      showMessage(data['message']?.toString() ?? 'Unable to save conductor.');

      return false;
    } catch (e) {
      showMessage('Unable to connect to the server.');
      return false;
    }
  }

  Future<void> toggleConductor(Map<String, dynamic> conductor) async {
    final id = conductor['conductor_id'];

    final currentlyActive = conductor['is_active'] == true;

    final nextStatus = !currentlyActive;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          nextStatus ? 'Activate conductor?' : 'Deactivate conductor?',
        ),
        content: Text(
          nextStatus
              ? 'This conductor will be allowed to log in again.'
              : 'This conductor will be deactivated and any active bus session will be closed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(nextStatus ? 'Activate' : 'Deactivate'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final response = await ApiService.patch(
        '/admin/conductors/$id/active',
        body: {'is_active': nextStatus},
      );

      final data = decodeResponse(response.body);

      if (response.statusCode == 200) {
        showMessage(data['message']?.toString() ?? 'Conductor status updated.');

        await fetchConductors();
      } else {
        showMessage(data['message']?.toString() ?? 'Unable to update status.');
      }
    } catch (e) {
      showMessage('Unable to connect to the server.');
    }
  }

  Widget buildConductorCard(Map<String, dynamic> conductor) {
    final active = conductor['is_active'] == true;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: Colors.red.withValues(alpha: 0.10),
                  child: const Icon(Icons.person, color: Colors.red),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        conductor['full_name']?.toString() ?? 'Unknown',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      Text(
                        'ID: ${conductor['conductor_id']}',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: active
                        ? Colors.green.withValues(alpha: 0.10)
                        : Colors.grey.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    active ? 'ACTIVE' : 'INACTIVE',
                    style: TextStyle(
                      color: active ? Colors.green : Colors.grey.shade700,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            _detailRow(
              Icons.email_outlined,
              conductor['email']?.toString() ?? 'No email',
            ),

            const SizedBox(height: 8),

            _detailRow(
              Icons.phone_outlined,
              conductor['phone']?.toString() ?? 'No phone number',
            ),

            const Divider(height: 24),

            Row(
              children: [
                TextButton.icon(
                  onPressed: () => showConductorForm(conductor: conductor),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Edit'),
                ),

                const Spacer(),

                TextButton.icon(
                  onPressed: () => toggleConductor(conductor),
                  icon: Icon(
                    active ? Icons.block : Icons.check_circle_outline,
                    size: 18,
                  ),
                  label: Text(active ? 'Deactivate' : 'Activate'),
                  style: TextButton.styleFrom(
                    foregroundColor: active ? Colors.red : Colors.green,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String value) {
    return Row(
      children: [
        Icon(icon, size: 17, color: Colors.grey.shade600),
        const SizedBox(width: 9),
        Expanded(child: Text(value, style: const TextStyle(fontSize: 13))),
      ],
    );
  }

  Widget buildBody() {
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final results = filteredConductors;

    if (conductors.isEmpty) {
      return RefreshIndicator(
        onRefresh: fetchConductors,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 180),
            Icon(Icons.people_outline, size: 55, color: Colors.grey),
            SizedBox(height: 12),
            Center(child: Text('No conductors found')),
          ],
        ),
      );
    }

    if (results.isEmpty) {
      return RefreshIndicator(
        onRefresh: fetchConductors,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 150),
            Center(child: Text('No matching conductors')),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: fetchConductors,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: results.length,
        itemBuilder: (context, index) => buildConductorCard(results[index]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffF5F7FA),

      appBar: AppBar(
        title: const Text('Manage Conductors'),
        backgroundColor: Colors.red,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: fetchConductors,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),

      // Stack allows the Add Conductor button
      // to move independently over the page.
      body: LayoutBuilder(
        builder: (context, constraints) {
          final maxRight = (constraints.maxWidth - 190)
              .clamp(0.0, double.infinity)
              .toDouble();

          final maxBottom = (constraints.maxHeight - 60)
              .clamp(0.0, double.infinity)
              .toDouble();

          return Stack(
            children: [
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: TextField(
                      onChanged: (value) {
                        setState(() {
                          searchQuery = value;
                        });
                      },
                      decoration: InputDecoration(
                        hintText: 'Search by name, email or phone',
                        prefixIcon: const Icon(Icons.search),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),

                  Expanded(child: buildBody()),
                ],
              ),

              // Draggable Add Conductor button
              Positioned(
                right: fabRight.clamp(0.0, maxRight),
                bottom: fabBottom.clamp(0.0, maxBottom),
                child: GestureDetector(
                  onPanUpdate: (details) {
                    setState(() {
                      fabRight = (fabRight - details.delta.dx)
                          .clamp(0.0, maxRight)
                          .toDouble();

                      fabBottom = (fabBottom - details.delta.dy)
                          .clamp(0.0, maxBottom)
                          .toDouble();
                    });
                  },
                  child: FloatingActionButton.extended(
                    onPressed: () {
                      showConductorForm();
                    },
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                    icon: const Icon(Icons.person_add_alt_1),
                    label: const Text('Add Conductor'),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
