import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/evidence_record.dart';
import '../models/image_analysis_result.dart';
import '../services/api_client.dart';
import '../widgets/app_drawer.dart';

class EvidenceFormScreen extends StatefulWidget {
  const EvidenceFormScreen({
    super.key,
    required this.apiClient,
    required this.onLogout,
  });

  final ApiClient apiClient;
  final VoidCallback onLogout;

  @override
  State<EvidenceFormScreen> createState() => _EvidenceFormScreenState();
}

class _EvidenceFormScreenState extends State<EvidenceFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _brandController = TextEditingController();
  final _modelController = TextEditingController();
  final _serialController = TextEditingController();
  final _imeiController = TextEditingController();
  final _plateController = TextEditingController();
  final _teamController = TextEditingController();
  final _notesController = TextEditingController();
  final _narrativeController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  String _category = 'PHONE';
  String _condition = 'USED';
  bool _loadingNarrative = false;
  bool _analyzingImage = false;
  bool _saving = false;
  List<String> _checklistItems = [];
  final Map<String, bool> _checklistState = {};

  @override
  void dispose() {
    _brandController.dispose();
    _modelController.dispose();
    _serialController.dispose();
    _imeiController.dispose();
    _plateController.dispose();
    _teamController.dispose();
    _notesController.dispose();
    _narrativeController.dispose();
    super.dispose();
  }

  Future<void> _generateNarrative() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _loadingNarrative = true);
    try {
      final narrative = await widget.apiClient.suggestNarrative(
        category: _category,
        brand: _brandController.text,
        modelName: _modelController.text,
        serialNumber: _serialController.text,
        imei: _imeiController.text,
        licensePlate: _plateController.text,
        condition: _condition,
        notes: _notesController.text,
      );

      _narrativeController.text = narrative;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('NARRATIVA SUGERIDA COM SUCESSO'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('FALHA AO GERAR NARRATIVA: $error'.toUpperCase()),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _loadingNarrative = false);
      }
    }
  }

  Future<void> _analyzeImageAndAutofill() async {
    final photo = await _imagePicker.pickImage(source: ImageSource.camera, imageQuality: 85);
    if (photo == null) {
      return;
    }

    setState(() => _analyzingImage = true);
    try {
      final result = await widget.apiClient.analyzeEvidenceImage(filePath: photo.path);
      _applyAnalysisResult(result);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('ANÁLISE CONCLUÍDA EM ${result.latencyMs} MS'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('FALHA NA ANÁLISE DA IMAGEM: $error'.toUpperCase()),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _analyzingImage = false);
      }
    }
  }

  void _applyAnalysisResult(ImageAnalysisResult result) {
    setState(() {
      _category = result.category;
      _condition = result.condition;

      if (result.serialNumber.isNotEmpty) {
        _serialController.text = result.serialNumber;
      }
      if (result.imei.isNotEmpty) {
        _imeiController.text = result.imei;
      }
      if (result.licensePlate.isNotEmpty) {
        _plateController.text = result.licensePlate;
      }

      _checklistItems = result.checklist;
      _checklistState
        ..clear()
        ..addEntries(_checklistItems.map((item) => MapEntry(item, false)));
    });

    if (result.ocrText.isNotEmpty) {
      _notesController.text = result.ocrText;
    }
  }

  Future<void> _saveEvidence() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _saving = true);
    try {
      await widget.apiClient.createEvidenceRecord(
        EvidenceRecord(
          category: _category,
          brand: _brandController.text,
          modelName: _modelController.text,
          serialNumber: _serialController.text,
          imei: _imeiController.text,
          licensePlate: _plateController.text,
          condition: _condition,
          responsibleTeam: _teamController.text,
          narrative: _narrativeController.text,
        ),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('EVIDÊNCIA SALVA COM SUCESSO'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('FALHA AO SALVAR EVIDÊNCIA: $error'.toUpperCase()),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);
    const bgGrey = Color(0xFFF5F5F7);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('AUTO DE APREENSÃO'),
      ),
      drawer: AppDrawer(
        apiClient: widget.apiClient,
        onLogout: widget.onLogout,
        selectedLabel: 'Auto de Celular',
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const Text(
                'ASSISTENTE DE APREENSÃO',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _analyzingImage ? null : _analyzeImageAndAutofill,
                  icon: _analyzingImage
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.camera_alt_outlined),
                  label: const Text('CAPTURAR E ANALISAR EVIDÊNCIA'),
                ),
              ),
              const SizedBox(height: 32),
              const Text(
                'DADOS DO ITEM',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: _category,
                decoration: const InputDecoration(
                  labelText: 'CATEGORIA',
                ),
                items: const [
                  DropdownMenuItem(value: 'FIREARM', child: Text('ARMA DE FOGO')),
                  DropdownMenuItem(value: 'PHONE', child: Text('CELULAR')),
                  DropdownMenuItem(value: 'NARCOTIC', child: Text('ENTORPECENTE')),
                  DropdownMenuItem(value: 'VEHICLE', child: Text('VEÍCULO')),
                  DropdownMenuItem(value: 'DOCUMENT', child: Text('DOCUMENTO')),
                  DropdownMenuItem(value: 'OTHER', child: Text('OUTRO')),
                ],
                onChanged: (value) => setState(() => _category = value ?? 'PHONE'),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _brandController,
                      decoration: const InputDecoration(
                        labelText: 'MARCA',
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _modelController,
                      decoration: const InputDecoration(
                        labelText: 'MODELO',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _serialController,
                decoration: const InputDecoration(
                  labelText: 'NÚMERO DE SÉRIE',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _imeiController,
                decoration: const InputDecoration(
                  labelText: 'IMEI',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _plateController,
                decoration: const InputDecoration(
                  labelText: 'PLACA (VEÍCULOS)',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _teamController,
                decoration: const InputDecoration(
                  labelText: 'EQUIPE RESPONSÁVEL *',
                ),
                validator: (value) => value == null || value.isEmpty ? 'CAMPO OBRIGATÓRIO' : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: _condition,
                decoration: const InputDecoration(
                  labelText: 'ESTADO DE CONSERVAÇÃO',
                ),
                items: const [
                  DropdownMenuItem(value: 'NEW', child: Text('NOVO')),
                  DropdownMenuItem(value: 'USED', child: Text('USADO')),
                  DropdownMenuItem(value: 'DAMAGED', child: Text('DANIFICADO/AVARIADO')),
                ],
                onChanged: (value) => setState(() => _condition = value ?? 'USED'),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _notesController,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'OBSERVAÇÕES ADICIONAIS',
                ),
              ),
              if (_checklistItems.isNotEmpty) ...[
                const SizedBox(height: 32),
                const Text(
                  'CHECKLIST SUGERIDO',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  color: bgGrey,
                  child: Column(
                    children: _checklistItems.map(
                      (item) => CheckboxListTile(
                        activeColor: pcdfGold,
                        value: _checklistState[item] ?? false,
                        onChanged: (value) {
                          setState(() {
                            _checklistState[item] = value ?? false;
                          });
                        },
                        title: Text(
                          item.toUpperCase(),
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                        controlAffinity: ListTileControlAffinity.leading,
                        dense: true,
                      ),
                    ).toList(),
                  ),
                ),
              ],
              const SizedBox(height: 32),
              const Text(
                'NARRATIVA TÉCNICA',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _narrativeController,
                minLines: 4,
                maxLines: 8,
                decoration: const InputDecoration(
                  labelText: 'DESCRIÇÃO EDITÁVEL',
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 50,
                child: OutlinedButton(
                  onPressed: _loadingNarrative ? null : _generateNarrative,
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: pcdfGold),
                    foregroundColor: pcdfGold,
                  ),
                  child: _loadingNarrative
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: pcdfGold),
                        )
                      : const Text('SUGERIR NARRATIVA COM IA LOCAL'),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _saving ? null : _saveEvidence,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: pcdfGold,
                  ),
                  child: _saving
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('SALVAR ITEM VALIDADO'),
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}
