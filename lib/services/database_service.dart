import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class DatabaseService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final RegExp _regexUnidad = RegExp(r'^([0-9.]+)\s*(.*)$');

  // Cache estática en memoria para no saturar lecturas a Firestore
  static String? _hogarIdCache;

  /// ✨ MÉTODO MAESTRO: Resuelve el hogar de forma dinámica y segura
  Future<String> _obtenerHogarIdDelUsuario() async {
    if (_hogarIdCache != null) return _hogarIdCache!;

    final User? usuarioActual = _auth.currentUser;
    if (usuarioActual == null) return "hogar_default";

    try {
      DocumentSnapshot userDoc = await _db.collection('usuarios').doc(usuarioActual.uid).get();

      if (userDoc.exists && userDoc.data() != null) {
        final data = userDoc.data() as Map<String, dynamic>;
        // Conversión defensiva a String
        final hogarId = data['hogarId']?.toString(); 
        if (hogarId != null && hogarId.isNotEmpty) {
          _hogarIdCache = hogarId;
          return _hogarIdCache!;
        }
      }
      return "hogar_default";
    } catch (e) {
      debugPrint("Error al resolver el hogar del usuario: $e");
      return "hogar_default";
    }
  }

  /// Limpia la cache (llamar a esto desde el Logout)
  static void limpiarCacheSesion() {
    _hogarIdCache = null;
  }

  // Auxiliar para extraer número y sufijo de una cadena (ej: "10 u" -> [10.0, "u"])
  List<dynamic> _extraerCantidadYUnidad(String cantidadRaw) {
    double numExtraido = 0.0;
    String unidadExtraida = '';
    
    final match = _regexUnidad.firstMatch(cantidadRaw.trim());
    if (match != null) {
      numExtraido = double.tryParse(match.group(1) ?? '0') ?? 0.0;
      unidadExtraida = match.group(2) ?? '';
    } else {
      numExtraido = double.tryParse(cantidadRaw) ?? 0.0;
    }
    return [numExtraido, unidadExtraida];
  }

  // Formateador estándar de salidas numéricas a String
  String _formatearCantidadString(double cantidad, String unidad) {
    String numFormateado = (cantidad % 1 == 0) 
        ? cantidad.toInt().toString() 
        : cantidad.toStringAsFixed(1);
    return unidad.isNotEmpty ? "$numFormateado $unidad" : numFormateado;
  }

  // 1. GUARDA Y CONSOLIDA INVENTARIO: Evita duplicados cruzando nombres
  Future<void> guardarEnInventario(String ingrediente, String cantidadNuevaRaw, String nuevaFotoUrl) async {
    try {
      String hogarId = await _obtenerHogarIdDelUsuario();
      String nombreNuevo = ingrediente.trim().toUpperCase();
      
      final query = await _db.collection('inventarios')
          .where('hogarId', isEqualTo: hogarId)
          .get();

      DocumentSnapshot? docExistente;

      for (var doc in query.docs) {
        String nombreDb = doc['nombre'].toString().toUpperCase();
        if (nombreDb == nombreNuevo || nombreDb.contains(nombreNuevo) || nombreNuevo.contains(nombreDb)) {
          docExistente = doc;
          break;
        }
      }

      if (docExistente != null) {
        String cantidadDbRaw = docExistente['cantidad'].toString();

        var datosDb = _extraerCantidadYUnidad(cantidadDbRaw);
        var datosNuevos = _extraerCantidadYUnidad(cantidadNuevaRaw);

        double sumaCantidades = datosDb[0] + datosNuevos[0];
        String unidadFinal = datosNuevos[1].toString().isNotEmpty ? datosNuevos[1].toString() : datosDb[1].toString();

        String cantidadConsolidada = _formatearCantidadString(sumaCantidades, unidadFinal);

        await docExistente.reference.update({
          'cantidad': cantidadConsolidada,
          'ultima_foto_url': nuevaFotoUrl,
          'ultima_actualizacion': FieldValue.serverTimestamp(),
        });
        debugPrint("✅ Registro consolidado dinámicamente para $nombreNuevo");
      } else {
        await _db.collection('inventarios').add({
          'hogarId': hogarId, 
          'nombre': nombreNuevo,
          'cantidad': cantidadNuevaRaw.trim(),
          'ultima_foto_url': nuevaFotoUrl,
          'fecha_registro': FieldValue.serverTimestamp(),
          'ultima_actualizacion': FieldValue.serverTimestamp(),
        });
        debugPrint("✅ Nuevo ingrediente guardado en Firebase correctamente");
      }
    } catch (e) {
      debugPrint("❌ Error al guardar/consolidar en Firebase: $e");
      rethrow;
    }
  }

  // 2. OBTENER INVENTARIO FORMATEADO PARA EL CHAT (RAG)
  Future<String> obtenerInventarioParaIA() async {
    try {
      String hogarId = await _obtenerHogarIdDelUsuario();

      QuerySnapshot snapshot = await _db
          .collection('inventarios')
          .where('hogarId', isEqualTo: hogarId)
          .get();

      if (snapshot.docs.isEmpty) {
        return "El inventario actual está vacío.";
      }

      String lista = snapshot.docs.where((doc) {
        Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
        String cantidad = (data['cantidad'] ?? '0').toString().trim();
        return !cantidad.startsWith('0') && !cantidad.startsWith('-');
      }).map((doc) {
        Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
        // Conversión defensiva a String para evitar el TypeError
        String nombre = data['nombre']?.toString() ?? 'Sin nombre';
        String cantidad = data['cantidad']?.toString() ?? 'Sin cantidad';
        return "- $nombre (Cantidad: $cantidad)";
      }).join("\n");

      if (lista.isEmpty) return "El inventario actual está vacío (todos los insumos en 0).";

      return "CONTEXTO DEL INVENTARIO ACTUAL:\n$lista";
    } catch (e) {
      debugPrint("❌ Error al obtener inventario para IA: $e");
      return "No se pudo obtener el inventario debido a un error técnico.";
    }
  }

  // 3. AJUSTE AUTOMÁTICO DE STOCK (Mutaciones Atómicas)
  Future<void> ajustarStockAutomatico(List<Map<String, dynamic>> consumos) async {
    WriteBatch batch = _db.batch(); 
    String hogarId = await _obtenerHogarIdDelUsuario();

    try {
      for (var consumo in consumos) {
        String nombreBusqueda = consumo['nombre'].toString().trim().toUpperCase();
        double cantidadUsada = double.tryParse(consumo['cantidad_usada'].toString()) ?? 0;

        if (cantidadUsada <= 0) continue; 

        final query = await _db.collection('inventarios')
            .where('hogarId', isEqualTo: hogarId)
            .get();

        DocumentSnapshot? docParaRestar;
        
        for (var doc in query.docs) {
          String nombreDb = doc['nombre'].toString().toUpperCase();
          if (nombreDb == nombreBusqueda || nombreDb.contains(nombreBusqueda) || nombreBusqueda.contains(nombreDb)) {
            if (!doc['cantidad'].toString().trim().startsWith('0')) {
              docParaRestar = doc;
              break;
            }
            docParaRestar ??= doc; 
          }
        }

        if (docParaRestar != null) {
          String cantidadDbRaw = docParaRestar['cantidad'].toString().trim();
          var datosDb = _extraerCantidadYUnidad(cantidadDbRaw);
          double cantidadActualNum = datosDb[0];
          String unidadSufijo = datosDb[1];

          double nuevaCantidadNum = cantidadActualNum - cantidadUsada;
          if (nuevaCantidadNum < 0) nuevaCantidadNum = 0.0; 

          String nuevaCantidadString = _formatearCantidadString(nuevaCantidadNum, unidadSufijo);

          batch.update(docParaRestar.reference, {
            'cantidad': nuevaCantidadString,
            'ultima_actualizacion': FieldValue.serverTimestamp(),
          });
          
          debugPrint("📝 Batch preparado para ${docParaRestar['nombre']}: $cantidadDbRaw -> $nuevaCantidadString");
        } else {
          debugPrint("⚠️ Ingrediente no encontrado para consumo: $nombreBusqueda");
        }
      }

      await batch.commit();
      debugPrint("✅ Batch commit ejecutado con éxito. Stock sincronizado.");
    } catch (e) {
      debugPrint("❌ Error crítico en ajuste de stock: $e");
      rethrow;
    }
  }

  // 4. FLUJO REACTIVO EN TIEMPO REAL PARA EL CHAT (RAG)
  Stream<String> escucharInventarioParaIA() async* {
    String hogarId = await _obtenerHogarIdDelUsuario();

    yield* _db
        .collection('inventarios')
        .where('hogarId', isEqualTo: hogarId)
        .snapshots() 
        .map((snapshot) {
          if (snapshot.docs.isEmpty) {
            return "El inventario actual está vacío.";
          }

          String lista = snapshot.docs.where((doc) {
            Map<String, dynamic> data = doc.data();
            String cantidad = (data['cantidad'] ?? '0').toString().trim();
            return !cantidad.startsWith('0') && !cantidad.startsWith('-');
          }).map((doc) {
            Map<String, dynamic> data = doc.data();
            // Conversión defensiva a String
            String nombre = data['nombre']?.toString() ?? 'Sin nombre';
            String cantidad = data['cantidad']?.toString() ?? 'Sin cantidad';
            return "- $nombre (Cantidad: $cantidad)";
          }).join("\n");

          if (lista.isEmpty) {
            return "El inventario actual está vacío (todos los insumos en 0).";
          }

          return "CONTEXTO DEL INVENTARIO ACTUAL:\n$lista";
        });
  }
}

