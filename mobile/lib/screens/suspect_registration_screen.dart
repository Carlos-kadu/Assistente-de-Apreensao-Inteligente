import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import '../services/api_client.dart';
import 'location_picker_screen.dart';

class SuspectRegistrationScreen extends StatefulWidget {
  const SuspectRegistrationScreen({
    super.key,
    required this.operationId,
    required this.apiClient,
    this.suspectToEdit,
  });

  final int operationId;
  final ApiClient apiClient;
  final Map<String, dynamic>? suspectToEdit;

  @override
  State<SuspectRegistrationScreen> createState() => _SuspectRegistrationScreenState();
}

class _SuspectRegistrationScreenState extends State<SuspectRegistrationScreen> {
  late final TextEditingController _cepController;
  late final TextEditingController _nameController;
  late final TextEditingController _nickController;
  late final TextEditingController _cpfController;
  late final TextEditingController _latController;
  late final TextEditingController _lonController;
  late final TextEditingController _notesController;
  TextEditingController? _stateController;
  TextEditingController? _cityController;
  TextEditingController? _neighborhoodController;
  TextEditingController? _streetController;
  TextEditingController? _numberController;
  TextEditingController? _complementController;
  String _suspectType = 'PERSON'; // PERSON or COMPANY
  int? _selectedTeamId;
  List<dynamic> _teams = [];
  bool _loading = true;
  bool _saving = false;
  bool _loadingCep = false;
  bool _loadingCnpj = false;
  String? _lastLookupCep;
  String? _lastLookupCnpj;
  String? _cepAddressPreview;
  final Map<String, Map<String, dynamic>> _cepCache = {};
  final Set<String> _cepErrorCache = <String>{};
  final Map<String, Map<String, dynamic>> _cnpjCache = {};

  bool get _isEditing => widget.suspectToEdit != null;
  TextEditingController get _stateCtrl => _stateController ??= TextEditingController();
  TextEditingController get _cityCtrl => _cityController ??= TextEditingController();
  TextEditingController get _neighborhoodCtrl => _neighborhoodController ??= TextEditingController();
  TextEditingController get _streetCtrl => _streetController ??= TextEditingController();
  TextEditingController get _numberCtrl => _numberController ??= TextEditingController();
  TextEditingController get _complementCtrl => _complementController ??= TextEditingController();

  @override
  void initState() {
    super.initState();
    final s = widget.suspectToEdit;
    _suspectType = s?['type'] ?? 'PERSON';
    _cepController = TextEditingController();
    _cepController.addListener(_onCepChanged);
    _nameController = TextEditingController(text: s?['name']?.toString());
    _nickController = TextEditingController(text: s?['nickname']?.toString());
    _cpfController = TextEditingController(
      text: _suspectType == 'COMPANY'
          ? _formatCnpj(s?['cpf']?.toString() ?? '')
          : _formatCpf(s?['cpf']?.toString() ?? ''),
    );
    _cpfController.addListener(_onDocumentChanged);
    _latController = TextEditingController(text: s?['latitude']?.toString());
    _lonController = TextEditingController(text: s?['longitude']?.toString());
    _notesController = TextEditingController(text: s?['notes']?.toString());
    _stateCtrl.text = s?['state']?.toString() ?? '';
    _cityCtrl.text = s?['city']?.toString() ?? '';
    _neighborhoodCtrl.text = s?['neighborhood']?.toString() ?? '';
    _streetCtrl.text = s?['street']?.toString() ?? '';
    _numberCtrl.text = s?['number']?.toString() ?? '';
    _complementCtrl.text = s?['complement']?.toString() ?? '';
    if (s?['cep'] != null) {
      final cepDigits = _onlyDigits(s!['cep'].toString());
      _cepController.text = cepDigits.length == 8 ? '${cepDigits.substring(0, 5)}-${cepDigits.substring(5)}' : s['cep'].toString();
    }
    _selectedTeamId = s?['team'];
    _fetchTeams();
  }

  @override
  void dispose() {
    _cepController.dispose();
    _nameController.dispose();
    _nickController.dispose();
    _cpfController.dispose();
    _latController.dispose();
    _lonController.dispose();
    _notesController.dispose();
    _stateController?.dispose();
    _cityController?.dispose();
    _neighborhoodController?.dispose();
    _streetController?.dispose();
    _numberController?.dispose();
    _complementController?.dispose();
    super.dispose();
  }

  String _normalizeCep(String value) => value.replaceAll(RegExp(r'\D'), '');
  String _onlyDigits(String value) => value.replaceAll(RegExp(r'\D'), '');

  String _formatCpf(String value) {
    final digits = _onlyDigits(value);
    if (digits.isEmpty) return '';

    final buffer = StringBuffer();
    for (var i = 0; i < digits.length && i < 11; i++) {
      if (i == 3 || i == 6) buffer.write('.');
      if (i == 9) buffer.write('-');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  bool _isValidCpf(String value) {
    final cpf = _onlyDigits(value);
    if (cpf.length != 11) return false;
    if (RegExp(r'^(\d)\1{10}$').hasMatch(cpf)) return false;

    int digit(String base, int startWeight) {
      var total = 0;
      for (var i = 0; i < base.length; i++) {
        total += int.parse(base[i]) * (startWeight - i);
      }
      final remainder = total % 11;
      return remainder < 2 ? 0 : 11 - remainder;
    }

    final first = digit(cpf.substring(0, 9), 10);
    final second = digit('${cpf.substring(0, 9)}$first', 11);
    return cpf.endsWith('$first$second');
  }

  String _formatCnpj(String value) {
    final digits = _onlyDigits(value);
    if (digits.isEmpty) return '';

    final buffer = StringBuffer();
    for (var i = 0; i < digits.length && i < 14; i++) {
      if (i == 2 || i == 5) buffer.write('.');
      if (i == 8) buffer.write('/');
      if (i == 12) buffer.write('-');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  bool _isValidCnpj(String value) {
    final cnpj = _onlyDigits(value);
    if (cnpj.length != 14) return false;
    if (RegExp(r'^(\d)\1{13}$').hasMatch(cnpj)) return false;

    int digit(String base, List<int> weights) {
      var total = 0;
      for (var i = 0; i < base.length; i++) {
        total += int.parse(base[i]) * weights[i];
      }
      final remainder = total % 11;
      return remainder < 2 ? 0 : 11 - remainder;
    }

    final first = digit(cnpj.substring(0, 12), [5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2]);
    final second = digit('${cnpj.substring(0, 12)}$first', [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2]);
    return cnpj.endsWith('$first$second');
  }

  void _onDocumentChanged() {
    if (_suspectType != 'COMPANY') return;
    final cnpj = _onlyDigits(_cpfController.text);
    if (cnpj.length != 14) {
      _lastLookupCnpj = null;
      return;
    }
    if (cnpj == _lastLookupCnpj) return;
    if (!_isValidCnpj(cnpj)) return;
    _lookupCompanyByCnpj(cnpj);
  }

  void _onCepChanged() {
    final cep = _normalizeCep(_cepController.text);
    if (cep.length != 8 || cep == _lastLookupCep) return;
    _lookupCep(cep);
  }

  Future<void> _lookupCep(String cep) async {
    if (_cepCache.containsKey(cep)) {
      _applyCepData(_cepCache[cep]!);
      _lastLookupCep = cep;
      return;
    }
    if (_cepErrorCache.contains(cep)) {
      _lastLookupCep = cep;
      return;
    }

    setState(() => _loadingCep = true);
    try {
      final data = await widget.apiClient.lookupCep(cep);
      if (!mounted) return;

      _cepCache[cep] = data;
      _lastLookupCep = cep;
      _applyCepData(data);
    } on CepLookupException catch (error) {
      if (!mounted) return;
      _cepErrorCache.add(cep);
      _lastLookupCep = cep;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message.toUpperCase())),
      );
    } catch (_) {
      if (!mounted) return;
      _cepErrorCache.add(cep);
      _lastLookupCep = cep;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('FALHA AO CONSULTAR CEP. TENTE NOVAMENTE.')),
      );
    } finally {
      if (mounted) setState(() => _loadingCep = false);
    }
  }

  void _applyCepData(Map<String, dynamic> data) {
    final street = data['street']?.toString() ?? '';
    final neighborhood = data['neighborhood']?.toString() ?? '';
    final city = data['city']?.toString() ?? '';
    final state = data['state']?.toString() ?? '';

    setState(() {
      final lat = data['latitude']?.toString();
      final lon = data['longitude']?.toString();
      if (lat != null && lat.isNotEmpty && _latController.text.trim().isEmpty) {
        _latController.text = lat;
      }
      if (lon != null && lon.isNotEmpty && _lonController.text.trim().isEmpty) {
        _lonController.text = lon;
      }
      _cepAddressPreview = [street, neighborhood, '$city/$state']
          .where((part) => part.trim().isNotEmpty)
          .join(' - ');
      _stateCtrl.text = state;
      _cityCtrl.text = city;
      _neighborhoodCtrl.text = neighborhood;
      _streetCtrl.text = street;
    });
  }

  Future<void> _lookupCompanyByCnpj(String cnpj) async {
    if (_cnpjCache.containsKey(cnpj)) {
      await _handleCompanyLookupResult(cnpj, _cnpjCache[cnpj]!);
      return;
    }

    setState(() => _loadingCnpj = true);
    try {
      final data = await widget.apiClient.lookupCnpj(cnpj);
      if (!mounted) return;
      _cnpjCache[cnpj] = data;
      await _handleCompanyLookupResult(cnpj, data);
    } on CnpjLookupException catch (error) {
      if (!mounted) return;
      _lastLookupCnpj = null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message.toUpperCase())),
      );
    } catch (_) {
      if (!mounted) return;
      _lastLookupCnpj = null;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('FALHA AO CONSULTAR CNPJ. TENTE NOVAMENTE.')),
      );
    } finally {
      if (mounted) setState(() => _loadingCnpj = false);
    }
  }

  Future<void> _handleCompanyLookupResult(String cnpj, Map<String, dynamic> data) async {
    _lastLookupCnpj = cnpj;
    if (!mounted) return;
    final address = (data['address'] as Map<String, dynamic>?) ?? {};
    final cep = _onlyDigits(address['cep']?.toString() ?? '');

    setState(() {
      final razao = data['razao_social']?.toString().trim() ?? '';
      final fantasia = data['nome_fantasia']?.toString().trim() ?? '';
      if (razao.isNotEmpty) _nameController.text = razao;
      if (fantasia.isNotEmpty) _nickController.text = fantasia;
      if (address['uf']?.toString().isNotEmpty == true) _stateCtrl.text = address['uf'].toString();
      if (address['municipio']?.toString().isNotEmpty == true) _cityCtrl.text = address['municipio'].toString();
      if (address['bairro']?.toString().isNotEmpty == true) _neighborhoodCtrl.text = address['bairro'].toString();
      final tipo = address['tipo_logradouro']?.toString().trim() ?? '';
      final logradouro = address['logradouro']?.toString().trim() ?? '';
      if (logradouro.isNotEmpty || tipo.isNotEmpty) {
        _streetCtrl.text = [tipo, logradouro].where((e) => e.isNotEmpty).join(' ');
      }
      if (address['numero']?.toString().isNotEmpty == true) _numberCtrl.text = address['numero'].toString();
      if (address['complemento']?.toString().isNotEmpty == true) _complementCtrl.text = address['complemento'].toString();
      if (cep.length == 8) _cepController.text = '${cep.substring(0, 5)}-${cep.substring(5)}';
    });
  }

  void _setSuspectType(String type) {
    final digits = _onlyDigits(_cpfController.text);
    setState(() {
      _suspectType = type;
      _cpfController.text = type == 'COMPANY' ? _formatCnpj(digits) : _formatCpf(digits);
      _cpfController.selection = TextSelection.collapsed(offset: _cpfController.text.length);
    });
    if (type == 'COMPANY') {
      final cnpj = _onlyDigits(_cpfController.text);
      if (cnpj.length == 14 && cnpj != _lastLookupCnpj) {
        _lookupCompanyByCnpj(cnpj);
      }
    }
  }

  Future<void> _fetchTeams() async {
    try {
      final op = await widget.apiClient.getOperation(widget.operationId);
      setState(() {
        _teams = op['teams'] ?? [];
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final identifier = _onlyDigits(_cpfController.text.trim());

    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('INFORME O NOME/RAZÃO SOCIAL'),
      ));
      return;
    }

    if (_suspectType == 'PERSON' && identifier.isNotEmpty && !_isValidCpf(identifier)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('CPF INVÁLIDO'),
      ));
      return;
    }
    if (_suspectType == 'COMPANY' && identifier.isNotEmpty && !_isValidCnpj(identifier)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('CNPJ INVÁLIDO'),
      ));
      return;
    }

    setState(() => _saving = true);
    try {
      dynamic result;
      if (_isEditing) {
        await widget.apiClient.updateSuspect(
          id: widget.suspectToEdit!['id'],
          name: _nameController.text,
          nickname: _nickController.text,
          cpf: identifier,
          cep: _onlyDigits(_cepController.text),
          state: _stateCtrl.text,
          city: _cityCtrl.text,
          neighborhood: _neighborhoodCtrl.text,
          street: _streetCtrl.text,
          number: _numberCtrl.text,
          complement: _complementCtrl.text,
          latitude: double.tryParse(_latController.text),
          longitude: double.tryParse(_lonController.text),
          type: _suspectType,
          teamId: _selectedTeamId,
          notes: _notesController.text,
        );
        result = true;
      } else {
        result = await widget.apiClient.createSuspectWithResult(
          operationId: widget.operationId,
          teamId: _selectedTeamId,
          name: _nameController.text,
          nickname: _nickController.text,
          cpf: identifier,
          cep: _onlyDigits(_cepController.text),
          state: _stateCtrl.text,
          city: _cityCtrl.text,
          neighborhood: _neighborhoodCtrl.text,
          street: _streetCtrl.text,
          number: _numberCtrl.text,
          complement: _complementCtrl.text,
          latitude: double.tryParse(_latController.text),
          longitude: double.tryParse(_lonController.text),
          type: _suspectType,
          notes: _notesController.text,
        );
      }
      if (mounted) Navigator.pop(context, result);
    } catch (e) {
      setState(() => _saving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('ERRO AO SALVAR: $e'.toUpperCase()),
        ));
      }
    }
  }

  Future<void> _pickLocation() async {
    final lat = double.tryParse(_latController.text);
    final lon = double.tryParse(_lonController.text);
    LatLng? initial;
    if (lat != null && lon != null) {
      initial = LatLng(lat, lon);
    }

    final LatLng? picked = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => LocationPickerScreen(initialLocation: initial),
      ),
    );

    if (picked != null) {
      setState(() {
        _latController.text = picked.latitude.toStringAsFixed(6);
        _lonController.text = picked.longitude.toStringAsFixed(6);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);
    const darkBlue = Color(0xFF2D3142);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          (_isEditing ? 'Editar Suspeito' : 'Novo Suspeito').toUpperCase(),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Text('SALVAR',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 1.1)),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: pcdfGold))
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(height: 1),
                  const SizedBox(height: 24),
                  const Text('TIPO DE SUSPEITO', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.1)),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _buildTypeOption('PERSON', 'PESSOA FÍSICA', Icons.person_outline),
                      const SizedBox(width: 12),
                      _buildTypeOption('COMPANY', 'EMPRESA / PJ', Icons.business_outlined),
                    ],
                  ),
                  const SizedBox(height: 32),
                  const Text('DADOS IDENTIFICATÓRIOS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.1)),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _cpfController,
                    decoration: InputDecoration(
                      labelText: (_suspectType == 'PERSON' ? 'CPF' : 'CNPJ').toUpperCase(),
                      labelStyle: const TextStyle(fontSize: 12, letterSpacing: 1.1),
                      suffixIcon: _suspectType == 'COMPANY' && _loadingCnpj
                          ? const Padding(
                              padding: EdgeInsets.all(10),
                              child: SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : null,
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: _suspectType == 'PERSON'
                        ? [FilteringTextInputFormatter.digitsOnly, _CpfInputFormatter()]
                        : [FilteringTextInputFormatter.digitsOnly, _CnpjInputFormatter()],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _nameController,
                    decoration: InputDecoration(
                      labelText: (_suspectType == 'PERSON' ? 'NOME COMPLETO' : 'RAZÃO SOCIAL').toUpperCase(),
                      labelStyle: const TextStyle(fontSize: 12, letterSpacing: 1.1),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _nickController,
                          decoration: InputDecoration(
                            labelText: (_suspectType == 'PERSON' ? 'APELIDO' : 'NOME FANTASIA').toUpperCase(),
                            labelStyle: const TextStyle(fontSize: 12, letterSpacing: 1.1),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  const Text('LOCALIZAÇÃO OPERACIONAL', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.1)),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _cepController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'CEP',
                      labelStyle: const TextStyle(fontSize: 12, letterSpacing: 1.1),
                      hintText: '00000-000',
                      suffixIcon: _loadingCep
                          ? const Padding(
                              padding: EdgeInsets.all(10),
                              child: SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : null,
                    ),
                  ),
                  if (_cepAddressPreview != null && _cepAddressPreview!.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      _cepAddressPreview!.toUpperCase(),
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _stateCtrl,
                          decoration: const InputDecoration(
                            labelText: 'UF',
                            labelStyle: TextStyle(fontSize: 12, letterSpacing: 1.1),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _cityCtrl,
                          decoration: const InputDecoration(
                            labelText: 'CIDADE',
                            labelStyle: TextStyle(fontSize: 12, letterSpacing: 1.1),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _neighborhoodCtrl,
                    decoration: const InputDecoration(
                      labelText: 'BAIRRO',
                      labelStyle: TextStyle(fontSize: 12, letterSpacing: 1.1),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _streetCtrl,
                          decoration: const InputDecoration(
                            labelText: 'LOGRADOURO',
                            labelStyle: TextStyle(fontSize: 12, letterSpacing: 1.1),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: TextField(
                          controller: _numberCtrl,
                          decoration: const InputDecoration(
                            labelText: 'NÚMERO',
                            labelStyle: TextStyle(fontSize: 12, letterSpacing: 1.1),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _complementCtrl,
                    decoration: const InputDecoration(
                      labelText: 'COMPLEMENTO',
                      labelStyle: TextStyle(fontSize: 12, letterSpacing: 1.1),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _latController,
                          decoration: const InputDecoration(
                            labelText: 'LATITUDE',
                            labelStyle: TextStyle(fontSize: 12, letterSpacing: 1.1),
                          ),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: TextField(
                          controller: _lonController,
                          decoration: const InputDecoration(
                            labelText: 'LONGITUDE',
                            labelStyle: TextStyle(fontSize: 12, letterSpacing: 1.1),
                          ),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        height: 56,
                        width: 56,
                        decoration: BoxDecoration(
                          color: pcdfGold.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: IconButton(
                          onPressed: _pickLocation,
                          icon: const Icon(Icons.map_outlined, color: pcdfGold),
                          tooltip: 'SELECIONAR NO MAPA',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  const Text('ALOCAÇÃO DE EQUIPE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.1)),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int?>(
                    value: _selectedTeamId,
                    style: const TextStyle(color: Colors.black, fontSize: 13, fontWeight: FontWeight.bold),
                    decoration: const InputDecoration(
                      labelText: 'EQUIPE RESPONSÁVEL',
                      labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
                    ),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('PERMANECER SEM EQUIPE', style: TextStyle(fontSize: 11))),
                      ..._teams.map((t) => DropdownMenuItem<int>(
                            value: t['id'],
                            child: Text(t['name'].toString().toUpperCase(), style: const TextStyle(fontSize: 11)),
                          )),
                    ],
                    onChanged: (val) => setState(() => _selectedTeamId = val),
                  ),
                  const SizedBox(height: 32),
                  const Text('OBSERVAÇÕES ADICIONAIS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.1)),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _notesController,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      hintText: 'INFORMAÇÕES RELEVANTES SOBRE O SUSPEITO...',
                      hintStyle: TextStyle(fontSize: 12),
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
    );
  }

  Widget _buildTypeOption(String type, String label, IconData icon) {
    final isSelected = _suspectType == type;
    const pcdfGold = Color(0xFFBEA55A);

    return Expanded(
      child: InkWell(
        onTap: () => _setSuspectType(type),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: BoxDecoration(
            color: isSelected ? pcdfGold.withOpacity(0.05) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isSelected ? pcdfGold : const Color(0xFFEEEEEE), width: 1.5),
          ),
          child: Column(
            children: [
              Icon(icon, color: isSelected ? pcdfGold : Colors.grey, size: 28),
              const SizedBox(height: 12),
              Text(
                label.toUpperCase(),
                style: TextStyle(
                  color: isSelected ? pcdfGold : Colors.grey,
                  fontWeight: FontWeight.bold,
                  fontSize: 10,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

}

class _CpfInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final limited = digits.length > 11 ? digits.substring(0, 11) : digits;

    final buffer = StringBuffer();
    for (var i = 0; i < limited.length; i++) {
      if (i == 3 || i == 6) buffer.write('.');
      if (i == 9) buffer.write('-');
      buffer.write(limited[i]);
    }

    final formatted = buffer.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class _CnpjInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final limited = digits.length > 14 ? digits.substring(0, 14) : digits;

    final buffer = StringBuffer();
    for (var i = 0; i < limited.length; i++) {
      if (i == 2 || i == 5) buffer.write('.');
      if (i == 8) buffer.write('/');
      if (i == 12) buffer.write('-');
      buffer.write(limited[i]);
    }

    final formatted = buffer.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
