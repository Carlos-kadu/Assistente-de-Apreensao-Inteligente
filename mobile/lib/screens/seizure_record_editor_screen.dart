import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api_client.dart';
import 'seizure_checklist_selector_screen.dart';
import 'suspect_registration_screen.dart';
import 'seizure_registration_screen.dart';

class SeizureRecordEditorScreen extends StatefulWidget {
  const SeizureRecordEditorScreen({
    super.key,
    required this.apiClient,
    this.seizureRecordId,
    this.operationId,
    this.initialSuspectId,
  });

  final ApiClient apiClient;
  final int? seizureRecordId;
  final int? operationId;
  final int? initialSuspectId;

  @override
  State<SeizureRecordEditorScreen> createState() =>
      _SeizureRecordEditorScreenState();
}

class _SeizureRecordEditorScreenState extends State<SeizureRecordEditorScreen> {
  Map<String, dynamic>? _record;
  bool _loading = true;
  bool _savingRecord = false;
  bool _submittingRecord = false;
  bool _approvingRecord = false;
  bool _rejectingRecord = false;
  bool _canApproveRecord = false;
  int? _currentUserId;
  List<Map<String, dynamic>> _suspects = [];
  bool _loadingSuspects = false;
  String _suspectQuery = '';
  int? _draftSuspectId;
  final TextEditingController _documentNumberController =
      TextEditingController();
  final TextEditingController _processNumberController =
      TextEditingController();
  final TextEditingController _protocolNumberController =
      TextEditingController();
  final TextEditingController _warrantNumberController =
      TextEditingController();
  final TextEditingController _issuingCourtController =
      TextEditingController();
  final TextEditingController _judgeNameController = TextEditingController();
  final TextEditingController _diligenceDateController =
      TextEditingController();
  final TextEditingController _diligenceCityController =
      TextEditingController();
  final TextEditingController _diligenceAddressController =
      TextEditingController();
  final TextEditingController _linkedPersonController =
      TextEditingController();
  final TextEditingController _authorityNameController =
      TextEditingController();
  final TextEditingController _authorityRegistrationController =
      TextEditingController();
  final TextEditingController _teamNameController = TextEditingController();
  final TextEditingController _complementaryNotesController =
      TextEditingController();
  final TextEditingController _forcedEntryNotesController =
      TextEditingController();
  final TextEditingController _forceAgainstPropertyNotesController =
      TextEditingController();
  final TextEditingController _residentAbsentNotesController =
      TextEditingController();
  final TextEditingController _residentNameController = TextEditingController();
  final TextEditingController _residentCpfController = TextEditingController();
  final TextEditingController _residentRgController = TextEditingController();
  final TextEditingController _residentParent1Controller =
      TextEditingController();
  final TextEditingController _residentParent2Controller =
      TextEditingController();
  final TextEditingController _residentPhoneController = TextEditingController();
  final List<Map<String, TextEditingController>> _witnessControllers = [];
  final TextEditingController _absentWitnessNameController =
      TextEditingController();
  final TextEditingController _absentWitnessCpfController =
      TextEditingController();
  final TextEditingController _absentWitnessRgController = TextEditingController();
  final TextEditingController _absentWitnessParent1Controller =
      TextEditingController();
  final TextEditingController _absentWitnessParent2Controller =
      TextEditingController();
  final TextEditingController _absentWitnessPhoneController =
      TextEditingController();
  bool? _forcedEntryRequired;
  bool? _forceAgainstPropertyRequired;
  bool? _residentAbsent;
  bool? _residentPresent;
  List<Map<String, String>> _officers = [];

  @override
  void initState() {
    super.initState();
    _draftSuspectId = widget.initialSuspectId;
    _fetchCurrentUser();
    if (widget.seizureRecordId == null) {
      _loading = false;
      if (_draftSuspectId != null) {
        _fetchSuspects();
      }
    } else {
      _fetchRecord();
    }
  }

  Future<void> _fetchCurrentUser() async {
    try {
      final user = await widget.apiClient.getCurrentUser();
      if (!mounted) return;
      setState(() => _currentUserId = user['id'] as int?);
    } catch (_) {}
  }

  Future<void> _fetchRecord() async {
    final seizureRecordId = widget.seizureRecordId ??
        (_record != null ? _record!['id'] as int : null);
    if (seizureRecordId == null) return;
    setState(() => _loading = true);
    try {
      final record = await widget.apiClient.getSeizureRecord(seizureRecordId);
      if (!mounted) return;
      setState(() {
        _record = record;
        _draftSuspectId = record['suspect'] as int?;
        _loading = false;
      });
      _hydratePdfFields(record);
      await _loadApprovalPermissionForRecord(record);
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ERRO AO CARREGAR AUTO: $e'.toUpperCase())),
      );
    }
  }

  Future<void> _fetchRecordById(int id) async {
    setState(() => _loading = true);
    try {
      final record = await widget.apiClient.getSeizureRecord(id);
      if (!mounted) return;
      setState(() {
        _record = record;
        _draftSuspectId = record['suspect'] as int?;
        _loading = false;
      });
      _hydratePdfFields(record);
      await _loadApprovalPermissionForRecord(record);
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ERRO AO ATUALIZAR AUTO: $e'.toUpperCase())),
      );
    }
  }

  Future<int?> _ensureRecordSaved() async {
    if (widget.seizureRecordId != null) return widget.seizureRecordId;
    if (_record != null) return _record!['id'] as int;

    final operationId = widget.operationId;
    if (operationId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('NÃO FOI POSSÍVEL IDENTIFICAR A OPERAÇÃO DO AUTO')),
      );
      return null;
    }

    setState(() => _savingRecord = true);
    try {
      final created = await widget.apiClient.createSeizureRecord(
        operationId: operationId,
        suspectId: _draftSuspectId,
      );
      if (!mounted) return null;
      setState(() {
        _record = created;
        _savingRecord = false;
      });
      return created['id'] as int;
    } catch (e) {
      if (!mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ERRO AO SALVAR AUTO: $e'.toUpperCase())),
      );
      setState(() => _savingRecord = false);
      return null;
    }
  }

  Future<void> _addItem() async {
    final seizureRecordId = await _ensureRecordSaved();
    if (seizureRecordId == null) return;

    final operationId = (_record?['operation'] as int?) ?? widget.operationId;
    if (operationId == null) return;

    final String? action = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('ADICIONAR ITEM AO AUTO'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'new'),
            child: const ListTile(
              leading: Icon(Icons.add_circle_outline, color: Color(0xFFBEA55A)),
              title: Text('CADASTRAR NOVO OBJETO'),
              subtitle: Text('Abre a seleção de checklists'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'rescue'),
            child: const ListTile(
              leading: Icon(Icons.history_edu, color: Color(0xFFBEA55A)),
              title: Text('ITEM JÁ CADASTRADO'),
              subtitle: Text('Busca um objeto que já passou pelo sistema'),
            ),
          ),
        ],
      ),
    );

    if (action == 'new') {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => SeizureChecklistSelectorScreen(
            apiClient: widget.apiClient,
            operationId: operationId,
            seizureRecordId: seizureRecordId,
            suspectId: _record?['suspect'] as int? ?? _draftSuspectId,
          ),
        ),
      );
    } else if (action == 'rescue') {
      await _showItemSearch();
    }

    await _fetchRecordById(seizureRecordId);
  }

  Future<void> _showItemSearch() async {
    // Basic item search UI
    final Map<String, dynamic>? selectedItem = await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => _ItemSearchSheet(apiClient: widget.apiClient),
    );

    if (selectedItem != null && mounted) {
      // Logic to copy item
      try {
        setState(() => _loading = true);

        // We create a new item based on the existing one
        await widget.apiClient.rescueSeizureItem(
          originalItemId: selectedItem['id'],
          targetRecordId: widget.seizureRecordId ?? _record!['id'],
        );

        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('DADOS DO ITEM IMPORTADOS COM SUCESSO')));
      } catch (e) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('ERRO AO RESGATAR: $e')));
      } finally {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _fetchSuspects() async {
    final operationId = (_record?['operation'] as int?) ?? widget.operationId;
    if (operationId == null) return;
    setState(() => _loadingSuspects = true);
    try {
      final data =
          await widget.apiClient.listSuspects(operationId: operationId);
      if (!mounted) return;
      setState(() {
        _suspects = data;
        _loadingSuspects = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingSuspects = false);
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao carregar suspeitos: $e')));
    }
  }

  Future<void> _saveRecordAndClose() async {
    final id = await _ensureRecordSaved();
    if (id != null) {
      await _saveRecordMetadata(id);
    }
    if (id != null && mounted) {
      Navigator.pop(context, _record);
    }
  }

  String _isoToBrDate(String? value) {
    if (value == null || value.trim().isEmpty) return '';
    final parts = value.trim().split('-');
    if (parts.length == 3) {
      final y = parts[0];
      final m = parts[1].padLeft(2, '0');
      final d = parts[2].padLeft(2, '0');
      return '$d/$m/$y';
    }
    return value;
  }

  String? _brToIsoDate(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    final parts = trimmed.split('/');
    if (parts.length == 3) {
      final d = parts[0].padLeft(2, '0');
      final m = parts[1].padLeft(2, '0');
      final y = parts[2];
      return '$y-$m-$d';
    }
    return trimmed;
  }

  Map<String, TextEditingController> _newWitnessControllers() {
    return {
      'name': TextEditingController(),
      'cpf': TextEditingController(),
      'rg': TextEditingController(),
      'parent_1': TextEditingController(),
      'parent_2': TextEditingController(),
      'address': TextEditingController(),
      'city': TextEditingController(),
      'phone': TextEditingController(),
    };
  }

  void _disposeWitnessControllers(Map<String, TextEditingController> witness) {
    for (final controller in witness.values) {
      controller.dispose();
    }
  }

  void _hydratePdfFields(Map<String, dynamic> record) {
    _documentNumberController.text = record['document_number']?.toString() ?? '';
    _processNumberController.text = record['process_number']?.toString() ?? '';
    _protocolNumberController.text = record['protocol_number']?.toString() ?? '';
    _warrantNumberController.text = record['warrant_number']?.toString() ?? '';
    _issuingCourtController.text = record['issuing_court']?.toString() ?? '';
    _judgeNameController.text = record['judge_name']?.toString() ?? '';
    _diligenceDateController.text =
        _isoToBrDate(record['diligence_date']?.toString());
    _diligenceCityController.text = record['diligence_city']?.toString() ?? '';
    _diligenceAddressController.text =
        record['diligence_address_text']?.toString() ?? '';
    _linkedPersonController.text = record['linked_person_text']?.toString() ?? '';
    _authorityNameController.text =
        record['authority_name_text']?.toString() ?? '';
    _authorityRegistrationController.text =
        record['authority_registration_text']?.toString() ?? '';
    _teamNameController.text = record['team_name_text']?.toString() ?? '';
    _complementaryNotesController.text =
        record['complementary_notes']?.toString() ?? '';
    _forcedEntryNotesController.text =
        record['forced_entry_notes']?.toString() ?? '';
    _forceAgainstPropertyNotesController.text =
        record['force_against_property_notes']?.toString() ?? '';
    _residentAbsentNotesController.text =
        record['resident_absent_notes']?.toString() ?? '';
    _residentNameController.text = record['resident_name']?.toString() ?? '';
    _residentCpfController.text = record['resident_cpf']?.toString() ?? '';
    _residentRgController.text = record['resident_rg']?.toString() ?? '';
    _residentParent1Controller.text =
        record['resident_parent_1']?.toString() ?? '';
    _residentParent2Controller.text =
        record['resident_parent_2']?.toString() ?? '';
    _residentPhoneController.text = record['resident_phone']?.toString() ?? '';
    _forcedEntryRequired = record['forced_entry_required'] as bool?;
    _forceAgainstPropertyRequired =
        record['force_against_property_required'] as bool?;
    _residentAbsent = record['resident_absent'] as bool?;
    _residentPresent = record['resident_present'] as bool?;
    for (final witness in _witnessControllers) {
      _disposeWitnessControllers(witness);
    }
    _witnessControllers.clear();
    final witnessesRaw = (record['witnesses_json'] as List? ?? const <dynamic>[]);
    for (final witnessRaw in witnessesRaw.whereType<Map>()) {
      final controllers = _newWitnessControllers();
      for (final key in controllers.keys) {
        controllers[key]!.text = (witnessRaw[key] ?? '').toString();
      }
      _witnessControllers.add(controllers);
    }
    final absentWitness =
        (record['absent_resident_witness_json'] as Map?) ?? const {};
    _absentWitnessNameController.text =
        (absentWitness['name'] ?? '').toString();
    _absentWitnessCpfController.text = (absentWitness['cpf'] ?? '').toString();
    _absentWitnessRgController.text = (absentWitness['rg'] ?? '').toString();
    _absentWitnessParent1Controller.text =
        (absentWitness['parent_1'] ?? '').toString();
    _absentWitnessParent2Controller.text =
        (absentWitness['parent_2'] ?? '').toString();
    _absentWitnessPhoneController.text =
        (absentWitness['phone'] ?? '').toString();
    final officersRaw = (record['officers_json'] as List? ?? const <dynamic>[]);
    _officers = officersRaw
        .whereType<Map>()
        .map((e) => {
              'name': (e['name'] ?? '').toString(),
              'registration_number': (e['registration_number'] ?? '').toString(),
            })
        .where((e) => e['name']!.trim().isNotEmpty || e['registration_number']!.trim().isNotEmpty)
        .toList();
  }

  Map<String, dynamic> _collectPdfMetadataPayload() {
    String? clean(String value) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    final payload = <String, dynamic>{};
    void putIfNotNull(String key, dynamic value) {
      if (value != null) payload[key] = value;
    }

    putIfNotNull('document_number', clean(_documentNumberController.text));
    putIfNotNull('process_number', clean(_processNumberController.text));
    putIfNotNull('protocol_number', clean(_protocolNumberController.text));
    putIfNotNull('warrant_number', clean(_warrantNumberController.text));
    putIfNotNull('issuing_court', clean(_issuingCourtController.text));
    putIfNotNull('judge_name', clean(_judgeNameController.text));
    putIfNotNull(
        'diligence_date', _brToIsoDate(_diligenceDateController.text));
    putIfNotNull('diligence_city', clean(_diligenceCityController.text));
    putIfNotNull(
        'diligence_address_text', clean(_diligenceAddressController.text));
    putIfNotNull('linked_person_text', clean(_linkedPersonController.text));
    putIfNotNull('authority_name_text', clean(_authorityNameController.text));
    putIfNotNull('authority_registration_text',
        clean(_authorityRegistrationController.text));
    putIfNotNull('team_name_text', clean(_teamNameController.text));
    putIfNotNull(
        'complementary_notes', clean(_complementaryNotesController.text));
    putIfNotNull('forced_entry_notes', clean(_forcedEntryNotesController.text));
    putIfNotNull('force_against_property_notes',
        clean(_forceAgainstPropertyNotesController.text));
    putIfNotNull(
        'resident_absent_notes', clean(_residentAbsentNotesController.text));

    if (_forcedEntryRequired != null) {
      payload['forced_entry_required'] = _forcedEntryRequired;
    }
    if (_forceAgainstPropertyRequired != null) {
      payload['force_against_property_required'] =
          _forceAgainstPropertyRequired;
    }
    if (_residentAbsent != null) {
      payload['resident_absent'] = _residentAbsent;
    }
    if (_residentPresent != null) {
      payload['resident_present'] = _residentPresent;
    }
    putIfNotNull('resident_name', clean(_residentNameController.text));
    putIfNotNull('resident_cpf', clean(_residentCpfController.text));
    putIfNotNull('resident_rg', clean(_residentRgController.text));
    putIfNotNull('resident_parent_1', clean(_residentParent1Controller.text));
    putIfNotNull('resident_parent_2', clean(_residentParent2Controller.text));
    putIfNotNull('resident_phone', clean(_residentPhoneController.text));

    final witnesses = <Map<String, String>>[];
    Map<String, String>? witnessFromControllers(
      TextEditingController name,
      TextEditingController cpf,
      TextEditingController rg,
      TextEditingController p1,
      TextEditingController p2,
      TextEditingController addr,
      TextEditingController city,
      TextEditingController phone,
    ) {
      final parsed = <String, String>{};
      void put(String key, String value) {
        final c = value.trim();
        if (c.isNotEmpty) parsed[key] = c;
      }
      put('name', name.text);
      put('cpf', cpf.text);
      put('rg', rg.text);
      put('parent_1', p1.text);
      put('parent_2', p2.text);
      put('address', addr.text);
      put('city', city.text);
      put('phone', phone.text);
      return parsed.isEmpty ? null : parsed;
    }

    for (final witness in _witnessControllers) {
      final parsed = witnessFromControllers(
        witness['name']!,
        witness['cpf']!,
        witness['rg']!,
        witness['parent_1']!,
        witness['parent_2']!,
        witness['address']!,
        witness['city']!,
        witness['phone']!,
      );
      if (parsed != null) {
        witnesses.add(parsed);
      }
    }
    payload['witnesses_json'] = witnesses;

    final absentWitness = <String, String>{};
    void putAbsent(String key, String value) {
      final c = value.trim();
      if (c.isNotEmpty) absentWitness[key] = c;
    }
    putAbsent('name', _absentWitnessNameController.text);
    putAbsent('cpf', _absentWitnessCpfController.text);
    putAbsent('rg', _absentWitnessRgController.text);
    putAbsent('parent_1', _absentWitnessParent1Controller.text);
    putAbsent('parent_2', _absentWitnessParent2Controller.text);
    putAbsent('phone', _absentWitnessPhoneController.text);
    payload['absent_resident_witness_json'] = absentWitness;

    payload['officers_json'] = _officers
        .map((e) => {
              'name': (e['name'] ?? '').trim(),
              'registration_number': (e['registration_number'] ?? '').trim(),
            })
        .where((e) => (e['name']?.toString().isNotEmpty ?? false) || (e['registration_number']?.toString().isNotEmpty ?? false))
        .toList();

    return payload;
  }

  Future<void> _saveRecordMetadata(int id) async {
    if (!_canEditRecord) return;
    await widget.apiClient.updateSeizureRecord(
      id: id,
      extraData: _collectPdfMetadataPayload(),
    );
    await _fetchRecordById(id);
  }

  Future<void> _fillFromLastRecord() async {
    final id = await _ensureRecordSaved();
    if (id == null) return;
    try {
      final updated = await widget.apiClient.fillSeizureRecordFromLastRecord(id);
      if (!mounted) return;
      setState(() {
        _record = updated;
      });
      _hydratePdfFields(updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('MANDADO, VARA E JUIZ COPIADOS DO ÚLTIMO AUTO DA OPERAÇÃO'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Não foi possível recuperar dados do auto anterior. Verifique se já existe um auto com essas informações.',
          ),
        ),
      );
    }
  }

  Future<void> _generatePdf() async {
    final int? id = (widget.seizureRecordId ?? _record?['id']) as int?;
    if (id == null) return;
    try {
      await _saveRecordMetadata(id);
      final generated = await widget.apiClient.generateSeizurePdf(id);
      if (!mounted) return;
      final fileUrl = generated['file']?.toString() ?? '';
      final downloadUrl = generated['download_url']?.toString() ?? '';
      if (fileUrl.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PDF GERADO, MAS SEM LINK DE ARQUIVO')),
        );
      } else {
        await _openGeneratedPdf(fileUrl);
        if (!mounted) return;
        if (downloadUrl.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('TOQUE EM BAIXAR PARA SALVAR O PDF'),
              action: SnackBarAction(
                label: 'BAIXAR',
                onPressed: () async {
                  await _downloadGeneratedPdf(downloadUrl);
                },
              ),
            ),
          );
        }
      }
      await _fetchRecordById(id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ERRO AO GERAR PDF: $e')),
      );
    }
  }

  String _resolveApiFileUrl(String rawUrl) {
    if (rawUrl.startsWith('http://') || rawUrl.startsWith('https://')) {
      return rawUrl;
    }
    final base = widget.apiClient.baseUrl.endsWith('/')
        ? widget.apiClient.baseUrl.substring(0, widget.apiClient.baseUrl.length - 1)
        : widget.apiClient.baseUrl;
    final path = rawUrl.startsWith('/') ? rawUrl : '/$rawUrl';
    return '$base$path';
  }

  Future<void> _openGeneratedPdf(String rawUrl) async {
    final resolvedUrl = _resolveApiFileUrl(rawUrl);
    final uri = Uri.tryParse(resolvedUrl);
    if (uri == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PDF GERADO, MAS LINK INVÁLIDO')),
      );
      return;
    }
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PDF GERADO E ABERTO')),
      );
      return;
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('PDF GERADO, MAS NÃO FOI POSSÍVEL ABRIR AUTOMATICAMENTE'),
        action: SnackBarAction(
          label: 'ABRIR',
          onPressed: () async {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          },
        ),
      ),
    );
  }

  Future<void> _downloadGeneratedPdf(String rawUrl) async {
    final resolvedUrl = _resolveApiFileUrl(rawUrl);
    final uri = Uri.tryParse(resolvedUrl);
    if (uri == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('LINK DE DOWNLOAD INVÁLIDO')),
      );
      return;
    }
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('NÃO FOI POSSÍVEL INICIAR O DOWNLOAD')),
    );
  }

  bool get _canEditRecord {
    final record = _record;
    if (record == null) return true;
    return record['status']?.toString() == 'DRAFT' &&
        record['is_locked'] != true;
  }

  bool get _isRelator {
    if (_record == null || _currentUserId == null) return false;
    return _record!['created_by'] == _currentUserId;
  }

  bool get _canDeleteRecord {
    if (_record == null) return false;
    return _record!['status']?.toString() == 'DRAFT' &&
        (_canApproveRecord || _isRelator);
  }

  Future<void> _deleteRecord() async {
    final id = _record?['id'] as int?;
    if (id == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('EXCLUIR AUTO DE APREENSÃO?'),
        content: const Text(
            'Esta ação não pode ser desfeita e todos os itens vinculados serão removidos.'),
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

    setState(() => _savingRecord = true);
    try {
      await widget.apiClient.deleteSeizureRecord(id);
      if (!mounted) return;
      Navigator.pop(context, 'deleted');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ERRO AO EXCLUIR AUTO: $e'.toUpperCase())),
      );
    } finally {
      if (mounted) setState(() => _savingRecord = false);
    }
  }

  Future<void> _showFinalizeConfirmation() async {
    final shouldFinalize = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('FINALIZAR EDIÇÃO?'),
        content: const Text(
          'Após finalizar a edição, o auto não poderá mais ser editado até passar pela revisão do aprovador.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('VOLTAR A EDITAR'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('FINALIZAR EDIÇÃO'),
          ),
        ],
      ),
    );

    if (shouldFinalize == true) {
      await _submitRecordForReview();
    }
  }

  Future<void> _submitRecordForReview() async {
    setState(() => _submittingRecord = true);
    try {
      final id = await _ensureRecordSaved();
      if (id == null) return;
      await _saveRecordMetadata(id);

      final updated = await widget.apiClient.submitSeizureRecord(id);
      if (!mounted) return;
      setState(() => _record = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('AUTO ENVIADO PARA REVISÃO')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ERRO AO FINALIZAR AUTO: $e'.toUpperCase())),
      );
    } finally {
      if (mounted) {
        setState(() => _submittingRecord = false);
      }
    }
  }

  Future<void> _loadApprovalPermissionForRecord(
      Map<String, dynamic> record) async {
    final operationId = record['operation'] as int?;
    if (operationId == null) {
      if (!mounted) return;
      setState(() => _canApproveRecord = false);
      return;
    }

    try {
      final user = await widget.apiClient.getCurrentUser();
      if (!mounted) return;
      setState(() {
        _currentUserId = user['id'] as int?;
      });

      final isDelegateOrAdmin =
          (user['role']?.toString().toLowerCase() == 'delegado') ||
              (user['is_admin'] == true) ||
              (user['is_staff'] == true) ||
              (user['is_superuser'] == true);

      if (isDelegateOrAdmin) {
        if (!mounted) return;
        setState(() => _canApproveRecord = true);
        return;
      }

      final permissions =
          await widget.apiClient.listOperationApprovalPermissions(
        operationId: operationId,
      );
      final userId = user['id'];
      final canApprove =
          permissions.any((permission) => permission['user'] == userId);
      if (!mounted) return;
      setState(() => _canApproveRecord = canApprove);
    } catch (_) {
      if (!mounted) return;
      setState(() => _canApproveRecord = false);
    }
  }

  Future<void> _approveRecord() async {
    final int? id = (widget.seizureRecordId ?? _record?['id']) as int?;
    if (id == null) return;

    setState(() => _approvingRecord = true);
    try {
      await widget.apiClient.closeSeizureRecord(id);
      if (!mounted) return;
      await _fetchRecordById(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('AUTO APROVADO E ENCERRADO COM SUCESSO')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ERRO AO APROVAR AUTO: $e'.toUpperCase())),
      );
    } finally {
      if (mounted) {
        setState(() => _approvingRecord = false);
      }
    }
  }

  Future<void> _rejectRecord() async {
    final int? id = (widget.seizureRecordId ?? _record?['id']) as int?;
    if (id == null) return;

    setState(() => _rejectingRecord = true);
    try {
      await widget.apiClient.rejectSeizureRecord(id);
      if (!mounted) return;
      await _fetchRecordById(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('AUTO REPROVADO E DEVOLVIDO PARA RASCUNHO')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ERRO AO REPROVAR AUTO: $e'.toUpperCase())),
      );
    } finally {
      if (mounted) {
        setState(() => _rejectingRecord = false);
      }
    }
  }

  Future<void> _showSuspectSelectionSheet() async {
    await _fetchSuspects();
    _suspectQuery = '';
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final filtered = _suspects.where((s) {
              if (_suspectQuery.isEmpty) return true;
              final name = (s['name'] ?? '').toString().toLowerCase();
              final nick = (s['nickname'] ?? '').toString().toLowerCase();
              final cpf = (s['cpf'] ?? '').toString().toLowerCase();
              return name.contains(_suspectQuery) ||
                  nick.contains(_suspectQuery) ||
                  cpf.contains(_suspectQuery);
            }).toList();

            return Container(
              height: MediaQuery.of(context).size.height * 0.75,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2))),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('SELECIONAR ALVO VINCULADO',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16)),
                      TextButton.icon(
                        onPressed: () async {
                          final operationId = (_record?['operation'] as int?) ??
                              widget.operationId;
                          if (operationId == null) return;

                          final result = await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => SuspectRegistrationScreen(
                                operationId: operationId,
                                apiClient: widget.apiClient,
                              ),
                            ),
                          );

                          if (result != null &&
                              result is Map<String, dynamic>) {
                            // Add new suspect to local list so header can find the name
                            setState(() {
                              _suspects.insert(0, result);
                            });

                            // New suspect created!
                            if (widget.seizureRecordId == null &&
                                _record == null) {
                              setState(
                                  () => _draftSuspectId = result['id'] as int);
                              if (!mounted) return;
                              Navigator.pop(context);
                              return;
                            }
                            final id = widget.seizureRecordId ?? _record!['id'];
                            try {
                              await widget.apiClient.updateSeizureRecord(
                                  id: id, suspectId: result['id'] as int);
                              if (!mounted) return;
                              Navigator.pop(context);
                              await _fetchRecord();
                            } catch (e) {
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                  content: Text(
                                      'Erro ao vincular novo suspeito: $e')));
                            }
                          }
                        },
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('NOVO ALVO',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold)),
                        style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFFBEA55A)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: TextField(
                      decoration: InputDecoration(
                        hintText:
                            'Pesquisar suspeito por nome, apelido ou documento',
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8)),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 14),
                      ),
                      onChanged: (v) {
                        setModalState(() {
                          _suspectQuery = v.trim().toLowerCase();
                        });
                      },
                    ),
                  ),
                  Expanded(
                    child: _loadingSuspects
                        ? const Center(child: CircularProgressIndicator())
                        : ListView(
                            children: [
                              ListTile(
                                onTap: () async {
                                  if (widget.seizureRecordId == null &&
                                      _record == null) {
                                    setState(() => _draftSuspectId = null);
                                    Navigator.pop(context);
                                    return;
                                  }
                                  final id =
                                      widget.seizureRecordId ?? _record!['id'];
                                  try {
                                    await widget.apiClient.updateSeizureRecord(
                                        id: id, clearSuspect: true);
                                    if (!mounted) return;
                                    Navigator.pop(context);
                                    await _fetchRecord();
                                  } catch (e) {
                                    if (!mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                            content: Text(
                                                'Erro ao desvincular suspeito: $e')));
                                  }
                                },
                                leading: const CircleAvatar(
                                    backgroundColor: Colors.grey,
                                    child: Icon(Icons.person_outline,
                                        color: Colors.white)),
                                title: const Text('NÃO IDENTIFICADO',
                                    style:
                                        TextStyle(fontWeight: FontWeight.bold)),
                              ),
                              const Divider(),
                              if (filtered.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 24.0),
                                  child: Center(
                                      child: Text('Nenhum suspeito encontrado',
                                          style: TextStyle(
                                              color: Colors.grey.shade600))),
                                )
                              else
                                ...filtered.map((s) {
                                  return ListTile(
                                    onTap: () async {
                                      if (widget.seizureRecordId == null &&
                                          _record == null) {
                                        setState(() =>
                                            _draftSuspectId = s['id'] as int);
                                        Navigator.pop(context);
                                        return;
                                      }
                                      final id = widget.seizureRecordId ??
                                          _record!['id'];
                                      try {
                                        await widget.apiClient
                                            .updateSeizureRecord(
                                                id: id,
                                                suspectId: s['id'] as int);
                                        if (!mounted) return;
                                        Navigator.pop(context);
                                        await _fetchRecord();
                                      } catch (e) {
                                        if (!mounted) return;
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(SnackBar(
                                                content: Text(
                                                    'Erro ao vincular suspeito: $e')));
                                      }
                                    },
                                    leading: CircleAvatar(
                                        backgroundColor: Colors.white,
                                        child: const Icon(Icons.person,
                                            color: Colors.black)),
                                    title: Text(
                                        s['name']?.toString().toUpperCase() ??
                                            '',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold)),
                                    subtitle: Text(
                                        '${s['nickname'] ?? 'SEM APELIDO'} • ${s['cpf'] ?? 'SEM DOCUMENTO'}'
                                            .toUpperCase(),
                                        style: const TextStyle(
                                            fontSize: 10, color: Colors.grey)),
                                  );
                                }).toList(),
                            ],
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);
    final items = (_record?['items'] as List? ?? const <dynamic>[]);
    final canEditRecord = _canEditRecord;

    return Scaffold(
      appBar: AppBar(
        title: const Text('AUTO DE APREENSÃO'),
        actions: [
          if (widget.seizureRecordId == null && _record == null)
            TextButton(
              onPressed: _savingRecord ? null : _saveRecordAndClose,
              child: _savingRecord
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('SALVAR RASCUNHO'),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: pcdfGold))
          : _record == null && widget.seizureRecordId != null
              ? const Center(child: Text('AUTO NÃO ENCONTRADO'))
              : Column(
                  children: [
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: _fetchRecord,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                          children: [
                            _buildHeader(),
                            const SizedBox(height: 24),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'ITENS DO AUTO (CHECKLISTS)',
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.grey,
                                      letterSpacing: 1.2),
                                ),
                                if (canEditRecord)
                                  TextButton.icon(
                                    onPressed: _addItem,
                                    icon: const Icon(Icons.add, size: 16),
                                    label: const Text('ADICIONAR ITEM',
                                        style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold)),
                                    style: TextButton.styleFrom(
                                        foregroundColor: pcdfGold),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            if (items.isEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    vertical: 40, horizontal: 20),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade50,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                      color: Colors.grey.shade200,
                                      style: BorderStyle.none),
                                ),
                                child: Column(
                                  children: [
                                    Icon(Icons.assignment_outlined,
                                        size: 48, color: Colors.grey.shade300),
                                    const SizedBox(height: 16),
                                    Text(
                                      'NENHUM ITEM ADICIONADO AINDA.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: Colors.grey.shade500),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'ADICIONE CHECKLISTS PARA COMPOR ESTE AUTO.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey.shade400),
                                    ),
                                  ],
                                ),
                              )
                            else
                              ...(items.asMap().entries.map((entry) {
                                final index = entry.key + 1;
                                final item =
                                    entry.value as Map<String, dynamic>;
                                return _buildItemCard(index, item, pcdfGold);
                              })),
                            _buildAutoMetadataSection(pcdfGold),
                            _buildOfficersSection(pcdfGold),
                            const SizedBox(height: 48),
                          ],
                        ),
                      ),
                    ),
                    if (canEditRecord) _buildDraftActions(pcdfGold),
                    if (_record != null &&
                        _record!['status']?.toString() == 'REVIEW' &&
                        _canApproveRecord) ...[
                      _buildRejectAction(),
                      _buildApproveAction(pcdfGold),
                    ],
                    if (_record != null &&
                        _record!['status']?.toString() == 'CLOSED') ...[
                      _buildGeneratePdfAction(pcdfGold),
                    ],
                  ],
                ),
    );
  }

  String _translateStatus(String? status) {
    switch (status?.toUpperCase()) {
      case 'DRAFT':
        return 'RASCUNHO';
      case 'REVIEW':
        return 'EM REVISÃO';
      case 'CLOSED':
        return 'ENCERRADO';
      default:
        return status ?? '-';
    }
  }

  String _formatDateTime(String? value) {
    if (value == null || value.isEmpty) return '-';
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return '-';
    final day = parsed.day.toString().padLeft(2, '0');
    final month = parsed.month.toString().padLeft(2, '0');
    final year = parsed.year.toString();
    final hour = parsed.hour.toString().padLeft(2, '0');
    final minute = parsed.minute.toString().padLeft(2, '0');
    return '$day/$month/$year $hour:$minute';
  }

  Widget _buildItemCard(int index, Map<String, dynamic> item, Color pcdfGold) {
    final respuestas =
        item['respostas_json']?['respostas'] as Map<String, dynamic>? ?? {};
    // Extract a brief summary of responses (first 2-3 fields)
    final summary = respuestas.entries
        .where((e) => e.value != null && e.value.toString().isNotEmpty)
        .take(3)
        .map((e) => e.value.toString())
        .join(' • ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 4,
                offset: const Offset(0, 2)),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: pcdfGold.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                '$index',
                style: TextStyle(
                    fontWeight: FontWeight.bold, color: pcdfGold, fontSize: 12),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${(item['form_name'] ?? 'CHECKLIST').toString().toUpperCase()} (V${item['form_version'] ?? 1})',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  if (item['identifier'] != null &&
                      item['identifier'].toString().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        'ID: ${item['identifier'].toString().toUpperCase()}',
                        style: TextStyle(
                            fontSize: 10,
                            color: pcdfGold,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  if (summary.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        summary.toUpperCase(),
                        style: const TextStyle(
                            fontSize: 9,
                            color: Colors.grey,
                            overflow: TextOverflow.ellipsis),
                        maxLines: 1,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    'ITEM VINCULADO AO AUTO',
                    style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
            (_record?['status']?.toString() == 'REVIEW')
                ? TextButton(
                    onPressed: () async {
                      final operationId =
                          (_record?['operation'] as int?) ?? widget.operationId;
                      if (operationId == null) return;

                      final checklists = await widget.apiClient
                          .listChecklists(name: item['form_name']);
                      final checklist = checklists.firstWhere(
                          (c) => c['name'] == item['form_name'],
                          orElse: () => {});

                      if (!mounted) return;
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => SeizureRegistrationScreen(
                            apiClient: widget.apiClient,
                            operationId: operationId,
                            seizureRecordId: _record!['id'],
                            suspectId: _record!['suspect'],
                            checklist: checklist,
                            itemToEdit: item,
                            readOnly: true,
                          ),
                        ),
                      );
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: pcdfGold,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                    ),
                    child: const Text(
                      'MOSTRAR MAIS',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                  )
                : IconButton(
                    icon: Icon(
                        _canEditRecord
                            ? Icons.edit_outlined
                            : Icons.visibility_outlined,
                        color: Colors.grey,
                        size: 20),
                    onPressed: () async {
                      final operationId =
                          (_record?['operation'] as int?) ?? widget.operationId;
                      if (operationId == null) return;

                      // Get full checklist structure
                      final checklists = await widget.apiClient
                          .listChecklists(name: item['form_name']);
                      final checklist = checklists.firstWhere(
                          (c) => c['name'] == item['form_name'],
                          orElse: () => {});

                      if (!mounted) return;
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => SeizureRegistrationScreen(
                            apiClient: widget.apiClient,
                            operationId: operationId,
                            seizureRecordId: _record!['id'],
                            suspectId: _record!['suspect'],
                            checklist: checklist,
                            itemToEdit: item,
                          ),
                        ),
                      );
                      if (_canEditRecord) await _fetchRecord();
                    },
                  ),
            const Icon(Icons.check_circle, color: Colors.green, size: 20),
          ],
        ),
      ),
    );
  }

  // ignore: unused_element
  Widget _buildBottomAction(Color pcdfGold) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, -5)),
        ],
      ),
      child: SafeArea(
        child: SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
            onPressed: _savingRecord ? null : _saveRecordAndClose,
            style: ElevatedButton.styleFrom(
              backgroundColor: pcdfGold,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            child: _savingRecord
                ? const CircularProgressIndicator(color: Colors.white)
                : Text(
                    _record == null
                        ? 'SALVAR AUTO DE APREENSÃO'
                        : 'FINALIZAR EDIÇÃO',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, letterSpacing: 1.1),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildDraftActions(Color pcdfGold) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, -5)),
        ],
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton(
                onPressed: _savingRecord || _submittingRecord
                    ? null
                    : _saveRecordAndClose,
                style: OutlinedButton.styleFrom(
                  foregroundColor: pcdfGold,
                  side: BorderSide(color: pcdfGold),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: _savingRecord
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            color: pcdfGold, strokeWidth: 2),
                      )
                    : const Text(
                        'SALVAR RASCUNHO',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, letterSpacing: 1.1),
                      ),
              ),
            ),
            if (_canDeleteRecord) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton(
                  onPressed: _savingRecord || _submittingRecord
                      ? null
                      : _deleteRecord,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text(
                    'EXCLUIR RASCUNHO',
                    style: TextStyle(
                        fontWeight: FontWeight.bold, letterSpacing: 1.1),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: _savingRecord || _submittingRecord
                    ? null
                    : _showFinalizeConfirmation,
                style: ElevatedButton.styleFrom(
                  backgroundColor: pcdfGold,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                child: _submittingRecord
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text(
                        _record == null
                            ? 'SALVAR AUTO DE APREENSÃO'
                            : 'FINALIZAR EDIÇÃO',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, letterSpacing: 1.1),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRejectAction() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      color: Colors.white,
      child: SafeArea(
        top: false,
        bottom: false,
        child: SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton(
            onPressed:
                _rejectingRecord || _approvingRecord ? null : _rejectRecord,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.redAccent,
              side: const BorderSide(color: Colors.redAccent),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: _rejectingRecord
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text(
                    'REPROVAR AUTO',
                    style: TextStyle(
                        fontWeight: FontWeight.bold, letterSpacing: 1.1),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildApproveAction(Color pcdfGold) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      color: Colors.white,
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
            onPressed:
                _approvingRecord || _rejectingRecord ? null : _approveRecord,
            style: ElevatedButton.styleFrom(
              backgroundColor: pcdfGold,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            child: _approvingRecord
                ? const CircularProgressIndicator(color: Colors.white)
                : const Text(
                    'APROVAR AUTO',
                    style: TextStyle(
                        fontWeight: FontWeight.bold, letterSpacing: 1.1),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildGeneratePdfAction(Color pcdfGold) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      color: Colors.white,
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton.icon(
            onPressed: _generatePdf,
            style: ElevatedButton.styleFrom(
              backgroundColor: pcdfGold,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            icon: const Icon(Icons.picture_as_pdf),
            label: const Text(
              'GERAR PDF DO AUTO',
              style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.1),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final record = _record;
    final operationName = record == null
        ? 'NOVA OPERAÇÃO'
        : (record['operation_display'] as Map<String, dynamic>?)?['name']
                ?.toString() ??
            'OPERAÇÃO';

    final suspectName = record == null
        ? (_suspects.isNotEmpty
            ? (_suspects
                    .firstWhere(
                      (s) => s['id'] == _draftSuspectId,
                      orElse: () => {'name': 'NÃO IDENTIFICADO'},
                    )['name']
                    ?.toString() ??
                'NÃO IDENTIFICADO')
            : 'NÃO IDENTIFICADO')
        : (record['suspect_display'] as Map<String, dynamic>?)?['name']
                ?.toString() ??
            'NÃO IDENTIFICADO';

    final status = record == null
        ? 'RASCUNHO'
        : _translateStatus(record['status']?.toString());
    final itemsCount =
        record == null ? 0 : (record['items'] as List? ?? []).length;
    final approverName =
        (record?['approver_name']?.toString().trim().isNotEmpty ?? false)
            ? record!['approver_name'].toString()
            : 'NÃO INFORMADO';
    final closedAtText = _formatDateTime(record?['closed_at']?.toString());

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.grey.shade100, Colors.grey.shade50],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.folder_open, size: 16, color: Colors.grey),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  operationName.toUpperCase(),
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'DETALHES DO AUTO',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          InkWell(
            onTap: _canEditRecord ? _showSuspectSelectionSheet : null,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: Colors.grey.shade100,
                    child: const Icon(Icons.person, color: Colors.grey),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('ALVO VINCULADO',
                            style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.black54)),
                        const SizedBox(height: 2),
                        Text(suspectName.toUpperCase(),
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                  if (_canEditRecord)
                    const Icon(Icons.edit, size: 16, color: Colors.grey),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _statusChip(status),
              const SizedBox(width: 8),
              _statusChip('$itemsCount ITENS'),
            ],
          ),
          if (record != null && record['status']?.toString() == 'CLOSED') ...[
            const SizedBox(height: 12),
            Text(
              'APROVADOR: ${approverName.toUpperCase()}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Colors.grey.shade800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'ENCERRADO EM: $closedAtText',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statusChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Text(
        label.toUpperCase(),
        style: const TextStyle(
            fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black87),
      ),
    );
  }

  Widget _nullableBoolField(
      {required String label,
      required bool? value,
      required ValueChanged<bool?> onChanged,
      required Color gold}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
              letterSpacing: 1.2),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _buildDeselectableRadio(
              label: 'SIM',
              value: true,
              groupValue: value,
              color: gold,
              onChanged: _canEditRecord ? onChanged : null,
            ),
            const SizedBox(width: 16),
            _buildDeselectableRadio(
              label: 'NÃO',
              value: false,
              groupValue: value,
              color: gold,
              onChanged: _canEditRecord ? onChanged : null,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDeselectableRadio({
    required String label,
    required bool value,
    required bool? groupValue,
    required Color color,
    required ValueChanged<bool?>? onChanged,
  }) {
    final isSelected = groupValue == value;
    return Expanded(
      child: InkWell(
        onTap: onChanged == null
            ? null
            : () {
                if (isSelected) {
                  onChanged(null);
                } else {
                  onChanged(value);
                }
              },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? color.withOpacity(0.1) : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? color : Colors.grey.shade300,
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? color : Colors.black87,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _metadataField(
      {required String label,
      required TextEditingController controller,
      int maxLines = 1,
      String? hint}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
              letterSpacing: 1.2),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          enabled: _canEditRecord,
          maxLines: maxLines,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          decoration: InputDecoration(
            hintText: hint?.toUpperCase(),
            hintStyle: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 11,
                fontWeight: FontWeight.normal),
            filled: true,
            fillColor: _canEditRecord ? Colors.grey.shade50 : Colors.grey.shade100,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey.shade200),
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          ),
        ),
      ],
    );
  }

  Widget _buildAutoMetadataSection(Color pcdfGold) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 32),
        const Text(
          'DADOS JUDICIAIS',
          style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
              letterSpacing: 1.2),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFFFDF6E3).withOpacity(0.5),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFEED9A3)),
          ),
          child: Column(
            children: [
              _metadataField(
                  label: 'Número do Mandado',
                  controller: _warrantNumberController,
                  hint: 'Ex: 0001234-56.2024.8.07.0001'),
              const SizedBox(height: 16),
              _metadataField(
                  label: 'Vara Emissora',
                  controller: _issuingCourtController,
                  hint: 'Ex: 1ª Vara Criminal de Brasília'),
              const SizedBox(height: 16),
              _metadataField(
                  label: 'Nome do Juiz',
                  controller: _judgeNameController,
                  hint: 'Nome do magistrado solicitante'),
              if (_canEditRecord) ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _fillFromLastRecord,
                    icon: const Icon(Icons.history, size: 16),
                    label: const Text(
                      'IMPORTAR DADOS DO ÚLTIMO AUTO',
                      style:
                          TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF856404),
                      side: const BorderSide(color: Color(0xFFEED9A3)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 32),
        const Text(
          'INFORMAÇÕES DA DILIGÊNCIA',
          style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
              letterSpacing: 1.2),
        ),
        const SizedBox(height: 16),
        _metadataField(
            label: 'Número do Auto',
            controller: _documentNumberController,
            hint: 'Identificação interna do auto'),
        const SizedBox(height: 16),
        _metadataField(
            label: 'Número do Processo',
            controller: _processNumberController,
            hint: 'Processo judicial vinculado'),
        const SizedBox(height: 16),
        _metadataField(
            label: 'Número de Protocolo',
            controller: _protocolNumberController),
        const SizedBox(height: 16),
        _metadataField(
            label: 'Data da Diligência',
            controller: _diligenceDateController,
            hint: 'DD/MM/AAAA'),
        const SizedBox(height: 16),
        _metadataField(
            label: 'Cidade da Diligência',
            controller: _diligenceCityController),
        const SizedBox(height: 16),
        _metadataField(
            label: 'Endereço Completo',
            controller: _diligenceAddressController,
            maxLines: 3),
        const SizedBox(height: 16),
        _metadataField(
            label: 'Pessoa/Empresa Alvo',
            controller: _linkedPersonController,
            hint: 'Nome ou razão social do alvo principal'),
        const SizedBox(height: 16),
        _metadataField(
            label: 'Autoridade Policial (Delegado)',
            controller: _authorityNameController),
        const SizedBox(height: 16),
        _metadataField(
            label: 'Matrícula da Autoridade',
            controller: _authorityRegistrationController),
        const SizedBox(height: 16),
        _metadataField(
            label: 'Identificação da Equipe',
            controller: _teamNameController,
            hint: 'Ex: Equipe Alpha / Seção de Roubos'),
        const SizedBox(height: 32),
        const Text(
          'OCORRÊNCIAS ESPECIAIS',
          style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
              letterSpacing: 1.2),
        ),
        const SizedBox(height: 16),
        _nullableBoolField(
          label: 'Houve necessidade de arrombamento?',
          value: _forcedEntryRequired,
          gold: pcdfGold,
          onChanged: (v) => setState(() => _forcedEntryRequired = v),
        ),
        const SizedBox(height: 12),
        _metadataField(
          label: 'Relatório de Arrombamento',
          controller: _forcedEntryNotesController,
          maxLines: 3,
          hint: 'Descreva as circunstâncias do arrombamento',
        ),
        const SizedBox(height: 24),
        _nullableBoolField(
          label: 'Houve emprego de força contra bens?',
          value: _forceAgainstPropertyRequired,
          gold: pcdfGold,
          onChanged: (v) => setState(() => _forceAgainstPropertyRequired = v),
        ),
        const SizedBox(height: 12),
        _metadataField(
          label: 'Relatório de Uso de Força',
          controller: _forceAgainstPropertyNotesController,
          maxLines: 3,
        ),
        const SizedBox(height: 24),
        _nullableBoolField(
          label: 'O morador estava ausente?',
          value: _residentAbsent,
          gold: pcdfGold,
          onChanged: (v) => setState(() => _residentAbsent = v),
        ),
        const SizedBox(height: 12),
        _metadataField(
          label: 'Relatório de Ausência',
          controller: _residentAbsentNotesController,
          maxLines: 3,
        ),
        const SizedBox(height: 32),
        const Text(
          'MORADOR E TESTEMUNHAS',
          style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
              letterSpacing: 1.2),
        ),
        const SizedBox(height: 16),
        _nullableBoolField(
          label: 'Morador presente no local?',
          value: _residentPresent,
          gold: pcdfGold,
          onChanged: (v) => setState(() => _residentPresent = v),
        ),
        if (_residentPresent == true) ...[
          const SizedBox(height: 12),
          _metadataField(
              label: 'Nome do Morador', controller: _residentNameController),
          const SizedBox(height: 12),
          _metadataField(
              label: 'CPF do Morador', controller: _residentCpfController),
          const SizedBox(height: 12),
          _metadataField(
              label: 'RG do Morador', controller: _residentRgController),
          const SizedBox(height: 12),
          _metadataField(
              label: 'Filiação 1 do Morador',
              controller: _residentParent1Controller),
          const SizedBox(height: 12),
          _metadataField(
              label: 'Filiação 2 do Morador',
              controller: _residentParent2Controller),
          const SizedBox(height: 12),
          _metadataField(
              label: 'Telefone do Morador', controller: _residentPhoneController),
          const SizedBox(height: 24),
        ],
        if (_residentPresent == false) ...[
          const SizedBox(height: 24),
          const Text(
            'TESTEMUNHA (PREFERENCIALMENTE VIZINHO)',
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
                letterSpacing: 1.1),
          ),
          const SizedBox(height: 12),
          _metadataField(label: 'Nome', controller: _absentWitnessNameController),
          const SizedBox(height: 12),
          _metadataField(label: 'CPF', controller: _absentWitnessCpfController),
          const SizedBox(height: 12),
          _metadataField(label: 'RG', controller: _absentWitnessRgController),
          const SizedBox(height: 12),
          _metadataField(
              label: 'Filiação 1', controller: _absentWitnessParent1Controller),
          const SizedBox(height: 12),
          _metadataField(
              label: 'Filiação 2', controller: _absentWitnessParent2Controller),
          const SizedBox(height: 12),
          _metadataField(label: 'Telefone', controller: _absentWitnessPhoneController),
          const SizedBox(height: 24),
        ],
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'TESTEMUNHAS',
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                  letterSpacing: 1.1),
            ),
            if (_canEditRecord)
              TextButton.icon(
                onPressed: () => setState(
                  () => _witnessControllers.add(_newWitnessControllers()),
                ),
                icon: const Icon(Icons.add, size: 16),
                label: const Text(
                  'ADICIONAR TESTEMUNHA',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (_witnessControllers.isEmpty)
          Text(
            'Nenhuma testemunha adicionada.',
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          )
        else
          ..._witnessControllers.asMap().entries.expand((entry) {
            final index = entry.key + 1;
            final witness = entry.value;
            return [
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Testemunha $index',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  if (_canEditRecord)
                    IconButton(
                      onPressed: () => setState(() {
                        final removed = _witnessControllers.removeAt(entry.key);
                        _disposeWitnessControllers(removed);
                      }),
                      icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                    ),
                ],
              ),
              _metadataField(label: 'Nome', controller: witness['name']!),
              const SizedBox(height: 12),
              _metadataField(label: 'CPF', controller: witness['cpf']!),
              const SizedBox(height: 12),
              _metadataField(label: 'RG', controller: witness['rg']!),
              const SizedBox(height: 12),
              _metadataField(label: 'Filiação 1', controller: witness['parent_1']!),
              const SizedBox(height: 12),
              _metadataField(label: 'Filiação 2', controller: witness['parent_2']!),
              const SizedBox(height: 12),
              _metadataField(label: 'Endereço', controller: witness['address']!),
              const SizedBox(height: 12),
              _metadataField(label: 'Cidade', controller: witness['city']!),
              const SizedBox(height: 12),
              _metadataField(label: 'Telefone', controller: witness['phone']!),
            ];
          }),
        const SizedBox(height: 24),
        _metadataField(
            label: 'Observações Complementares do Auto',
            controller: _complementaryNotesController,
            maxLines: 5),
      ],
    );
  }

  Widget _buildOfficersSection(Color gold) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 32),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'EQUIPE PARTICIPANTE',
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                  letterSpacing: 1.2),
            ),
            if (_canEditRecord)
              TextButton.icon(
                onPressed: _showAddOfficersFromSystem,
                icon: const Icon(Icons.person_add_outlined, size: 18),
                label: const Text('ADICIONAR POLICIAL',
                    style:
                        TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                style: TextButton.styleFrom(foregroundColor: gold),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (_officers.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              children: [
                Icon(Icons.people_outline,
                    size: 32, color: Colors.grey.shade300),
                const SizedBox(height: 12),
                Text(
                  'NENHUM POLICIAL ADICIONADO.',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade400),
                ),
              ],
            ),
          )
        else
          ..._officers.asMap().entries.map((entry) {
            final idx = entry.key;
            final m = entry.value;
            final name = (m['name'] ?? '-').toString();
            final reg = (m['registration_number'] ?? '-').toString();
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: gold.withOpacity(0.1),
                    child: Icon(Icons.shield, size: 16, color: gold),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name.toUpperCase(),
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        Text(
                          'MATRÍCULA: $reg',
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
                  if (_canEditRecord)
                    IconButton(
                      onPressed: () => setState(() => _officers.removeAt(idx)),
                      icon: const Icon(Icons.remove_circle_outline,
                          size: 20, color: Colors.redAccent),
                    ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Future<void> _showAddOfficersFromSystem() async {
    List<Map<String, dynamic>> users = [];
    try {
      users = await widget.apiClient.listUsers(isActive: true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao carregar usuários: $e')),
      );
      return;
    }

    if (!mounted) return;
    final selectedIds = <int>{};
    String query = '';
    String roleFilter = 'todos';

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          final filtered = users.where((u) {
            final role = (u['role'] ?? '').toString().toLowerCase();
            if (roleFilter != 'todos' && role != roleFilter) return false;
            final name = (
              ((u['first_name'] ?? '').toString() + ' ' + (u['last_name'] ?? '').toString()).trim().isEmpty
                  ? (u['username'] ?? '').toString()
                  : ((u['first_name'] ?? '').toString() + ' ' + (u['last_name'] ?? '').toString()).trim()
            ).toLowerCase();
            final reg = (u['registration_number'] ?? '').toString().toLowerCase();
            return query.isEmpty || name.contains(query) || reg.contains(query);
          }).toList();

          final allFilteredSelected = filtered.isNotEmpty &&
              filtered.every((u) => selectedIds.contains(u['id'] as int));

          return Container(
            height: MediaQuery.of(context).size.height * 0.85,
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'ADICIONAR POLICIAIS',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    TextButton(
                      onPressed: filtered.isEmpty
                          ? null
                          : () {
                              setModalState(() {
                                if (allFilteredSelected) {
                                  for (final u in filtered) {
                                    selectedIds.remove(u['id'] as int);
                                  }
                                } else {
                                  for (final u in filtered) {
                                    selectedIds.add(u['id'] as int);
                                  }
                                }
                              });
                            },
                      child: Text(allFilteredSelected ? 'DESMARCAR' : 'TODOS'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  decoration: InputDecoration(
                    hintText: 'BUSCAR POR NOME OU MATRÍCULA...',
                    hintStyle: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                    prefixIcon: const Icon(Icons.search),
                  ),
                  onChanged: (v) => setModalState(() => query = v.toLowerCase()),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: roleFilter,
                  items: const [
                    DropdownMenuItem(value: 'todos', child: Text('TODOS AS FUNÇÕES')),
                    DropdownMenuItem(value: 'delegado', child: Text('DELEGADOS')),
                    DropdownMenuItem(value: 'agente', child: Text('AGENTES')),
                    DropdownMenuItem(value: 'escrivao', child: Text('ESCRIVÃES')),
                  ],
                  onChanged: (v) =>
                      setModalState(() => roleFilter = v ?? 'todos'),
                  decoration: const InputDecoration(
                    labelText: 'FILTRAR POR FUNÇÃO',
                    labelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black87, letterSpacing: 0.5),
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: filtered.isEmpty
                      ? const Center(child: Text('NENHUM POLICIAL ENCONTRADO'))
                      : ListView.builder(
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final u = filtered[index];
                            final id = u['id'] as int;
                            final name = (
                              ((u['first_name'] ?? '').toString() + ' ' + (u['last_name'] ?? '').toString()).trim().isEmpty
                                  ? (u['username'] ?? '').toString()
                                  : ((u['first_name'] ?? '').toString() + ' ' + (u['last_name'] ?? '').toString()).trim()
                            );
                            final reg = (u['registration_number'] ?? '').toString();
                            final isSelected = selectedIds.contains(id);

                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              onTap: () {
                                setModalState(() {
                                  if (isSelected) {
                                    selectedIds.remove(id);
                                  } else {
                                    selectedIds.add(id);
                                  }
                                });
                              },
                              leading: Checkbox(
                                value: isSelected,
                                activeColor: const Color(0xFFBEA55A),
                                onChanged: (v) {
                                  setModalState(() {
                                    if (v == true) {
                                      selectedIds.add(id);
                                    } else {
                                      selectedIds.remove(id);
                                    }
                                  });
                                },
                              ),
                              title: Text(name.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              subtitle: Text(
                                'MATRÍCULA: ${reg.isEmpty ? "-" : reg}',
                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey),
                              ),
                            );
                          },
                        ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: selectedIds.isEmpty
                        ? null
                        : () {
                            setState(() {
                              for (final u in users) {
                                final id = u['id'] as int;
                                if (!selectedIds.contains(id)) continue;
                                final name = (
                                  ((u['first_name'] ?? '').toString() + ' ' + (u['last_name'] ?? '').toString()).trim().isEmpty
                                      ? (u['username'] ?? '').toString()
                                      : ((u['first_name'] ?? '').toString() + ' ' + (u['last_name'] ?? '').toString()).trim()
                                );
                                final reg =
                                    (u['registration_number'] ?? '').toString();
                                final exists = _officers.any((o) =>
                                    (o['name'] ?? '').trim().toLowerCase() ==
                                        name.toLowerCase() &&
                                    (o['registration_number'] ?? '').trim() == reg);
                                if (!exists) {
                                  _officers.add({
                                    'name': name,
                                    'registration_number': reg,
                                  });
                                }
                              }
                            });
                            Navigator.pop(context);
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFBEA55A),
                      foregroundColor: Colors.white,
                      elevation: 0,
                    ),
                    child: Text('ADICIONAR SELECIONADOS (${selectedIds.length})'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _documentNumberController.dispose();
    _processNumberController.dispose();
    _protocolNumberController.dispose();
    _warrantNumberController.dispose();
    _issuingCourtController.dispose();
    _judgeNameController.dispose();
    _diligenceDateController.dispose();
    _diligenceCityController.dispose();
    _diligenceAddressController.dispose();
    _linkedPersonController.dispose();
    _authorityNameController.dispose();
    _authorityRegistrationController.dispose();
    _teamNameController.dispose();
    _complementaryNotesController.dispose();
    _forcedEntryNotesController.dispose();
    _forceAgainstPropertyNotesController.dispose();
    _residentAbsentNotesController.dispose();
    _residentNameController.dispose();
    _residentCpfController.dispose();
    _residentRgController.dispose();
    _residentParent1Controller.dispose();
    _residentParent2Controller.dispose();
    _residentPhoneController.dispose();
    for (final witness in _witnessControllers) {
      _disposeWitnessControllers(witness);
    }
    _absentWitnessNameController.dispose();
    _absentWitnessCpfController.dispose();
    _absentWitnessRgController.dispose();
    _absentWitnessParent1Controller.dispose();
    _absentWitnessParent2Controller.dispose();
    _absentWitnessPhoneController.dispose();
    super.dispose();
  }
}

class _ItemSearchSheet extends StatefulWidget {
  final ApiClient apiClient;
  final int? initialCategoryId;

  const _ItemSearchSheet({required this.apiClient, this.initialCategoryId});

  @override
  State<_ItemSearchSheet> createState() => _ItemSearchSheetState();
}

class _ItemSearchSheetState extends State<_ItemSearchSheet> {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _categories = [];
  int? _selectedCategory;
  bool _searching = false;
  bool _loadingMore = false;
  bool _hasNextPage = false;
  int _page = 1;
  int _totalItems = 0;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategoryId;
    _loadCategories();
    _doSearch(); // Fetch all initially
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
      _doSearch();
    });
  }

  Future<void> _loadCategories() async {
    try {
      final cats = await widget.apiClient.listCategories();
      setState(() => _categories = cats);
    } catch (_) {}
  }

  Future<void> _doSearch() async {
    setState(() => _searching = true);
    try {
      final page = await widget.apiClient.listSeizureItemsPage(
        categoryId: _selectedCategory,
        identifier: _searchController.text.trim(),
      );
      setState(() {
        _items = page.results;
        _page = 1;
        _totalItems = page.count;
        _hasNextPage = page.hasNext;
      });
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Erro na busca: $e')));
    } finally {
      setState(() => _searching = false);
    }
  }

  Future<void> _loadMoreItems() async {
    if (_loadingMore || !_hasNextPage) return;

    setState(() => _loadingMore = true);
    try {
      final nextPage = _page + 1;
      final page = await widget.apiClient.listSeizureItemsPage(
        categoryId: _selectedCategory,
        identifier: _searchController.text.trim(),
        page: nextPage,
      );
      if (!mounted) return;
      setState(() {
        _items = [..._items, ...page.results];
        _page = nextPage;
        _totalItems = page.count;
        _hasNextPage = page.hasNext;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao carregar mais itens: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const Text('BUSCAR ITEM CADASTRADO',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          const SizedBox(height: 16),
          DropdownButtonFormField<int?>(
            value: _selectedCategory,
            decoration: const InputDecoration(labelText: 'CATEGORIA DO OBJETO'),
            items: [
              const DropdownMenuItem(
                  value: null, child: Text('TODAS AS CATEGORIAS')),
              ..._categories.map((c) => DropdownMenuItem(
                    value: c['id'] as int,
                    child: Text(c['name'].toString().toUpperCase()),
                  )),
            ],
            onChanged: (val) => setState(() => _selectedCategory = val),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Pesquisar por IMEI, Placa ou Serial...',
              suffixIcon: IconButton(
                  icon: const Icon(Icons.search), onPressed: _doSearch),
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _searching
                ? const Center(child: CircularProgressIndicator())
                : _items.isEmpty
                    ? const Center(
                        child:
                            Text('Nenhum item encontrado com estes critérios.'))
                    : ListView.builder(
                        itemCount: _items.length + 1,
                        itemBuilder: (context, index) {
                          if (index == _items.length) {
                            return _buildLoadMoreControl();
                          }
                          final item = _items[index];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor:
                                  const Color(0xFFBEA55A).withOpacity(0.1),
                              child: const Icon(Icons.inventory_2_outlined,
                                  color: Color(0xFFBEA55A), size: 20),
                            ),
                            title: Text(
                                (item['form_name'] ?? 'ITEM').toUpperCase(),
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 13)),
                            subtitle: Text(
                                'ID: ${item['identifier'] ?? 'SEM IDENTIFICADOR'}\nAPREENDIDO EM: ${item['created_at'].toString().split('T')[0]}',
                                style: const TextStyle(fontSize: 10)),
                            trailing: const Icon(Icons.copy_all),
                            isThreeLine: true,
                            onTap: () => Navigator.pop(context, item),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadMoreControl() {
    if (!_hasNextPage) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: Text(
            'EXIBINDO ${_items.length} DE $_totalItems ITENS',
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

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: _loadingMore ? null : _loadMoreItems,
          icon: _loadingMore
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.expand_more),
          label: Text(
            _loadingMore ? 'CARREGANDO...' : 'CARREGAR MAIS ITENS',
            style: const TextStyle(
                fontWeight: FontWeight.bold, letterSpacing: 1.0),
          ),
        ),
      ),
    );
  }
}
