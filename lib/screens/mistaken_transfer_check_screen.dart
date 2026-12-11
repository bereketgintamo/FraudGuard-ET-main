import 'package:flutter/material.dart';
import '../l10n.dart';
import '../services/backend_api.dart';

class MistakenTransferCheckScreen extends StatefulWidget {
  const MistakenTransferCheckScreen({super.key});

  @override
  State<MistakenTransferCheckScreen> createState() =>
      _MistakenTransferCheckScreenState();
}

class _MistakenTransferCheckScreenState
    extends State<MistakenTransferCheckScreen> {
  final _reference = TextEditingController();
  final _recipientAccount = TextEditingController();
  final _senderPhone = TextEditingController();
  late Future<List<Map<String, dynamic>>> _providers;
  String? _provider;
  Map<String, dynamic>? _result;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _providers = _loadProviders();
  }

  Future<List<Map<String, dynamic>>> _loadProviders() async {
    final configured = await BackendApi.instance.bankProviderChoices();
    final available = await BackendApi.instance.availableProviders();
    final providers = <String, Map<String, dynamic>>{};
    for (final item in configured) {
      providers[item['id'] as String] = {
        'id': item['id'],
        'name': item['name'],
      };
    }
    for (final item in available) {
      providers.putIfAbsent(item['id'] as String, () => item);
    }
    return providers.values.toList()
      ..sort((left, right) =>
          (left['name'] as String).compareTo(right['name'] as String));
  }

  @override
  void dispose() {
    _reference.dispose();
    _recipientAccount.dispose();
    _senderPhone.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (_provider == null ||
        _reference.text.trim().isEmpty ||
        _recipientAccount.text.trim().isEmpty ||
        _senderPhone.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L.t('mistaken_transfer_fill_fields'))),
      );
      return;
    }
    setState(() {
      _checking = true;
      _result = null;
    });
    try {
      final result = await BackendApi.instance.checkMistakenTransfer(
        provider: _provider!,
        reference: _reference.text.trim(),
        recipientAccount: _recipientAccount.text.trim(),
        senderPhone: _senderPhone.text.trim(),
      );
      if (mounted) setState(() => _result = result);
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${L.t('unexpected_error_retry')}: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  String _ledgerLabel(String? status) => switch (status) {
        'settled' => L.t('mistaken_ledger_settled'),
        'pending' => L.t('mistaken_ledger_pending'),
        'account_mismatch' => L.t('mistaken_ledger_account_mismatch'),
        'not_confirmed' => L.t('mistaken_ledger_not_confirmed'),
        _ => L.t('mistaken_ledger_unavailable'),
      };

  Color _resultColor(String? status, bool senderRiskMatch) {
    if (senderRiskMatch ||
        status == 'account_mismatch' ||
        status == 'not_confirmed') {
      return Colors.red.shade900;
    }
    if (status == 'settled') return Colors.green.shade800;
    return Colors.orange.shade900;
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final ledgerStatus = result?['ledger_status'] as String?;
    final senderRiskMatch = result?['sender_risk_match'] == true;
    return Scaffold(
      appBar: AppBar(title: Text(L.t('mistaken_transfer_title'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            color: Theme.of(context).colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                L.t('mistaken_transfer_protocol'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 16),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _providers,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text(
                  '${L.t('bank_load_fail')}: ${snapshot.error}',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                );
              }
              if (!snapshot.hasData) {
                return const LinearProgressIndicator();
              }
              final providers = snapshot.data!;
              if (providers.isEmpty) return Text(L.t('no_banks_supported'));
              _provider ??= providers.first['id'] as String;
              return DropdownButtonFormField<String>(
                initialValue: _provider,
                decoration: InputDecoration(
                  labelText: L.t('bank_provider'),
                  prefixIcon: const Icon(Icons.account_balance),
                ),
                items: providers
                    .map(
                      (item) => DropdownMenuItem(
                        value: item['id'] as String,
                        child: Text(item['name'] as String),
                      ),
                    )
                    .toList(),
                onChanged: _checking
                    ? null
                    : (value) => setState(() => _provider = value),
              );
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reference,
            decoration: InputDecoration(
              labelText: L.t('mistaken_transfer_reference'),
              prefixIcon: const Icon(Icons.receipt_long),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _recipientAccount,
            decoration: InputDecoration(
              labelText: L.t('mistaken_transfer_account'),
              prefixIcon: const Icon(Icons.account_box_outlined),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _senderPhone,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: L.t('mistaken_transfer_sender_phone'),
              prefixIcon: const Icon(Icons.phone),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _checking ? null : _check,
            icon: const Icon(Icons.fact_check_outlined),
            label: Text(
              _checking
                  ? L.t('checking')
                  : L.t('mistaken_transfer_check_button'),
            ),
          ),
          if (_checking) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ],
          if (result != null) ...[
            const SizedBox(height: 16),
            Card(
              color: _resultColor(ledgerStatus, senderRiskMatch),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _ledgerLabel(ledgerStatus),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      senderRiskMatch
                          ? L.t('mistaken_sender_reported')
                          : L.t('mistaken_sender_no_match'),
                      style: const TextStyle(color: Colors.white),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      L.t('mistaken_transfer_no_match_caveat'),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            L.t('mistaken_transfer_safe_steps'),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          Text(L.t('mistaken_transfer_provider_note')),
        ],
      ),
    );
  }
}
