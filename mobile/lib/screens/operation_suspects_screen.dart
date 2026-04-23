import 'package:flutter/material.dart';
import '../services/api_client.dart';
import 'suspect_registration_screen.dart';

class OperationSuspectsScreen extends StatefulWidget {
  const OperationSuspectsScreen({super.key, required this.operationId, required this.apiClient});
  final int operationId;
  final ApiClient apiClient;

  @override
  State<OperationSuspectsScreen> createState() => _OperationSuspectsScreenState();
}

class _OperationSuspectsScreenState extends State<OperationSuspectsScreen> {
  List<dynamic> _suspects = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchSuspects();
  }

  Future<void> _fetchSuspects() async {
    setState(() => _loading = true);
    try {
      final op = await widget.apiClient.getOperation(widget.operationId);
      setState(() {
        _suspects = op['operation_suspects'] ?? [];
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F7),
      appBar: AppBar(
        title: const Text('Suspeitos da Operação'),
        elevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _suspects.isEmpty
              ? _buildEmptyState()
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _suspects.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final s = _suspects[index];
                    return Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(15),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFFFEBEE),
                          child: Icon(Icons.person, color: Colors.red),
                        ),
                        title: Text(s['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('Apelido: ${s['nickname'] ?? 'N/A'} • CPF: ${s['cpf'] ?? 'N/A'}'),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: s['team'] != null ? Colors.green[50] : Colors.orange[50],
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            s['team_name'] ?? 'Sem equipe',
                            style: TextStyle(
                              color: s['team'] != null ? Colors.green[700] : Colors.orange[700],
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => SuspectRegistrationScreen(
                operationId: widget.operationId,
                apiClient: widget.apiClient,
              ),
            ),
          );
          if (result == true) _fetchSuspects();
        },
        label: const Text('Novo Suspeito'),
        icon: const Icon(Icons.person_add),
        backgroundColor: pcdfGold,
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.person_off_outlined, size: 80, color: Colors.grey[300]),
          const SizedBox(height: 16),
          const Text('Nenhum suspeito cadastrado', style: TextStyle(fontSize: 18, color: Colors.grey, fontWeight: FontWeight.w500)),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => SuspectRegistrationScreen(
                    operationId: widget.operationId,
                    apiClient: widget.apiClient,
                  ),
                ),
              );
              if (result == true) _fetchSuspects();
            },
            icon: const Icon(Icons.add),
            label: const Text('Cadastrar Primeiro Suspeito'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFBEA55A),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }
}
