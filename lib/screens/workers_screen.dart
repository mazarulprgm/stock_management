import 'package:flutter/material.dart';

import '../main.dart';

class WorkersScreen extends StatefulWidget {
  const WorkersScreen({super.key});

  @override
  State<WorkersScreen> createState() => _WorkersScreenState();
}

class _WorkersScreenState extends State<WorkersScreen> {
  List<Map<String, dynamic>> shops = [];
  List<Map<String, dynamic>> workers = [];

  String? selectedShopId;
  String? selectedWorkerId;

  bool isLoading = false;
  bool isLoadingShops = false;
  bool isLoadingWorkers = false;

  List<Map<String, dynamic>> filteredWorkers = [];

  bool loading = true;

  final TextEditingController searchController = TextEditingController();

  @override
  void initState() {
    super.initState();

    searchController.addListener(() {
      filterWorkers(searchController.text);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      fetchShops();
    });
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> fetchShops() async {
    try {
      setState(() {
        isLoadingShops = true;
      });

      final response = await workerSupabase
          .from('worker')
          .select('shop_name')
          .not('shop_name', 'is', null)
          .order('shop_name', ascending: true);

      final rows = List<Map<String, dynamic>>.from(response);

      final Set<String> names = {};
      final List<Map<String, dynamic>> uniqueShops = [];

      for (final row in rows) {
        final shopName = row['shop_name']?.toString().trim() ?? '';

        if (shopName.isNotEmpty && names.add(shopName)) {
          uniqueShops.add({'name': shopName});
        }
      }

      if (!mounted) return;

      setState(() {
        shops = uniqueShops;
        isLoadingShops = false;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoadingShops = false;
        loading = false;
      });

      showMessage('Shop load failed: $e', isError: true);
    }
  }

  Future<void> fetchWorkers() async {
    if (!mounted) return;

    setState(() {
      loading = true;
    });

    try {
      final response = await workerSupabase
          .from('worker')
          .select('id, ship_name, worker_name, designation, phone')
          .order('worker_name', ascending: true);

      final workerList = (response as List)
          .map<Map<String, dynamic>>(
            (worker) => Map<String, dynamic>.from(worker),
          )
          .toList();

      if (!mounted) return;

      setState(() {
        workers = workerList;

        filteredWorkers = List<Map<String, dynamic>>.from(workerList);

        loading = false;
      });

      filterWorkers(searchController.text);
    } catch (e, stackTrace) {
      if (!mounted) return;

      setState(() {
        loading = false;
        workers = [];
        filteredWorkers = [];
      });

      showMessage('Failed to load workers: $e', isError: true);
    }
  }

  Future<void> fetchWorkersByShop(String shopName) async {
    if (!mounted) return;

    setState(() {
      isLoadingWorkers = true;
      workers = [];
      filteredWorkers = [];
    });

    try {
      final response = await workerSupabase
          .from('worker')
          .select('shop_name, worker_name');

      final List<Map<String, dynamic>> workerList = [];

      for (final row in response) {
        final rowShopName = row['shop_name']?.toString().trim() ?? '';
        final workerNameValue = row['worker_name']?.toString().trim() ?? '';

        // Selected shop-এর row কিনা
        if (rowShopName.toLowerCase() != shopName.trim().toLowerCase()) {
          continue;
        }

        if (workerNameValue.isEmpty) {
          continue;
        }

        // ---------------------------------------
        // worker_name:
        // rahim,karim,abdul
        //
        // আলাদা করবে:
        // rahim
        // karim
        // abdul
        // ---------------------------------------
        final names = workerNameValue
            .split(',')
            .map((name) => name.trim())
            .where((name) => name.isNotEmpty)
            .toList();

        for (final name in names) {
          workerList.add({'worker_name': name, 'shop_name': shopName});
        }
      }

      // Duplicate নাম বাদ দেওয়া
      final Map<String, Map<String, dynamic>> uniqueWorkers = {};

      for (final worker in workerList) {
        final name = worker['worker_name'].toString().trim();

        final key = name.toLowerCase();

        uniqueWorkers[key] = worker;
      }

      final finalWorkers = uniqueWorkers.values.toList();

      // Alphabetical order
      finalWorkers.sort(
        (a, b) => a['worker_name'].toString().toLowerCase().compareTo(
          b['worker_name'].toString().toLowerCase(),
        ),
      );

      if (!mounted) return;

      setState(() {
        workers = finalWorkers;
        filteredWorkers = List<Map<String, dynamic>>.from(finalWorkers);

        isLoadingWorkers = false;
        loading = false;
      });

      filterWorkers(searchController.text);
    } catch (e, stackTrace) {
      if (!mounted) return;

      setState(() {
        workers = [];
        filteredWorkers = [];
        isLoadingWorkers = false;
        loading = false;
      });

      showMessage('Worker load failed: $e', isError: true);
    }
  }

  // =========================================================
  // Fetch Workers
  // =========================================================

  // =========================================================
  // Fetch Workers From SECOND SUPABASE
  // =========================================================

  // =========================================================
  // Search Workers
  // =========================================================

  void filterWorkers(String query) {
    final searchText = query.trim().toLowerCase();

    final result = searchText.isEmpty
        ? List<Map<String, dynamic>>.from(workers)
        : workers.where((worker) {
            final name = worker['worker_name']?.toString().toLowerCase() ?? '';

            return name.contains(searchText);
          }).toList();

    if (!mounted) return;

    setState(() {
      filteredWorkers = result;
    });
  }

  // =========================================================
  // Add or Edit Worker
  // =========================================================

  Future<void> saveWorker({Map<String, dynamic>? worker}) async {
    final formKey = GlobalKey<FormState>();

    // worker_name থেকে নাম নেওয়া
    final nameController = TextEditingController(
      text: worker?['worker_name']?.toString() ?? '',
    );

    bool saving = false;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            final isEditing = worker != null;

            // Edit করার সময় worker-এর shop
            final workerShopName =
                worker?['shop_name']?.toString().trim() ?? '';

            // Add করার সময় selected shop
            final currentShopName = workerShopName.isNotEmpty
                ? workerShopName
                : (selectedShopId ?? '');

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 10),
              contentPadding: const EdgeInsets.fromLTRB(24, 10, 24, 10),
              actionsPadding: const EdgeInsets.fromLTRB(24, 10, 24, 20),

              // =========================
              // TITLE
              // =========================
              title: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.indigo.shade600,
                          Colors.purple.shade500,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(
                      isEditing ? Icons.edit_outlined : Icons.person_add_alt_1,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: Text(
                      isEditing ? 'Edit Worker' : 'Add Worker',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),

              // =========================
              // CONTENT
              // =========================
              content: SizedBox(
                width: 430,
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // =========================
                        // SELECTED SHOP
                        // =========================
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.indigo.shade50,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.indigo.shade100),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.store_outlined,
                                color: Colors.indigo.shade600,
                              ),

                              const SizedBox(width: 10),

                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Shop',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.indigo.shade500,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      currentShopName.isEmpty
                                          ? 'No shop selected'
                                          : currentShopName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.indigo.shade800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 15),

                        // =========================
                        // WORKER NAME
                        // =========================
                        TextFormField(
                          controller: nameController,
                          textCapitalization: TextCapitalization.words,
                          decoration: inputDecoration(
                            label: 'Worker Name *',
                            icon: Icons.person_outline,
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Please enter worker name';
                            }

                            if (value.trim().length < 2) {
                              return 'Name is too short';
                            }

                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // =========================
              // ACTIONS
              // =========================
              actions: [
                OutlinedButton(
                  onPressed: saving
                      ? null
                      : () {
                          Navigator.pop(dialogContext, false);
                        },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.grey.shade700,
                    side: BorderSide(color: Colors.grey.shade300),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Cancel'),
                ),

                const SizedBox(width: 8),

                ElevatedButton.icon(
                  onPressed: saving
                      ? null
                      : () async {
                          // -------------------------
                          // Validate
                          // -------------------------
                          if (!formKey.currentState!.validate()) {
                            return;
                          }

                          // Shop অবশ্যই থাকতে হবে
                          if (currentShopName.isEmpty) {
                            showDialogError(
                              dialogContext,
                              'Please select a shop first.',
                            );
                            return;
                          }

                          setDialogState(() {
                            saving = true;
                          });

                          try {
                            final newWorkerName = nameController.text.trim();

                            // =================================================
                            // ADD WORKER
                            // =================================================
                            if (worker == null) {
                              final insertedWorker = await workerSupabase
                                  .from('worker')
                                  .insert({
                                    'shop_name': currentShopName,
                                    'worker_name': newWorkerName,
                                  })
                                  .select('shop_name, worker_name');
                            }
                            // =================================================
                            // EDIT WORKER
                            // =================================================
                            else {
                              final oldWorkerName = worker['worker_name']
                                  ?.toString()
                                  .trim();

                              final oldShopName = worker['shop_name']
                                  ?.toString()
                                  .trim();

                              if (oldWorkerName == null ||
                                  oldWorkerName.isEmpty) {
                                throw Exception('Old worker name not found.');
                              }

                              if (oldShopName == null || oldShopName.isEmpty) {
                                throw Exception('Worker shop not found.');
                              }

                              // -----------------------------------------
                              // যদি worker_name একটি row-তে
                              // "rahim,karim,abdul" আকারে থাকে,
                              // শুধু selected worker-এর নাম replace করবে।
                              // -----------------------------------------

                              final existingRow = await workerSupabase
                                  .from('worker')
                                  .select('shop_name, worker_name')
                                  .eq('shop_name', oldShopName)
                                  .eq('worker_name', worker['worker_name'])
                                  .maybeSingle();

                              if (existingRow != null) {
                                await workerSupabase
                                    .from('worker')
                                    .update({'worker_name': newWorkerName})
                                    .eq('shop_name', oldShopName)
                                    .eq('worker_name', worker['worker_name']);
                              } else {
                                // Fallback:
                                // comma-separated worker হলে
                                // পুরো value-এর মধ্যে selected name replace করবে।

                                final allNames =
                                    worker['worker_name']
                                        ?.toString()
                                        .split(',')
                                        .map((e) => e.trim())
                                        .where((e) => e.isNotEmpty)
                                        .toList() ??
                                    [];

                                final index = allNames.indexWhere(
                                  (name) =>
                                      name.toLowerCase() ==
                                      oldWorkerName.toLowerCase(),
                                );

                                if (index == -1) {
                                  throw Exception(
                                    'Worker "$oldWorkerName" not found.',
                                  );
                                }

                                allNames[index] = newWorkerName;

                                await workerSupabase
                                    .from('worker')
                                    .update({'worker_name': allNames.join(',')})
                                    .eq('shop_name', oldShopName)
                                    .eq('worker_name', worker['worker_name']);
                              }
                            }

                            if (!dialogContext.mounted) {
                              return;
                            }

                            Navigator.pop(dialogContext, true);
                          } catch (e, stackTrace) {
                            if (!dialogContext.mounted) {
                              return;
                            }

                            setDialogState(() {
                              saving = false;
                            });

                            showDialogError(
                              dialogContext,
                              'Failed to save worker: $e',
                            );
                          }
                        },

                  icon: saving
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.save_outlined),

                  label: Text(saving ? 'Saving...' : 'Save Worker'),

                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.indigo.shade600,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    // Dispose controllers
    nameController.dispose();

    if (!mounted) return;

    // Refresh worker list
    if (result == true) {
      if (selectedShopId != null) {
        await fetchWorkersByShop(selectedShopId!);
      } else {
        await fetchShops();
      }

      if (!mounted) return;

      showMessage(
        worker == null
            ? 'Worker added successfully'
            : 'Worker updated successfully',
      );
    }
  }

  // =========================================================
  // Dialog Error
  // =========================================================

  void showDialogError(BuildContext dialogContext, String message) {
    if (!dialogContext.mounted) return;

    ScaffoldMessenger.maybeOf(dialogContext)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
  }

  // =========================================================
  // Delete Worker
  // =========================================================

  Future<void> deleteWorker(Map<String, dynamic> worker) async {
    final workerName = worker['name']?.toString() ?? 'this worker';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.delete_outline, color: Colors.red.shade700),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Delete Worker',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Text(
            'Are you sure you want to delete "$workerName"?',
            style: const TextStyle(fontSize: 15),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              icon: const Icon(Icons.delete_outline),
              label: const Text('Delete'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade600,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;
    if (!mounted) return;

    try {
      await supabase.from('workers').delete().eq('id', worker['id']);

      await fetchWorkers();

      if (!mounted) return;

      showMessage('Worker deleted successfully');
    } catch (e, stackTrace) {
      if (!mounted) return;

      showMessage('Failed to delete worker: $e', isError: true);
    }
  }

  // =========================================================
  // Input Decoration
  // =========================================================

  InputDecoration inputDecoration({
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor: const Color(0xfff6f8fc),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.grey.shade200),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.indigo.shade500, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.red.shade300),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.red.shade500, width: 1.4),
      ),
    );
  }

  // =========================================================
  // Worker Initial
  // =========================================================

  String workerInitial(String? name) {
    if (name == null || name.trim().isEmpty) {
      return '?';
    }

    return name.trim().substring(0, 1).toUpperCase();
  }

  // =========================================================
  // Message
  // =========================================================

  void showMessage(String message, {bool isError = false}) {
    if (!mounted) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final messenger = ScaffoldMessenger.maybeOf(context);

      if (messenger == null) return;

      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: isError
                ? Colors.red.shade700
                : Colors.green.shade700,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
    });
  }

  // =========================================================
  // Summary Card
  // =========================================================

  Widget summaryCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Color(0xff00A6C7),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.indigo.withOpacity(0.20),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.18),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.groups_rounded,
              color: Colors.white,
              size: 31,
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Workforce Overview',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(
                  '${workers.length} Worker',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  'Manage your team members',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.verified_user_outlined,
              color: Colors.white,
              size: 25,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // Worker Card
  // =========================================================

  Widget workerCard(Map<String, dynamic> worker) {
    final name = worker['worker_name']?.toString().trim() ?? 'Unnamed Worker';

    final shopName = worker['shop_name']?.toString().trim() ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 13),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.indigo.shade500, Colors.purple.shade400],
              ),
              borderRadius: BorderRadius.circular(17),
            ),
            child: Center(
              child: Text(
                workerInitial(name),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),

          const SizedBox(width: 13),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                if (shopName.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Icon(
                        Icons.store_outlined,
                        size: 14,
                        color: Colors.indigo.shade500,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          shopName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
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
    );
  }

  // =========================================================
  // Empty State
  // =========================================================

  Widget emptyState() {
    final isSearching = searchController.text.trim().isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 55),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              color: Colors.indigo.shade50,
              shape: BoxShape.circle,
            ),
            child: Icon(
              isSearching ? Icons.search_off_rounded : Icons.groups_outlined,
              size: 42,
              color: Colors.indigo.shade400,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            isSearching ? 'No workers found' : 'No workers added yet',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            isSearching
                ? 'Try another search keyword.'
                : 'Add your first worker to get started.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
          ),
          if (!isSearching) ...[
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => saveWorker(),
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Add Worker'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo.shade600,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 13,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // =========================================================
  // Build
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,

      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        title: const Text(
          'Manage Workers',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: isLoadingWorkers || isLoadingShops
                ? null
                : () async {
                    if (selectedShopId != null) {
                      await fetchWorkersByShop(selectedShopId!);
                    } else {
                      await fetchShops();
                    }
                  },
            icon: const Icon(Icons.refresh_rounded,color: Color(0xff00A6C7),),
          ),
          const SizedBox(width: 8),
        ],
      ),

      body: loading && shops.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () async {
                if (selectedShopId == null) {
                  await fetchShops();
                } else {
                  await fetchWorkersByShop(selectedShopId!);
                }
              },

              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(18),

                children: [
                  // =====================================================
                  // SUMMARY
                  // =====================================================

                  summaryCard(),

                  const SizedBox(height: 18),

                  // =====================================================
                  // SELECT SHOP
                  // =====================================================
                  DropdownButtonFormField<String>(
                    value: selectedShopId,
                    decoration: InputDecoration(
                      labelText: 'Select Shop',
                      hintText: 'Select a shop',
                      prefixIcon: const Icon(Icons.store_outlined,color: Color(0xff00A6C7),),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 15,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: Colors.grey.shade200),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: Colors.grey.shade200),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                          color: Colors.indigo.shade400,
                          width: 1.4,
                        ),
                      ),
                    ),
                    items: shops.map((shop) {
                      final shopName = shop['name']?.toString() ?? '';

                      return DropdownMenuItem<String>(
                        value: shopName,
                        child: Text(shopName, overflow: TextOverflow.ellipsis),
                      );
                    }).toList(),
                    onChanged: isLoadingShops || isLoadingWorkers
                        ? null
                        : (value) {
                            if (value == null) return;

                            setState(() {
                              selectedShopId = value;
                              selectedWorkerId = null;
                              workers = [];
                              filteredWorkers = [];
                            });

                            fetchWorkersByShop(value);
                          },
                  ),

                  // =====================================================
                  // SELECTED SHOP
                  // =====================================================
                  if (selectedShopId != null) ...[
                    const SizedBox(height: 14),

                    Builder(
                      builder: (context) {
                        final selectedShop = shops.firstWhere(
                          (shop) => shop['id']?.toString() == selectedShopId,
                          orElse: () => <String, dynamic>{},
                        );

                        final shopName =
                            selectedShop['name']?.toString() ?? 'Selected Shop';

                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),

                          decoration: BoxDecoration(
                            color: Colors.indigo.shade50,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.indigo.shade100),
                          ),

                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,

                                decoration: BoxDecoration(
                                  color: Colors.indigo.shade100,
                                  borderRadius: BorderRadius.circular(12),
                                ),

                                child: Icon(
                                  Icons.store_rounded,
                                  color: Colors.indigo.shade600,
                                ),
                              ),

                              const SizedBox(width: 12),

                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Selected Shop',
                                      style: TextStyle(
                                        color: Colors.indigo.shade500,
                                        fontSize: 11,
                                      ),
                                    ),

                                    const SizedBox(height: 3),

                                    Text(
                                      shopName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.indigo.shade800,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(width: 8),

                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),

                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                ),

                                child: Text(
                                  '${workers.length} Worker',
                                  style: TextStyle(
                                    color: Colors.indigo.shade700,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],

                  const SizedBox(height: 18),

                  // =====================================================
                  // SEARCH
                  // =====================================================
                  TextField(
                    controller: searchController,
                    enabled: selectedShopId != null,

                    decoration: InputDecoration(
                      hintText: selectedShopId == null
                          ? 'First select a shop'
                          : 'Search worker',

                      prefixIcon: const Icon(Icons.search_rounded,color: Color(0xff00A6C7),),

                      suffixIcon: searchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear',
                              onPressed: () {
                                searchController.clear();
                                filterWorkers('');
                              },
                              icon: const Icon(Icons.clear_rounded),
                            ),

                      filled: true,
                      fillColor: Colors.white,

                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 15,
                      ),

                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: Colors.grey.shade200),
                      ),

                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: Colors.grey.shade200),
                      ),

                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                          color: Colors.indigo.shade400,
                          width: 1.4,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // =====================================================
                  // DIRECTORY HEADER
                  // =====================================================
                  Row(
                    children: [
                      Container(
                        width: 5,
                        height: 23,

                        decoration: BoxDecoration(
                          color: Color(0xff00A6C7),
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),

                      const SizedBox(width: 9),

                      const Expanded(
                        child: Text(
                          'Worker Directory',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      if (selectedShopId != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 7,
                          ),

                          decoration: BoxDecoration(
                            color: Colors.indigo.shade50,
                            borderRadius: BorderRadius.circular(10),
                          ),

                          child: Text(
                            '${filteredWorkers.length} Members',
                            style: TextStyle(
                              color: Colors.indigo.shade700,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // =====================================================
                  // NO SHOP SELECTED
                  // =====================================================
                  if (selectedShopId == null)
                    Container(
                      width: double.infinity,

                      padding: const EdgeInsets.symmetric(
                        horizontal: 25,
                        vertical: 55,
                      ),

                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: Colors.grey.shade200),
                      ),

                      child: Column(
                        children: [
                          Container(
                            width: 82,
                            height: 82,

                            decoration: BoxDecoration(
                              color: Colors.indigo.shade50,
                              shape: BoxShape.circle,
                            ),

                            child: Icon(
                              Icons.store_outlined,
                              size: 42,
                                color: Color(0xff00A6C7),
                            ),
                          ),

                          const SizedBox(height: 18),

                          const Text(
                            'Select a Shop',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(height: 8),

                          Text(
                            'Select a shop to view its workers.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    )
                  // =====================================================
                  // LOADING WORKERS
                  // =====================================================
                  else if (isLoadingWorkers)
                    const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  // =====================================================
                  // EMPTY
                  // =====================================================
                  else if (filteredWorkers.isEmpty)
                    emptyState()
                  // =====================================================
                  // WORKER LIST
                  // =====================================================
                  else
                    ...filteredWorkers.map((worker) => workerCard(worker)),
                ],
              ),
            ),

      // ===============================================================
      // ADD WORKER
      // ===============================================================
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,

        onPressed: selectedShopId == null
            ? () {
                showMessage('Please select a shop first', isError: true);
              }
            : () => saveWorker(),

        backgroundColor: Color(0xff00A6C7),
        foregroundColor: Colors.white,

        icon: const Icon(Icons.person_add_alt_1),

        label: const Text('Add Worker'),
      ),
    );
  }
}
