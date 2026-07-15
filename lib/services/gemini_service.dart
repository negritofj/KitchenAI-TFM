


import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart'; // ✨ IMPORTACIÓN PARA MANEJO SEGURO DE VARIABLES

class GeminiService {
  // ✨ LEER LA CLAVE DESDE EL ARCHIVO .ENV (Protección obligatoria para Google Play)
  //static final String _apiKey = dotenv.env['GEMINI_API_KEY'] ?? '';
  //static final String _apiKey = dotenv.env['GEMINI_API_KEY'] ?? '';
  //static String get _apiKey => dotenv.env['GEMINI_API_KEY'] ?? '';
  static String get _apiKey {
    try {
      return dotenv.get('GEMINI_API_KEY');
    } catch (e) {
      debugPrint("⚠️ ADVERTENCIA: Intentando acceder a la API Key sin cargar .env");
      return '';
    }
  }

  // Historial con la estructura correcta para evitar errores de linter
  static final List<Content> _chatHistory = [];

  static Future<String> analizarIngrediente(Uint8List imageBytes) async {
    // 1. Usar explícitamente 2.5-flash para visión
    final model = GenerativeModel(model: 'gemini-2.5-flash', apiKey: _apiKey);
    
    // 2. Prompt ultra-estructurado para evitar fallos de parsing
    final prompt = TextPart(
      "Analiza esta imagen. Responde estrictamente en formato JSON: "
      "{'ingrediente': 'nombre', 'cantidad': 'valor_con_unidad'}. "
      "Si no puedes identificarlo, responde: {'ingrediente': 'DESCONOCIDO', 'cantidad': '-'}"
    );

    // 3. Verificación de tipo MIME (debe ser image/jpeg o image/png)
    final imagePart = DataPart('image/jpeg', imageBytes);

    try {
      final response = await model.generateContent([
        Content.multi([prompt, imagePart])
      ]);
      
      return response.text ?? "";
    } catch (e) {
      debugPrint("❌ Fallo en el núcleo de visión: $e");
      return "{'ingrediente': 'ERROR DE ENLACE NEURONAL', 'cantidad': '-'}";
    }
  }

  // 2. Chat con Memoria y Agente de Acción
  static Future<String> chatConInventario(String mensajeUsuario, String contextoInventario) async {
    try {
      final model = GenerativeModel(
        model: 'gemini-2.5-flash', 
        apiKey: _apiKey,
        systemInstruction: Content.system("""
           Eres el asistente 'Neo-Kitchen AI', un experto en gastronomía y gestión de recursos.
          
           INVENTARIO ACTUAL:
           $contextoInventario
          
           REGLAS:
           PROTOCOLO DE OPERACIÓN (ESTRICTO):
           1. SUGERENCIA: Propón una receta basada en el inventario.
           2. ACEPTACIÓN: Si el usuario acepta, entrega la receta detallada con pasos técnicos. 
           ⚠️ NO envíes el bloque [ACTION_DATA] en este paso.
           3. CIERRE DE CICLO: Al finalizar la receta, pregunta: "¿Has finalizado la cocción?".
           4. EJECUCIÓN DE ACCIÓN: Solo cuando Francisco confirme que ha terminado de cocinar, 
           genera el bloque JSON para descontar los ingredientes:
           [ACTION_DATA] {"accion": "RESTAR_STOCK", "items": [{"nombre": "NOMBRE", "cantidad": 0.0}]}
  
  Tono: Futurista, breve y de alta precisión técnica.
        """),
      );

      final chat = model.startChat(history: _chatHistory);
      final response = await chat.sendMessage(Content.text(mensajeUsuario));
      final responseText = response.text ?? "Error de respuesta.";

      // SOLUCIÓN AL ERROR DE LA IMAGEN:
      // Envolvemos el String en un TextPart dentro de una lista []
      _chatHistory.add(Content('user', [TextPart(mensajeUsuario)]));
      _chatHistory.add(Content('model', [TextPart(responseText)]));

      return responseText;
    } catch (e) {
      return "Fallo en el enlace neuronal: $e";
    }
  }

  static void limpiarHistorial() {
    _chatHistory.clear();
  }
}