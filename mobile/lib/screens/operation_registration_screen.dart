import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import '../services/api_client.dart';
import 'location_picker_screen.dart';

class OperationRegistrationScreen extends StatefulWidget {
  const OperationRegistrationScreen({
    super.key,
    required this.apiClient,
    required this.onLogout,
    this.operationToEdit,
  });

  final ApiClient apiClient;
  final VoidCallback onLogout;
  final Map<String, dynamic>? operationToEdit;

  @override
  State<OperationRegistrationScreen> createState() => _OperationRegistrationScreenState();
}

class _OperationRegistrationScreenState extends State<OperationRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _dateFormat = DateFormat('dd/MM/yyyy');

  late final TextEditingController _nameController;
  late final TextEditingController _dateController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _cepController;
  late final TextEditingController _stateController;
  late final TextEditingController _cityController;
  late final TextEditingController _neighborhoodController;
  late final TextEditingController _streetController;
  late final TextEditingController _numberController;
  late final TextEditingController _complementController;
  late final TextEditingController _latitudeController;
  late final TextEditingController _longitudeController;

  bool _saving = false;
  bool _loadingCep = false;
  String? _lastLookupCep;
  final Map<String, Map<String, dynamic>> _cepCache = {};
  final Set<String> _cepErrorCache = <String>{};
  bool get _isEditing => widget.operationToEdit != null;

  @override
  void initState() {
    super.initState();
    final op = widget.operationToEdit;
    _nameController = TextEditingController(text: op?['name']?.toString());

    // Converte data do banco (YYYY-MM-DD) para PT-BR (DD/MM/YYYY)
    String initialDate = '';
    if (op?['date'] != null) {
      try {
        final parsedDate = DateTime.parse(op!['date'].toString());
        initialDate = _dateFormat.format(parsedDate);
      } catch (_) {
        initialDate = op!['date'].toString();
      }
    } else {
      initialDate = _dateFormat.format(DateTime.now());
    }
    _dateController = TextEditingController(text: initialDate);

    _descriptionController = TextEditingController(text: op?['description']?.toString());
    _cepController = TextEditingController(text: op?['cep']?.toString());
    _cepController.addListener(_onCepChanged);
    _stateController = TextEditingController(text: op?['state']?.toString());
    _cityController = TextEditingController(text: op?['city']?.toString());
    _neighborhoodController = TextEditingController(text: op?['neighborhood']?.toString());
    _streetController = TextEditingController(text: op?['street']?.toString());
    _numberController = TextEditingController(text: op?['number']?.toString());
    _complementController = TextEditingController(text: op?['complement']?.toString());
    _latitudeController = TextEditingController(text: op?['latitude']?.toString());
    _longitudeController = TextEditingController(text: op?['longitude']?.toString());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dateController.dispose();
    _descriptionController.dispose();
    _cepController.dispose();
    _stateController.dispose();
    _cityController.dispose();
    _neighborhoodController.dispose();
    _streetController.dispose();
    _numberController.dispose();
    _complementController.dispose();
    _latitudeController.dispose();
    _longitudeController.dispose();
    super.dispose();
  }

  String _normalizeCep(String value) => value.replaceAll(RegExp(r'\D'), '');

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
    setState(() {
      _stateController.text = data['state']?.toString() ?? _stateController.text;
      _cityController.text = data['city']?.toString() ?? _cityController.text;
      _neighborhoodController.text = data['neighborhood']?.toString() ?? _neighborhoodController.text;
      _streetController.text = data['street']?.toString() ?? _streetController.text;

      final lat = data['latitude']?.toString();
      final lon = data['longitude']?.toString();
      if (lat != null && lat.isNotEmpty && _latitudeController.text.trim().isEmpty) {
        _latitudeController.text = lat;
      }
      if (lon != null && lon.isNotEmpty && _longitudeController.text.trim().isEmpty) {
        _longitudeController.text = lon;
      }
    });
  }

  Future<void> _selectDate() async {
    DateTime initial;
    try {
      initial = _dateFormat.parse(_dateController.text);
    } catch (_) {
      initial = DateTime.now();
    }

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2101),
      locale: const Locale('pt', 'BR'),
    );
    if (picked != null) {
      setState(() {
        _dateController.text = _dateFormat.format(picked);
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    try {
      final name = _nameController.text.trim();

      // Converte data PT-BR (DD/MM/YYYY) de volta para ISO (YYYY-MM-DD) para o backend
      String apiDate;
      try {
        final parsed = _dateFormat.parse(_dateController.text);
        apiDate = DateFormat('yyyy-MM-dd').format(parsed);
      } catch (e) {
        throw Exception('Formato de data inválido');
      }

      final description = _descriptionController.text.trim();
      final cep = _cepController.text.trim();
      final state = _stateController.text.trim();
      final city = _cityController.text.trim();
      final neighborhood = _neighborhoodController.text.trim();
      final street = _streetController.text.trim();
      final number = _numberController.text.trim();
      final complement = _complementController.text.trim();
      final lat = double.tryParse(_latitudeController.text.replaceAll(',', '.'));
      final lon = double.tryParse(_longitudeController.text.replaceAll(',', '.'));

      if (_isEditing) {
        await widget.apiClient.updateOperation(
          id: widget.operationToEdit!['id'] as int,
          name: name,
          date: apiDate,
          description: description,
          cep: cep,
          state: state,
          city: city,
          neighborhood: neighborhood,
          street: street,
          number: number,
          complement: complement,
          latitude: lat,
          longitude: lon,
        );
      } else {
        await widget.apiClient.createOperation(
          name: name,
          date: apiDate,
          description: description,
          cep: cep,
          state: state,
          city: city,
          neighborhood: neighborhood,
          street: street,
          number: number,
          complement: complement,
          latitude: lat,
          longitude: lon,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text((_isEditing ? 'Operação atualizada com sucesso' : 'Operação cadastrada com sucesso').toUpperCase()),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('FALHA AO SALVAR OPERAÇÃO: $error'.toUpperCase()),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickLocation() async {
    final lat = double.tryParse(_latitudeController.text.replaceAll(',', '.'));
    final lon = double.tryParse(_longitudeController.text.replaceAll(',', '.'));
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
        _latitudeController.text = picked.latitude.toStringAsFixed(6);
        _longitudeController.text = picked.longitude.toStringAsFixed(6);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          (_isEditing ? 'Editar Operação' : 'Nova Operação').toUpperCase(),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            _buildSectionTitle('INFORMAÇÕES BÁSICAS'),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nameController,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              decoration: const InputDecoration(
                labelText: 'NOME DA OPERAÇÃO',
                labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
                hintText: 'EX: OPERAÇÃO SHARK',
                floatingLabelStyle: TextStyle(color: pcdfGold),
              ),
              validator: (value) => value == null || value.isEmpty ? 'CAMPO OBRIGATÓRIO' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _dateController,
              readOnly: true,
              onTap: _selectDate,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              decoration: const InputDecoration(
                labelText: 'DATA',
                labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
                prefixIcon: Icon(Icons.calendar_today_rounded, size: 20),
                hintText: 'DD/MM/AAAA',
                floatingLabelStyle: TextStyle(color: pcdfGold),
              ),
              validator: (value) => value == null || value.isEmpty ? 'CAMPO OBRIGATÓRIO' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _descriptionController,
              maxLines: 3,
              style: const TextStyle(fontSize: 14),
              decoration: const InputDecoration(
                labelText: 'DESCRIÇÃO / OBJETIVO',
                labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
                alignLabelWithHint: true,
                floatingLabelStyle: TextStyle(color: pcdfGold),
              ),
            ),
            const SizedBox(height: 32),
            _buildSectionTitle('LOCALIZAÇÃO'),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _cepController,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                    decoration: InputDecoration(
                      labelText: 'CEP',
                      labelStyle: const TextStyle(fontSize: 11, letterSpacing: 1.1),
                      hintText: '00000-000',
                      floatingLabelStyle: const TextStyle(color: pcdfGold),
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
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _stateController,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                    decoration: const InputDecoration(
                      labelText: 'UF',
                      labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
                      hintText: 'EX: DF',
                      floatingLabelStyle: TextStyle(color: pcdfGold),
                    ),
                    maxLength: 2,
                    buildCounter: (context, {required currentLength, required isFocused, maxLength}) => null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _cityController,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              decoration: const InputDecoration(
                labelText: 'CIDADE',
                labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
                floatingLabelStyle: TextStyle(color: pcdfGold),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _neighborhoodController,
              style: const TextStyle(fontSize: 14),
              decoration: const InputDecoration(
                labelText: 'BAIRRO',
                labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
                floatingLabelStyle: TextStyle(color: pcdfGold),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _streetController,
              style: const TextStyle(fontSize: 14),
              decoration: const InputDecoration(
                labelText: 'LOGRADOURO (RUA/AVENIDA)',
                labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
                floatingLabelStyle: TextStyle(color: pcdfGold),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _numberController,
                    style: const TextStyle(fontSize: 14),
                    decoration: const InputDecoration(
                      labelText: 'NÚMERO',
                      labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
                      floatingLabelStyle: TextStyle(color: pcdfGold),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _complementController,
                    style: const TextStyle(fontSize: 14),
                    decoration: const InputDecoration(
                      labelText: 'COMPLEMENTO',
                      labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
                      floatingLabelStyle: TextStyle(color: pcdfGold),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _latitudeController,
                    style: const TextStyle(fontSize: 14),
                    decoration: const InputDecoration(
                      labelText: 'LATITUDE',
                      labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
                      hintText: 'EX: -15.7938',
                      floatingLabelStyle: TextStyle(color: pcdfGold),
                    ),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _longitudeController,
                    style: const TextStyle(fontSize: 14),
                    decoration: const InputDecoration(
                      labelText: 'LONGITUDE',
                      labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
                      hintText: 'EX: -47.8827',
                      floatingLabelStyle: TextStyle(color: pcdfGold),
                    ),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  height: 56,
                  width: 56,
                  decoration: BoxDecoration(
                    color: pcdfGold.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: IconButton(
                    onPressed: _pickLocation,
                    icon: const Icon(Icons.map_rounded),
                    color: pcdfGold,
                    tooltip: 'Selecionar no mapa',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: pcdfGold,
                  foregroundColor: Colors.white,
                ),
                child: _saving
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(
                        (_isEditing ? 'SALVAR ALTERAÇÕES' : 'CADASTRAR OPERAÇÃO').toUpperCase(),
                        style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2),
                      ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.bold,
        color: Colors.grey,
        letterSpacing: 1.2,
      ),
    );
  }
}
