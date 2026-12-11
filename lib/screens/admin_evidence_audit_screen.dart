import 'package:flutter/material.dart';

import '../services/backend_api.dart';

class AdminEvidenceAuditScreen extends StatefulWidget {
  const AdminEvidenceAuditScreen({super.key});

  @override
  State<AdminEvidenceAuditScreen> createState() =>
      _AdminEvidenceAuditScreenState();
}

class _AdminEvidenceAuditScreenState extends State<AdminEvidenceAuditScreen> {
  late Future<List<Map<String, dynamic>>> _entries;

  @override
  void initState() {
    super.initState();
    _entries = BackendApi.instance.evidenceAccessAudit();
  }

  void _refresh() {
    setState(() => _entries = BackendApi.instance.evidenceAccessAudit());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Evidence access audit'),
        actions: [
          IconButton(
            onPressed: _refresh,
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _entries,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text('Could not load audit records: ${snapshot.error}'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final entries = snapshot.data!;
          if (entries.isEmpty) {
            return const Center(child: Text('No exceptional evidence access.'));
          }
          return ListView.builder(
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final item = entries[index];
              return ListTile(
                leading: const Icon(Icons.fact_check_outlined),
                title: Text('Evidence #${item['evidence_id']}'),
                subtitle: Text(
                  'Administrator account #${item['administrator_account_id'] ?? 'unknown'}\n'
                  'Reason: ${item['reason'] ?? 'Not recorded'}\n'
                  'Accessed: ${item['created_at']}',
                ),
                isThreeLine: true,
              );
            },
          );
        },
      ),
    );
  }
}
