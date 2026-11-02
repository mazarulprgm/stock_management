import 'package:flutter/material.dart';

import '../main.dart';
import 'job_details_screen.dart';
import 'add_job_screen.dart';

class JobsScreen extends StatefulWidget {
  const JobsScreen({super.key});

  @override
  State<JobsScreen> createState() => _JobsScreenState();
}

class _JobsScreenState extends State<JobsScreen> {
  List<Map<String, dynamic>> jobs = [];

  bool loading = true;
  bool deleting = false;

  String? errorMessage;
  String searchText = '';

  @override
  void initState() {
    super.initState();
    fetchJobs();
  }

  // ==================================================
  // LOAD JOBS
  // ==================================================

  Future<void> fetchJobs() async {
    try {
      setState(() {
        loading = true;
        errorMessage = null;
      });

      final response = await supabase
          .from('jobs')
          .select()
          .order('created_at', ascending: false);

      if (!mounted) return;

      setState(() {
        jobs = List<Map<String, dynamic>>.from(response);
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loading = false;
        errorMessage = e.toString();
      });
    }
  }

  // ==================================================
  // OPEN ADD JOB SCREEN
  // ==================================================

  Future<void> openAddJobScreen() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const AddJobScreen()),
    );

    if (!mounted) return;

    if (result == true) {
      await fetchJobs();
    }
  }

  // ==================================================
  // OPEN JOB DETAILS
  // ==================================================

  Future<void> openJobDetails(Map<String, dynamic> job) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => JobDetailsScreen(job: job)),
    );

    if (mounted) {
      await fetchJobs();
    }
  }

  // ==================================================
  // DELETE JOB
  // ==================================================

  Future<void> deleteJob(Map<String, dynamic> job) async {
    final jobId = job['id']?.toString();

    if (jobId == null || jobId.isEmpty) {
      _showMessage('Job ID not found', isError: true);
      return;
    }

    final jobNo = job['job_no']?.toString() ?? 'this job';

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.delete_forever_rounded,
                  color: Colors.red.shade700,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Delete Job?',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Text(
            '$jobNo  Delete permanently?\n\n'
            'Undo is impossible।',
            style: const TextStyle(height: 1.5),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade600,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              icon: const Icon(Icons.delete_outline_rounded),
              label: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      setState(() {
        deleting = true;
      });

      await supabase.from('jobs').delete().eq('id', jobId);

      if (!mounted) return;

      setState(() {
        jobs.removeWhere((item) => item['id']?.toString() == jobId);
        deleting = false;
      });

      _showMessage('Job Delete successfully');
    } catch (e) {
      if (!mounted) return;

      setState(() {
        deleting = false;
      });

      _showMessage('Job Delete unsuccessful: $e', isError: true);
    }
  }

  // ==================================================
  // SEARCH JOBS
  // ==================================================

  List<Map<String, dynamic>> get filteredJobs {
    if (searchText.trim().isEmpty) {
      return jobs;
    }

    final query = searchText.toLowerCase().trim();

    return jobs.where((job) {
      final jobNo = job['job_no']?.toString().toLowerCase() ?? '';

      final customer = job['customer_name']?.toString().toLowerCase() ?? '';

      final title = job['job_title']?.toString().toLowerCase() ?? '';

      final status = job['status']?.toString().toLowerCase() ?? '';

      return jobNo.contains(query) ||
          customer.contains(query) ||
          title.contains(query) ||
          status.contains(query);
    }).toList();
  }

  // ==================================================
  // FORMAT DATE
  // ==================================================

  String formatDate(dynamic value) {
    if (value == null) return '-';

    try {
      final date = DateTime.parse(value.toString());

      return '${date.day.toString().padLeft(2, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.year}';
    } catch (_) {
      return value.toString();
    }
  }

  // ==================================================
  // STATUS COLOR
  // ==================================================

  Color statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return const Color(0xff16a34a);

      case 'cancelled':
      case 'canceled':
        return const Color(0xffdc2626);

      case 'pending':
        return const Color(0xffd97706);

      case 'running':
      case 'in progress':
        return const Color(0xff2563eb);

      default:
        return const Color(0xff64748b);
    }
  }

  IconData statusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return Icons.check_circle_rounded;

      case 'cancelled':
      case 'canceled':
        return Icons.cancel_rounded;

      case 'pending':
        return Icons.schedule_rounded;

      case 'running':
      case 'in progress':
        return Icons.autorenew_rounded;

      default:
        return Icons.info_outline_rounded;
    }
  }

  // ==================================================
  // SHOW MESSAGE
  // ==================================================

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: Colors.white,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }

  // ==================================================
  // STATISTIC CARD
  // ==================================================

  Widget summaryCard({
    required String title,
    required String value,
    required IconData icon,
    required List<Color> colors,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: colors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: colors.last.withOpacity(0.20),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.20),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: Colors.white, size: 24),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    value,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================================================
  // JOB CARD
  // ==================================================

  Widget jobCard(Map<String, dynamic> job) {
    final jobNo = job['job_no']?.toString() ?? '-';

    final customer = job['customer_name']?.toString() ?? '-';

    final title = job['job_title']?.toString() ?? '-';

    final status = job['status']?.toString() ?? 'Pending';

    final createdAt = job['created_at'];

    final color = statusColor(status);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Color(0xff00A6C7),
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
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => openJobDetails(job),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color.withOpacity(0.85), color],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: color.withOpacity(0.25),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.work_history_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            jobNo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Color(0xff172033),
                            ),
                          ),
                        ),

                        const SizedBox(width: 8),

                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(statusIcon(status), size: 13, color: color),
                              const SizedBox(width: 4),
                              Text(
                                status,
                                style: TextStyle(
                                  color: color,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xff374151),
                        height: 1.3,
                      ),
                    ),

                    const SizedBox(height: 10),

                    Row(
                      children: [
                        const Icon(
                          Icons.person_outline_rounded,
                          size: 16,
                          color: Color(0xff64748b),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            customer,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xff64748b),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 6),

                    Row(
                      children: [
                        const Icon(
                          Icons.calendar_month_outlined,
                          size: 15,
                          color: Color(0xff94a3b8),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          formatDate(createdAt),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xff94a3b8),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 6),

              PopupMenuButton<String>(
                tooltip: 'Job Options',
                icon: const Icon(
                  Icons.more_vert_rounded,
                  color: Colors.white,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                onSelected: (value) {
                  if (value == 'open') {
                    openJobDetails(job);
                  } else if (value == 'delete') {
                    deleteJob(job);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem<String>(
                    value: 'open',
                    child: Row(
                      children: [
                        Icon(Icons.open_in_new_rounded, size: 20),
                        SizedBox(width: 10),
                        Text('Open Details'),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline_rounded,
                          size: 20,
                          color: Colors.red.shade700,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Delete Job',
                          style: TextStyle(
                            color: Colors.red.shade700,
                            fontWeight: FontWeight.w600,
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

  // ==================================================
  // EMPTY VIEW
  // ==================================================

  Widget emptyJobView() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 80),
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            color: Colors.indigo.shade50,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.work_off_rounded,
            size: 50,
           color: Color(0xff00A6C7),
          ),
        ),
        const SizedBox(height: 18),
        const Center(
          child: Text(
            'No Job found',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xff1e293b),
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Center(
          child: Text(
            'Create new Job',
            style: TextStyle(color: Color(0xff64748b)),
          ),
        ),
        const SizedBox(height: 22),
        Center(
          child: ElevatedButton.icon(
            onPressed: openAddJobScreen,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Create first Job'),
            style: ElevatedButton.styleFrom(
              backgroundColor:  Color(0xff00A6C7),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ==================================================
  // ERROR VIEW
  // ==================================================

  Widget errorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.cloud_off_rounded,
                color: Colors.red.shade600,
                size: 42,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Can not load Jobs',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              errorMessage ?? 'Unknown error',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: fetchJobs,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  // ==================================================
  // BUILD
  // ==================================================

  @override
  Widget build(BuildContext context) {
    final totalJobs = jobs.length;

    final pendingJobs = jobs.where((job) {
      final status = job['status']?.toString().toLowerCase() ?? '';
      return status == 'pending';
    }).length;

    final runningJobs = jobs.where((job) {
      final status = job['status']?.toString().toLowerCase() ?? '';
      return status == 'running' || status == 'in progress';
    }).length;

    final completedJobs = jobs.where((job) {
      final status = job['status']?.toString().toLowerCase() ?? '';
      return status == 'completed';
    }).length;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,

      body: SafeArea(
        child: Column(
          children: [
            // ==================================================
            // COLORFUL HEADER
            // ==================================================

            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
              decoration: const BoxDecoration(
                 color:  Color(0xff006994),

                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(30),
                  bottomRight: Radius.circular(30),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Job Management',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 25,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: 5),
                            Text(
                              'Manage and monitor all jobs',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: IconButton(
                          onPressed: fetchJobs,
                          tooltip: 'Refresh Jobs',
                          icon: const Icon(
                            Icons.refresh_rounded,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 22),

                  Row(
                    children: [
                      summaryCard(
                        title: 'Total',
                        value: totalJobs.toString(),
                        icon: Icons.workspaces_rounded,
                        colors: const [Color(0xff00A6C7), Color(0xff00A6C7)],
                      ),
                      const SizedBox(width: 10),
                      summaryCard(
                        title: 'Running',
                        value: runningJobs.toString(),
                        icon: Icons.autorenew_rounded,
                        colors: const [Color(0xff00A6C7), Color(0xff00A6C7)],
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  Row(
                    children: [
                      summaryCard(
                        title: 'Pending',
                        value: pendingJobs.toString(),
                        icon: Icons.schedule_rounded,
                        colors: const [Color(0xff00A6C7), Color(0xff00A6C7)],
                      ),
                      const SizedBox(width: 10),
                      summaryCard(
                        title: 'Completed',
                        value: completedJobs.toString(),
                        icon: Icons.check_circle_rounded,
                        colors: const [Color(0xff00A6C7), Color(0xff00A6C7)],
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // ==================================================
            // SEARCH AND ADD BUTTON
            // ==================================================
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      onChanged: (value) {
                        setState(() {
                          searchText = value;
                        });
                      },
                      decoration: InputDecoration(
                        hintText: 'Search job no, customer or title',
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: Color(0xff6366f1),
                        ),
                        suffixIcon: searchText.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  setState(() {
                                    searchText = '';
                                  });
                                },
                                icon: const Icon(Icons.clear_rounded),
                              )
                            : null,
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 15,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: BorderSide(color: Colors.grey.shade200),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: const BorderSide(
                            color: Color(0xff6366f1),
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 10),

                  Container(
                    decoration: BoxDecoration(

                    color: const Color(0xff00A6C7),

                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: IconButton(
                      onPressed: openAddJobScreen,
                      tooltip: 'New Job',
                      icon: const Icon(
                        Icons.add_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ==================================================
            // CONTENT
            // ==================================================
            Expanded(
              child: loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xff00A6C7),
                      ),
                    )
                  : errorMessage != null
                  ? errorView()
                  : RefreshIndicator(
                      color: const Color(0xff00A6C7),
                      onRefresh: fetchJobs,
                      child: filteredJobs.isEmpty
                          ? emptyJobView()
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                              physics: const AlwaysScrollableScrollPhysics(),
                              itemCount: filteredJobs.length,
                              itemBuilder: (context, index) {
                                return jobCard(filteredJobs[index]);
                              },
                            ),
                    ),
            ),

            if (deleting)
              const LinearProgressIndicator(color: Colors.red, minHeight: 3),
          ],
        ),
      ),
    );
  }
}
