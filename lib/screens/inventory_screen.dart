import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:typed_data'; 
import 'dart:convert';

// Importaciones relativas
import '../services/gemini_service.dart';
import '../services/database_service.dart';
import 'inventory_list_screen.dart'; 

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final ImagePicker _picker = ImagePicker();
  Uint8List? _imageBytes; 
  bool _isAnalyzing = false;
  
  final TextEditingController _ingredienteController = TextEditingController();
  final TextEditingController _cantidadController = TextEditingController();

  final Color primaryDark = const Color(0xFF0F172A); 
  final Color accentTech = const Color(0xFF06B6D4);  
  final Color bgLight = const Color(0xFFF8FAFC);    

  Future<void> _takePicture() async {
    setState(() => _isAnalyzing = true);
    try {
      final XFile? photo = await _picker.pickImage(
        source: ImageSource.camera, 
        maxWidth: 1080, 
        imageQuality: 85
      );
      
      if (photo != null) {
        final bytes = await photo.readAsBytes();
        setState(() {
          _imageBytes = bytes;
          _ingredienteController.text = "IMAGEN CAPTURADA";
          _cantidadController.text = "-";
        });
      }
    } catch (e) {
      debugPrint("Error de hardware: $e");
    } finally {
      setState(() => _isAnalyzing = false);
    }
  }

  Future<void> _processImage() async {
    if (_imageBytes == null) return;
    setState(() => _isAnalyzing = true);

    try {
      final String rawJson = await GeminiService.analizarIngrediente(_imageBytes!);
      String cleanJson = rawJson.replaceAll('```json', '').replaceAll('```', '').trim();
      final Map<String, dynamic> data = jsonDecode(cleanJson);

      setState(() {
        _ingredienteController.text = data['ingrediente']?.toString().toUpperCase() ?? "";
        _cantidadController.text = data['cantidad']?.toString() ?? "";
      });
    } catch (e) {
      _ingredienteController.text = "ERROR DE ENLACE NEURONAL";
    } finally {
      setState(() => _isAnalyzing = false);
    }
  }

  Future<void> _confirmAndSave() async {
    if (_ingredienteController.text.isEmpty || _ingredienteController.text == "IMAGEN CAPTURADA") {
      await _processImage();
      return;
    }

    setState(() => _isAnalyzing = true);
    try {
      await DatabaseService().guardarEnInventario(
        _ingredienteController.text, 
        _cantidadController.text,
        "", 
      );

      if (!mounted) return;
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text("DATOS SINCRONIZADOS CON LA NUBE", style: TextStyle(letterSpacing: 1)),
          backgroundColor: accentTech,
          behavior: SnackBarBehavior.floating,
        ),
      );

      setState(() {
        _imageBytes = null;
        _ingredienteController.clear();
        _cantidadController.clear();
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("FALLO EN LA SINCRONIZACIÓN DE DATOS")),
      );
    } finally {
      setState(() => _isAnalyzing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool hasImage = _imageBytes != null;

    return Scaffold(
      backgroundColor: bgLight,
      appBar: AppBar(
        automaticallyImplyLeading: false, // ✨ Oculta la flecha izquierda por defecto
        title: const Text("SCANNER", 
          style: TextStyle(fontWeight: FontWeight.w300, letterSpacing: 2, color: Colors.white, fontSize: 15)),
        backgroundColor: primaryDark,
        elevation: 0,
        centerTitle: true,
        actions: [
          // Botón para ir al inventario
          IconButton(
            icon: const Icon(Icons.inventory_2_outlined, color: Colors.white, size: 20),
            tooltip: "Ver Inventario",
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const InventoryListScreen()),
              );
            },
          ),
          // ✨ BOTÓN DE REGRESAR EN LA ESQUINA SUPERIOR DERECHA
          TextButton.icon(
            icon: const Icon(Icons.arrow_back, color: Colors.white, size: 16),
            label: const Text(
              "REGRESAR", 
              style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)
            ),
            onPressed: () {
              if (Navigator.canPop(context)) {
                Navigator.pop(context);
              }
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(25, 30, 25, 120),
        child: Column(
          children: [
            Container(
              height: 300,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: hasImage ? accentTech : Colors.white10, width: 1.5),
                boxShadow: [
                  if (hasImage) BoxShadow(color: accentTech.withValues(alpha: 0.2), blurRadius: 15)
                ],
              ),
              child: hasImage
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.memory(_imageBytes!, fit: BoxFit.cover),
                    )
                  : const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.qr_code_scanner, size: 40, color: Colors.white10),
                          SizedBox(height: 10),
                          Text("SENSORES EN ESPERA", style: TextStyle(color: Colors.white10, fontSize: 10, letterSpacing: 2)),
                        ],
                      ),
                    ),
            ),
            const SizedBox(height: 30),
            
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha:0.03), blurRadius: 10)],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(width: 8, height: 8, decoration: BoxDecoration(color: accentTech, shape: BoxShape.circle)),
                      const SizedBox(width: 10),
                      Text("DATOS DE TELEMETRÍA", style: TextStyle(color: accentTech, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _buildEditableField("INGREDIENTE", _ingredienteController, Icons.kitchen),
                  const SizedBox(height: 15),
                  _buildEditableField("CANTIDAD / UNIDADES", _cantidadController, Icons.scale),
                  
                  if (_isAnalyzing) 
                    Padding(
                      padding: const EdgeInsets.only(top: 20),
                      child: LinearProgressIndicator(color: accentTech, backgroundColor: bgLight),
                    ),
                ],
              ),
            ),
            
            const SizedBox(height: 30),
            
            if (hasImage && !_isAnalyzing)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setState(() { 
                        _imageBytes = null; 
                        _ingredienteController.clear(); 
                        _cantidadController.clear(); 
                      }),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        side: BorderSide(color: Colors.grey[200]!),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const Text("DESCARTAR", style: TextStyle(letterSpacing: 1.2, color: Colors.grey)),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _confirmAndSave,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryDark,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        elevation: 0,
                      ),
                      child: Text(
                        _ingredienteController.text == "IMAGEN CAPTURADA" ? "ANALIZAR" : "CONFIRMAR",
                        style: const TextStyle(letterSpacing: 1.2, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
      floatingActionButton: hasImage ? null : FloatingActionButton(
        onPressed: _isAnalyzing ? null : _takePicture,
        backgroundColor: accentTech,
        elevation: 4,
        child: const Icon(Icons.add_a_photo, color: Colors.white),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  Widget _buildEditableField(String label, TextEditingController controller, IconData icon) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 9, color: Colors.grey, fontWeight: FontWeight.bold, letterSpacing: 1)),
        TextField(
          controller: controller,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 14, fontWeight: FontWeight.bold),
          decoration: InputDecoration(
            isDense: true,
            prefixIcon: Icon(icon, size: 18, color: primaryDark),
            enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.grey[100]!)),
            focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: accentTech)),
          ),
        ),
      ],
    );
  }
}



