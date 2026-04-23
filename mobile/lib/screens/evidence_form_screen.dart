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
        const SnackBar(content: Text('Narrativa sugerida com sucesso.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Falha ao gerar narrativa: $error')),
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
        SnackBar(content: Text('Analise concluida em ${result.latencyMs} ms.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Falha na analise da imagem: $error')),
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
        const SnackBar(content: Text('Evidencia salva com sucesso.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Falha ao salvar evidencia: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('DIFRAUDES/CORF/PCDF'),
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
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Assistente de Apreensao Inteligente',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _analyzingImage ? null : _analyzeImageAndAutofill,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0D0D0D),
                  foregroundColor: Colors.white,
                ),
                icon: _analyzingImage
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.camera_alt_outlined),
                label: const Text('Capturar e analisar evidencia'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _category,
                decoration: const InputDecoration(labelText: 'Categoria'),
                items: const [
                  DropdownMenuItem(value: 'FIREARM', child: Text('Arma de Fogo')),
                  DropdownMenuItem(value: 'PHONE', child: Text('Celular')),
                  DropdownMenuItem(value: 'NARCOTIC', child: Text('Entorpecente')),
                  DropdownMenuItem(value: 'VEHICLE', child: Text('Veiculo')),
                  DropdownMenuItem(value: 'DOCUMENT', child: Text('Documento')),
                  DropdownMenuItem(value: 'OTHER', child: Text('Outro')),
                ],
                onChanged: (value) => setState(() => _category = value ?? 'PHONE'),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _brandController,
                decoration: const InputDecoration(labelText: 'Marca'),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _modelController,
                decoration: const InputDecoration(labelText: 'Modelo'),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _serialController,
                decoration: const InputDecoration(labelText: 'Numero de serie'),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _imeiController,
                decoration: const InputDecoration(labelText: 'IMEI'),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _plateController,
                decoration: const InputDecoration(labelText: 'Placa (veiculos)'),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _teamController,
                decoration: const InputDecoration(labelText: 'Equipe responsavel'),
                validator: (value) => value == null || value.isEmpty ? 'Campo obrigatorio' : null,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: _condition,
                decoration: const InputDecoration(labelText: 'Estado de conservacao'),
                items: const [
                  DropdownMenuItem(value: 'NEW', child: Text('Novo')),
                  DropdownMenuItem(value: 'USED', child: Text('Usado')),
                  DropdownMenuItem(value: 'DAMAGED', child: Text('Danificado/Avariado')),
                ],
                onChanged: (value) => setState(() => _condition = value ?? 'USED'),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _notesController,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Observacoes adicionais (OCR/analista)'),
              ),
              if (_checklistItems.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'Checklist sugerido',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                ..._checklistItems.map(
                  (item) => CheckboxListTile(
                    value: _checklistState[item] ?? false,
                    onChanged: (value) {
                      setState(() {
                        _checklistState[item] = value ?? false;
                      });
                    },
                    title: Text(item),
                    controlAffinity: ListTileControlAffinity.leading,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              TextFormField(
                controller: _narrativeController,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(labelText: 'Narrativa tecnica (editavel)'),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _loadingNarrative ? null : _generateNarrative,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFBEA55A),
                  foregroundColor: const Color(0xFF0D0D0D),
                ),
                child: _loadingNarrative
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Sugerir narrativa com IA local'),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _saving ? null : _saveEvidence,
                child: _saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Salvar item validado manualmente'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
