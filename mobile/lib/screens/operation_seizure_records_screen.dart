import 'dart:async';
import 'package:flutter/material.dart';

import '../services/api_client.dart';
import 'seizure_record_editor_screen.dart';

class OperationSeizureRecordsScreen extends StatefulWidget {
  const OperationSeizureRecordsScreen({
    super.key,
    required this.operationId,
    required this.apiClient,
  });

  final int operationId;
  final ApiClient apiClient;

  @override
  State<OperationSeizureRecordsScreen> createState() =>
      _OperationSeizureRecordsScreenState();
}

class _OperationSeizureRecordsScreenState
    extends State<OperationSeizureRecordsScreen> {
  List<Map<String, dynamic>> _records = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasNextPage = false;
  int _page = 1;
  int _totalRecords = 0;
  String? _statusFilter;
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _fetchRecords();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      _fetchRecords();
    });
  }

  Future<void> _fetchRecords() async {
    setState(() => _loading = true);
    try {
      // API needs to support 'search' for suspect name and 'status'
      // We already added 'search' (for suspect name) and 'status' is supported in backend
      final page = await widget.apiClient.listSeizureRecordsPage(
        operationId: widget.operationId,
        status: _statusFilter,
        search:
            _searchController.text.isNotEmpty ? _searchController.text : null,
      );

      if (!mounted) return;
      setState(() {
        _records = page.results;
        _page = 1;
        _totalRecords = page.count;
        _hasNextPage = page.hasNext;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ERRO AO CARREGAR AUTOS: $e'.toUpperCase())),
      );
    }
  }

  Future<void> _loadMoreRecords() async {
    if (_loadingMore || !_hasNextPage) return;

    setState(() => _loadingMore = true);
    try {
      final nextPage = _page + 1;
      final page = await widget.apiClient.listSeizureRecordsPage(
        operationId: widget.operationId,
        status: _statusFilter,
        search:
            _searchController.text.isNotEmpty ? _searchController.text : null,
        page: nextPage,
      );

      if (!mounted) return;
      setState(() {
        _records = [..._records, ...page.results];
        _page = nextPage;
        _totalRecords = page.count;
        _hasNextPage = page.hasNext;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('ERRO AO CARREGAR MAIS AUTOS: $e'.toUpperCase())),
      );
    }
  }

  Future<void> _openRecord(Map<String, dynamic> record) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SeizureRecordEditorScreen(
          apiClient: widget.apiClient,
          seizureRecordId: record['id'] as int,
        ),
      ),
    );
    await _fetchRecords();
  }

  Future<void> _deleteRecord(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('EXCLUIR AUTO'),
        content: const Text(
            'Deseja realmente excluir este auto de apreensão? Esta ação não pode ser desfeita.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('CANCELAR')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('EXCLUIR'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await widget.apiClient.deleteSeizureRecord(id);
      if (!mounted) return;
      await _fetchRecords();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ERRO AO EXCLUIR AUTO: $e'.toUpperCase())),
      );
    }
  }

  String _formatDate(DateTime? dateTime) {
    if (dateTime == null) return '-';
    final day = dateTime.day.toString().padLeft(2, '0');
    final month = dateTime.month.toString().padLeft(2, '0');
    final year = dateTime.year.toString();
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$day/$month/$year $hour:$minute';
  }

  String _formatDateOnly(DateTime? dateTime) {
    if (dateTime == null) return '-';
    final day = dateTime.day.toString().padLeft(2, '0');
    final month = dateTime.month.toString().padLeft(2, '0');
    final year = dateTime.year.toString();
    return '$day/$month/$year';
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F7),
      appBar: AppBar(
        title: const Text('GESTÃO DE AUTOS'),
        elevation: 0,
      ),
      body: Column(
        children: [
          _buildFilters(pcdfGold),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: pcdfGold))
                : RefreshIndicator(
                    onRefresh: _fetchRecords,
                    child: _records.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.assignment_late_outlined,
                                    size: 64, color: Colors.grey.shade300),
                                const SizedBox(height: 16),
                                Text(
                                  'NENHUM AUTO ENCONTRADO',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.grey.shade500),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: _records.length + 1,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              if (index == _records.length) {
                                return _buildLoadMoreControl(pcdfGold);
                              }
                              final record = _records[index];
                              return _buildRecordCard(record, pcdfGold);
                            },
                          ),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => SeizureRecordEditorScreen(
                apiClient: widget.apiClient,
                operationId: widget.operationId,
              ),
            ),
          );
          _fetchRecords();
        },
        backgroundColor: pcdfGold,
        icon: const Icon(Icons.assignment_add),
        label: const Text('NOVO AUTO',
            style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.1)),
      ),
    );
  }

  Widget _buildLoadMoreControl(Color gold) {
    if (!_hasNextPage) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            'EXIBINDO ${_records.length} DE $_totalRecords AUTOS',
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: _loadingMore ? null : _loadMoreRecords,
        icon: _loadingMore
            ? SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: gold),
              )
            : const Icon(Icons.expand_more),
        label: Text(
          _loadingMore ? 'CARREGANDO...' : 'CARREGAR MAIS AUTOS',
          style:
              const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.0),
        ),
      ),
    );
  }

  Widget _buildFilters(Color gold) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        children: [
          TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: 'BUSCAR POR NOME DO ALVO...',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 20),
                      onPressed: () {
                        _searchController.clear();
                        _fetchRecords();
                      })
                  : null,
              filled: true,
              fillColor: Colors.grey.shade100,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none),
              contentPadding: EdgeInsets.zero,
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _filterChip(null, 'TODOS'),
                const SizedBox(width: 8),
                _filterChip('DRAFT', 'RASCUNHO'),
                const SizedBox(width: 8),
                _filterChip('REVIEW', 'EM REVISÃO'),
                const SizedBox(width: 8),
                _filterChip('CLOSED', 'ENCERRADO'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String? value, String label) {
    final isSelected = _statusFilter == value;
    const pcdfGold = Color(0xFFBEA55A);

    return ChoiceChip(
      label: Text(label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: isSelected ? Colors.white : Colors.grey.shade700,
          )),
      selected: isSelected,
      onSelected: (selected) {
        setState(() => _statusFilter = selected ? value : null);
        _fetchRecords();
      },
      selectedColor: pcdfGold,
      backgroundColor: Colors.grey.shade100,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }

  Widget _buildRecordCard(Map<String, dynamic> record, Color gold) {
    final suspectDisplay =
        (record['suspect_display'] as Map<String, dynamic>?)?['name']
                ?.toString() ??
            'NÃO IDENTIFICADO';
    final status = record['status']?.toString() ?? 'DRAFT';
    final itemsCount = (record['items_count'] as int?) ?? 0;
    final id = record['id'] as int;
    final date = DateTime.tryParse(record['created_at']?.toString() ?? '');
    final dateStr = _formatDateOnly(date);
    final closedAt = DateTime.tryParse(record['closed_at']?.toString() ?? '');
    final approverName =
        (record['approver_name']?.toString().trim().isNotEmpty ?? false)
            ? record['approver_name'].toString()
            : 'NÃO INFORMADO';

    Color statusColor;
    String statusLabel;
    switch (status) {
      case 'CLOSED':
        statusColor = Colors.green;
        statusLabel = 'ENCERRADO';
        break;
      case 'REVIEW':
        statusColor = Colors.orange;
        statusLabel = 'EM REVISÃO';
        break;
      default:
        statusColor = Colors.blueGrey;
        statusLabel = 'RASCUNHO';
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: InkWell(
        onTap: () => _openRecord(record),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      suspectDisplay.toUpperCase(),
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          letterSpacing: 0.3),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                              color: statusColor, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          statusLabel,
                          style: TextStyle(
                              color: statusColor,
                              fontSize: 10,
                              fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '$dateStr • $itemsCount ITENS',
                          style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 10,
                              fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                    if (status == 'CLOSED') ...[
                      const SizedBox(height: 6),
                      Text(
                        'APROVADOR: ${approverName.toUpperCase()}',
                        style: TextStyle(
                          color: Colors.grey.shade700,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'ENCERRADO EM: ${_formatDate(closedAt)}',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (status == 'DRAFT')
                    IconButton(
                      icon: const Icon(Icons.delete_outline,
                          color: Colors.redAccent, size: 20),
                      onPressed: () => _deleteRecord(id),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  const SizedBox(width: 12),
                  const Icon(Icons.chevron_right, color: Colors.grey, size: 20),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
