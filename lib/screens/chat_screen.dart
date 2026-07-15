

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kitchen_ai/services/gemini_service.dart';
import 'package:kitchen_ai/services/database_service.dart';

class ConsumoIngrediente {
  String nombre;
  double cantidad;
  ConsumoIngrediente({required this.nombre, required this.cantidad});
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _controller = TextEditingController();
  final List<Map<String, String>> _messages = [];
  bool _isLoading = false;
  String _loadingStatus = "Iniciando sistema...";

  final Color primaryDark = const Color(0xFF0F172A);
  final Color accentTech = const Color(0xFF06B6D4);

  // ✨ LISTA DE SUGERENCIAS DINÁMICA
  List<String> _sugerencias = [];

  @override
  void initState() {
    super.initState();
    _verificarAccesoEIniciar();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // ✨ ANALIZADOR DE CONTEXTO OPTIMIZADO
  void _actualizarSugerenciasContextuales(String ultimaRespuesta) {
    String texto = ultimaRespuesta.toLowerCase();
    
    // 1. Escenario de Finalización (Pregunta si ya terminaste)
    if (texto.contains("terminaste") || texto.contains("finalizado") || texto.contains("provecho") || texto.contains("¿has finalizado") || texto.contains("¿finalizaste")) {
      _sugerencias = [
        "✅ Sí, he finalizado",
        "⏳ Aún estoy cocinando",
        "❌ Cancelar preparación"
      ];
    } 
    // 2. Escenario de Propuesta de Receta (Inicio o pedir opciones)
    else if (texto.contains("receta") || texto.contains("sugiero") || texto.contains("propongo") || texto.contains("puedes preparar") || texto.contains("ingredientes")) {
      _sugerencias = [
        "👨‍🍳 Prepararé esta receta",
        "🔄 Dame otras opciones",
        "⏳ ¿Qué ingredientes caducan pronto?"
      ];
    }
    // 3. Escenario de Faltan ingredientes o inventario pobre
    else if (texto.contains("falta") || texto.contains("comprar") || texto.contains("vacío") || texto.contains("no tienes")) {
      _sugerencias = [
        "📝 ¿Qué me sugieres comprar?",
        "🔄 Ajusta la receta a lo que tengo",
        "💡 Dame tips de sustitución"
      ];
    } 
    // 4. Escenario Por defecto (Exploración)
    else {
      _sugerencias = [
        "🍽️ Sugiéreme una receta rápida",
        "⏳ ¿Qué insumos debo gastar pronto?",
        "🥗 Dame un menú saludable"
      ];
    }
  }

  Future<void> _verificarAccesoEIniciar() async {
    setState(() {
      _isLoading = true;
      _loadingStatus = "Verificando credenciales de acceso...";
    });

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final doc = await FirebaseFirestore.instance.collection('usuarios').doc(user.uid).get();
        if (doc.exists && doc.data() != null) {
          if (doc.data()!['estado_acceso'] == 'pendiente') {
            setState(() {
              _isLoading = false;
              _messages.add({
                "role": "model", 
                "text": "⚠️ Tu acceso a la despensa virtual está pendiente de aprobación por el administrador del hogar. No es posible inicializar el análisis proactivo."
              });
            });
            return;
          }
        }
      }
      await _iniciarAnalisisProactivo();
    } catch (e) {
      debugPrint("Error de verificación: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _iniciarAnalisisProactivo() async {
    setState(() {
      _loadingStatus = "Sincronizando núcleo de inventario...";
    });
    try {
      String inventarioActual = await DatabaseService().obtenerInventarioParaIA();
      String response = await GeminiService.chatConInventario(
        "Analiza mi inventario actual y dame una sugerencia proactiva de receta. "
        "Recuerda que solo enviarás el bloque [ACTION_DATA] cuando yo confirme que terminé de cocinar.", 
        inventarioActual
      );
      if (mounted) {
        setState(() {
          _messages.add({"role": "model", "text": response});
          _actualizarSugerenciasContextuales(response); 
        });
      }
    } catch (e) {
      debugPrint("Error: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _sendMessage({String? textoPredeterminado}) async {
    String userText = textoPredeterminado ?? _controller.text;
    
    if (userText.trim().isEmpty) return;
    
    setState(() {
      _messages.add({"role": "user", "text": userText});
      _isLoading = true;
      _loadingStatus = "Procesando respuesta...";
      _sugerencias.clear(); // Limpiamos botones mientras piensa
    });
    
    if (textoPredeterminado == null) {
      _controller.clear();
    }

    try {
      String inventarioActual = await DatabaseService().obtenerInventarioParaIA();
      String response = await GeminiService.chatConInventario(userText, inventarioActual);

      if (mounted) {
        if (response.contains("[ACTION_DATA]")) {
          _extraerYValidarAccion(response);
          
          int actionIndex = response.indexOf("[ACTION_DATA]");
          String textoLimpio = response.substring(0, actionIndex).trim();
          
          setState(() {
            _messages.add({"role": "model", "text": textoLimpio});
            _actualizarSugerenciasContextuales(textoLimpio); 
          });
        } else {
          setState(() {
            _messages.add({"role": "model", "text": response});
            _actualizarSugerenciasContextuales(response); 
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _messages.add({"role": "model", "text": "Error de enlace neuronal: Servidores ocupados."}));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _extraerYValidarAccion(String textoIA) {
    try {
      final startIndex = textoIA.indexOf("[ACTION_DATA]") + "[ACTION_DATA]".length;
      final jsonString = textoIA.substring(startIndex).trim();
      final Map<String, dynamic> data = jsonDecode(jsonString);

      if (data['accion'] == 'RESTAR_STOCK') {
        List<ConsumoIngrediente> listaValidacion = (data['items'] as List).map((i) => 
          ConsumoIngrediente(nombre: i['nombre'], cantidad: (i['cantidad'] as num).toDouble())
        ).toList();

        _mostrarDialogoValidacion(listaValidacion);
      }
    } catch (e) {
      debugPrint("Error al procesar acción JSON: $e");
    }
  }

  void _mostrarDialogoValidacion(List<ConsumoIngrediente> ingredientes) {
    List<TextEditingController> controladores = ingredientes
        .map((ing) => TextEditingController(text: ing.cantidad.toString()))
        .toList();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: Row(
                children: [
                  Icon(Icons.inventory_2_outlined, color: accentTech),
                  const SizedBox(width: 10),
                  const Text("COCCIÓN FINALIZADA", style: TextStyle(fontSize: 14, letterSpacing: 1, fontWeight: FontWeight.bold)),
                ],
              ),
              content: SizedBox(
                width: double.maxFinite,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("Confirmar ingredientes consumidos:", style: TextStyle(fontSize: 12, color: Colors.grey)),
                      const SizedBox(height: 15),
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: ingredientes.length,
                        itemBuilder: (context, i) {
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(ingredientes[i].nombre, style: const TextStyle(fontSize: 13)),
                            trailing: SizedBox(
                              width: 70,
                              child: TextFormField(
                                controller: controladores[i],
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                decoration: const InputDecoration(suffixText: 'u'),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    for (var controller in controladores) {
                      controller.dispose();
                    }
                    Navigator.pop(context);
                  },
                  child: Text("CANCELAR", style: TextStyle(color: Colors.grey[600])),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accentTech, 
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))
                  ),
                  onPressed: () async {
                    final navigator = Navigator.of(context);
                    final scaffoldMessenger = ScaffoldMessenger.of(context);

                    List<Map<String, dynamic>> finalData = [];
                    for (int i = 0; i < ingredientes.length; i++) {
                      double cantidadFinal = double.tryParse(controladores[i].text) ?? ingredientes[i].cantidad;
                      
                      finalData.add({
                        'nombre': ingredientes[i].nombre,
                        'cantidad_usada': cantidadFinal
                      });
                    }

                    navigator.pop(); 

                    for (var controller in controladores) {
                      controller.dispose();
                    }
                    
                    try {
                      await DatabaseService().ajustarStockAutomatico(finalData);
                      await Future.delayed(const Duration(milliseconds: 600));

                      scaffoldMessenger.showSnackBar(
                        const SnackBar(
                          content: Text("✅ Inventario actualizado tras la cocción"),
                          backgroundColor: Color(0xFF0F172A),
                        )
                      );

                      // Al descontar con éxito, volvemos a iniciar la charla
                      _iniciarAnalisisProactivo();

                    } catch (e) {
                      scaffoldMessenger.showSnackBar(
                        SnackBar(content: Text("❌ Error al actualizar: $e"))
                      );
                    }
                  },
                  child: const Text("CONFIRMAR DESCUENTO"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text(
          "KITCHEN IA CHAT", 
          style: TextStyle(fontWeight: FontWeight.w300, letterSpacing: 2, color: Colors.white, fontSize: 14)
        ),
        backgroundColor: primaryDark,
        elevation: 0,
        centerTitle: true,
        actions: [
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
          IconButton(
            onPressed: _isLoading ? null : _iniciarAnalisisProactivo, 
            icon: Icon(Icons.auto_awesome, color: _isLoading ? Colors.grey : const Color(0xFF06B6D4), size: 18)
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _messages.isEmpty
                ? Center(
                    child: Text(
                      "Iniciando comunicación con el núcleo...",
                      style: TextStyle(color: accentTech.withValues(alpha: 0.5), fontSize: 12, fontFamily: 'monospace'),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(20),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      bool isUser = _messages[index]["role"] == "user";
                      return Align(
                        alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 5),
                          padding: const EdgeInsets.all(15),
                          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.85),
                          decoration: BoxDecoration(
                            color: isUser ? accentTech : Colors.white,
                            borderRadius: BorderRadius.circular(15),
                            border: isUser ? null : Border.all(color: Colors.grey[200]!),
                            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 5)],
                          ),
                          child: Text(
                            _messages[index]["text"]!,
                            style: TextStyle(
                              color: isUser ? Colors.white : primaryDark,
                              fontSize: 13,
                              fontFamily: isUser ? null : 'monospace'
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          
          if (_isLoading)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 20),
              child: Column(
                children: [
                  Text(_loadingStatus, style: TextStyle(color: accentTech, fontSize: 10, fontFamily: 'monospace')),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(color: accentTech, backgroundColor: accentTech.withValues(alpha: 0.1), minHeight: 2),
                ],
              ),
            ),

          // ✨ BARRA DE SUGERENCIAS HORIZONTALES DINÁMICA
          if (!_isLoading && _sugerencias.isNotEmpty) 
            Container(
              height: 45,
              margin: const EdgeInsets.only(bottom: 5),
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: _sugerencias.length,
                itemBuilder: (context, index) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: ActionChip(
                      backgroundColor: Colors.white,
                      side: BorderSide(color: accentTech.withValues(alpha: 0.3)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      label: Text(
                        _sugerencias[index],
                        style: TextStyle(fontSize: 11, color: primaryDark, fontWeight: FontWeight.w500),
                      ),
                      onPressed: () => _sendMessage(textoPredeterminado: _sugerencias[index]),
                    ),
                  );
                },
              ),
            ),

          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    enabled: !_isLoading, 
                    decoration: InputDecoration(
                      hintText: "Escribe o usa una sugerencia...",
                      hintStyle: const TextStyle(fontSize: 12, color: Colors.grey),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                    ),
                    onSubmitted: (_) => _sendMessage(),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton(
                  icon: Icon(Icons.send_rounded, color: _isLoading ? Colors.grey : accentTech), 
                  onPressed: _isLoading ? null : () => _sendMessage(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}



