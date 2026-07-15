import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/foundation.dart';


class ModelScanner {
  static Future<void> listAvailableModels() async {
    final String apiKey = "AIzaSyD1-O25rL6MuBfAXnPmCwIXJexi6CBXb-s";
    final url = Uri.parse('https://generativelanguage.googleapis.com/v1beta/models?key=$apiKey');

    try {
      debugPrint("🔍 Iniciando escaneo de modelos...");
      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        debugPrint("✅ --- MODELOS DISPONIBLES EN TU CUENTA ---");
        
        for (var model in data['models']) {
          // Filtrar solo los que soportan generación de contenido
          if (model['supportedGenerationMethods'].contains('generateContent')) {
            debugPrint("ID TÉCNICO: ${model['name']}");
            debugPrint("Descripción: ${model['description']}");
            debugPrint("---------------------------------------");
          }
        }
      } else {
        debugPrint("❌ Error del servidor: ${response.statusCode}");
        debugPrint("Cuerpo: ${response.body}");
      }
    } catch (e) {
      debugPrint("❌ Error de conexión: $e");
    }
  }
}