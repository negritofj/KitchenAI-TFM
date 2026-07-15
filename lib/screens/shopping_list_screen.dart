import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart'; 
import 'package:intl/intl.dart'; 

class ShoppingListScreen extends StatefulWidget {
  const ShoppingListScreen({super.key});

  @override
  State<ShoppingListScreen> createState() => _ShoppingListScreenState();
}

class _ShoppingListScreenState extends State<ShoppingListScreen> {
  final Color primaryDark = const Color(0xFF0F172A);
  final Color accentTech = const Color(0xFF06B6D4);
  final Color bgLight = const Color(0xFFF8FAFC);

  final TextEditingController _manualItemCtrl = TextEditingController();
  final List<Map<String, dynamic>> _articulosManuales = [];
  final Map<String, bool> _itemsChequeados = {};

  // Variables de estado para la lógica multitenant y sobrescritura
  late Future<String> _hogarIdFuture;
  String? _listaAbiertaId;

  @override
  void initState() {
    super.initState();
    _hogarIdFuture = _obtenerHogarId();
  }

  @override
  void dispose() {
    _manualItemCtrl.dispose();
    super.dispose();
  }

  // Resuelve el hogarId
  Future<String> _obtenerHogarId() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return "hogar_default";
    try {
      final doc = await FirebaseFirestore.instance.collection('usuarios').doc(user.uid).get();
      return doc.data()?['hogarId']?.toString() ?? "hogar_default";
    } catch (e) {
      debugPrint("Error al obtener hogarId: $e");
    }
    return "hogar_default";
  }

  bool _isItemChecked(String id) => _itemsChequeados[id] ?? false;
  
  void _toggleItem(String id, bool? value) {
    setState(() {
      _itemsChequeados[id] = value ?? false;
    });
  }

  // PREGUNTAR ANTES DE GUARDAR (Sobrescribir vs Nueva)
  void _procesarGuardado(List<Map<String, dynamic>> todosLosArticulos, String hogarId) {
    if (todosLosArticulos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("No hay artículos en la lista para guardar.")),
      );
      return;
    }

    if (_listaAbiertaId != null) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          title: Text("Guardar Lista", style: TextStyle(color: primaryDark, fontWeight: FontWeight.bold, fontSize: 16)),
          content: const Text("Estás editando una lista guardada previamente. ¿Qué deseas hacer?"),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _ejecutarGuardadoEnFirebase(todosLosArticulos, hogarId, esNueva: false); // Sobrescribir
              },
              child: const Text("SOBRESCRIBIR", style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: primaryDark),
              onPressed: () {
                Navigator.pop(ctx);
                _ejecutarGuardadoEnFirebase(todosLosArticulos, hogarId, esNueva: true); // Nueva
              },
              child: const Text("CREAR NUEVA", style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
    } else {
      _ejecutarGuardadoEnFirebase(todosLosArticulos, hogarId, esNueva: true);
    }
  }

  // EJECUCIÓN DEL GUARDADO EN FIRESTORE
  Future<void> _ejecutarGuardadoEnFirebase(List<Map<String, dynamic>> todosLosArticulos, String hogarId, {required bool esNueva}) async {
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator(color: Color(0xFF06B6D4))),
      );

      List<Map<String, dynamic>> itemsParaGuardar = todosLosArticulos.map((item) => {
        'nombre': item['nombre'],
        'tipo': item['tipo'], 
        'estado_stock': item['estado_stock'],
        'comprado': _isItemChecked(item['id']),
      }).toList();

      if (esNueva) {
        DocumentReference docRef = await FirebaseFirestore.instance.collection('listas_compras').add({
          'hogarId': hogarId,
          'fecha_creacion': FieldValue.serverTimestamp(),
          'items': itemsParaGuardar,
        });
        _listaAbiertaId = docRef.id;
      } else {
        await FirebaseFirestore.instance.collection('listas_compras').doc(_listaAbiertaId).update({
          'items': itemsParaGuardar,
          'fecha_modificacion': FieldValue.serverTimestamp(),
        });
      }

      if (!mounted) return;
      Navigator.pop(context); 
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: accentTech,
          content: Text(esNueva ? "¡Nueva lista de compras guardada con éxito!" : "¡Lista sobrescrita correctamente!"),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error al guardar la lista: $e")),
      );
    }
  }

  // ELIMINAR LISTAS VIEJAS
  Future<void> _eliminarLista(String docId) async {
    try {
      await FirebaseFirestore.instance.collection('listas_compras').doc(docId).delete();
      if (_listaAbiertaId == docId) {
        setState(() => _listaAbiertaId = null);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Lista eliminada del historial."), backgroundColor: Colors.redAccent),
        );
      }
    } catch (e) {
      debugPrint("Error eliminando lista: $e");
    }
  }

  // MOSTRAR HISTORIAL DE LISTAS GUARDADAS
  void _mostrarHistorialListas(String hogarId) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(16),
          height: MediaQuery.of(context).size.height * 0.5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
                ),
              ),
              Text(
                "SELECCIONAR LISTA GUARDADA",
                style: TextStyle(color: primaryDark, fontSize: 13, fontWeight: FontWeight.bold, letterSpacing: 0.5),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('listas_compras')
                      .where('hogarId', isEqualTo: hogarId) 
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) return Center(child: Text("Error: ${snapshot.error}"));
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator(color: Color(0xFF06B6D4)));
                    }
                    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                      return const Center(child: Text("No tienes listas guardadas.", style: TextStyle(color: Colors.grey, fontSize: 12)));
                    }

                    // ORDENAMIENTO EN MEMORIA
                    var docs = snapshot.data!.docs;
                    docs.sort((a, b) {
                      Timestamp tA = (a.data() as Map<String, dynamic>)['fecha_creacion'] ?? Timestamp.now();
                      Timestamp tB = (b.data() as Map<String, dynamic>)['fecha_creacion'] ?? Timestamp.now();
                      return tB.compareTo(tA);
                    });

                    return ListView.builder(
                      itemCount: docs.length,
                      itemBuilder: (context, idx) {
                        var doc = docs[idx];
                        var data = doc.data() as Map<String, dynamic>;
                        
                        String fechaFormateada = "Lista sin fecha";
                        if (data['fecha_creacion'] != null) {
                          Timestamp t = data['fecha_creacion'] as Timestamp;
                          fechaFormateada = DateFormat('dd/MM/yyyy - hh:mm a').format(t.toDate());
                        }

                        List itemsRaw = data['items'] ?? [];

                        return Card(
                          elevation: 0,
                          margin: const EdgeInsets.only(bottom: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: BorderSide(color: Colors.grey[200]!),
                          ),
                          child: ListTile(
                            leading: Icon(Icons.receipt_long_rounded, color: accentTech),
                            title: Text(fechaFormateada, style: TextStyle(color: primaryDark, fontSize: 13, fontWeight: FontWeight.w600)),
                            subtitle: Text("${itemsRaw.length} artículos registrados", style: const TextStyle(fontSize: 11)),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 18),
                                  onPressed: () {
                                    showDialog(
                                      context: context,
                                      builder: (ctx) => AlertDialog(
                                        backgroundColor: Colors.white,
                                        title: const Text("Eliminar Lista", style: TextStyle(fontSize: 16)),
                                        content: const Text("¿Estás seguro de que quieres eliminar esta lista guardada?"),
                                        actions: [
                                          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancelar", style: TextStyle(color: Colors.grey))),
                                          ElevatedButton(
                                            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                                            onPressed: () {
                                              Navigator.pop(ctx);
                                              _eliminarLista(doc.id);
                                            },
                                            child: const Text("Eliminar", style: TextStyle(color: Colors.white)),
                                          )
                                        ],
                                      )
                                    );
                                  },
                                ),
                                Icon(Icons.arrow_forward_ios_rounded, color: Colors.grey[400], size: 14),
                              ],
                            ),
                            onTap: () {
                              setState(() {
                                _listaAbiertaId = doc.id; 
                                _articulosManuales.clear();
                                _itemsChequeados.clear();

                                for (int i = 0; i < itemsRaw.length; i++) {
                                  var item = itemsRaw[i];
                                  String idUnico = "${item['tipo']}_${i}_${DateTime.now().millisecondsSinceEpoch}";
                                  
                                  if (item['tipo'] == 'manual') {
                                    _articulosManuales.add({
                                      'id': idUnico,
                                      'nombre': item['nombre'],
                                      'tipo': 'manual',
                                      'estado_stock': 'MANUAL',
                                      'subtexto': 'Recuperado de lista guardada',
                                    });
                                  }
                                  _itemsChequeados[idUnico] = item['comprado'] ?? false;
                                }
                              });
                              Navigator.pop(context);
                            },
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgLight,
      appBar: AppBar(
        automaticallyImplyLeading: false, // ✨ Previene que Flutter ponga la flecha por defecto a la izquierda
        title: const Text(
          "LISTA DE COMPRAS", // Texto simplificado un poco para dar espacio al botón
          style: TextStyle(fontWeight: FontWeight.w300, letterSpacing: 1.5, color: Colors.white, fontSize: 16),
        ),
        backgroundColor: primaryDark,
        elevation: 0,
        centerTitle: true,
        actions: [
          // ✨ AQUÍ ESTÁ EL NUEVO BOTÓN DE REGRESAR A LA DERECHA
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
      body: FutureBuilder<String>(
        future: _hogarIdFuture,
        builder: (context, snapshotHogar) {
          if (snapshotHogar.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: Color(0xFF06B6D4)));
          }
          if (snapshotHogar.hasError || !snapshotHogar.hasData) {
            return const Center(child: Text("Error al cargar perfil del usuario."));
          }

          String hogarIdDinamico = snapshotHogar.data!;

          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('inventarios')
                .where('hogarId', isEqualTo: hogarIdDinamico)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) return Center(child: Text("ERROR: ${snapshot.error}"));
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator(color: Color(0xFF06B6D4)));
              }

              List<Map<String, dynamic>> itemsSugeridos = [];
              if (snapshot.hasData) {
                for (var doc in snapshot.data!.docs) {
                  final data = doc.data() as Map<String, dynamic>;
                  String cantLimpia = data['cantidad'].toString().replaceAll(RegExp(r'[a-zA-Z\s]'), '');
                  final double cantidad = double.tryParse(cantLimpia) ?? 0.0;
                  final double cantidadMaxima = double.tryParse(data['cantidad_maxima']?.toString() ?? '1.5') ?? 1.5;
                  final double porcentajeStock = cantidad / cantidadMaxima;

                  if (cantidad <= 0 || porcentajeStock <= 0.20) {
                    itemsSugeridos.add({
                      'id': doc.id,
                      'nombre': (data['nombre'] ?? '').toString().toUpperCase(),
                      'tipo': 'sugerido',
                      'estado_stock': cantidad <= 0 ? "SIN STOCK" : "BAJO STOCK",
                      'subtexto': "Sugerido por falta de stock óptimo",
                    });
                  }
                }
              }

              final List<Map<String, dynamic>> listaTotalConsolidada = [
                ...itemsSugeridos,
                ..._articulosManuales
              ];

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _mostrarHistorialListas(hogarIdDinamico), 
                            icon: const Icon(Icons.folder_open_outlined, size: 18),
                            label: const Text("ABRIR GUARDADA"),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: primaryDark,
                              side: BorderSide(color: Colors.grey[300]!),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _procesarGuardado(listaTotalConsolidada, hogarIdDinamico), 
                            icon: const Icon(Icons.save_outlined, size: 18, color: Colors.white),
                            label: const Text("GUARDAR LISTA", style: TextStyle(color: Colors.white)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryDark,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.02),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                )
                              ],
                            ),
                            child: TextField(
                              controller: _manualItemCtrl,
                              style: TextStyle(color: primaryDark, fontSize: 13),
                              decoration: InputDecoration(
                                prefixIcon: Icon(Icons.playlist_add_rounded, color: Colors.grey[400], size: 20),
                                hintText: "Añadir artículo manual (ej: Escoba, Servilletas)...",
                                hintStyle: TextStyle(color: Colors.grey[400], fontSize: 13),
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                              ),
                              onSubmitted: (_) {
                                if (_manualItemCtrl.text.trim().isNotEmpty) {
                                  setState(() {
                                    String texto = _manualItemCtrl.text.trim().toUpperCase();
                                    String idUnico = "manual_${DateTime.now().millisecondsSinceEpoch}";
                                    _articulosManuales.add({
                                      'id': idUnico,
                                      'nombre': texto,
                                      'tipo': 'manual',
                                      'estado_stock': 'MANUAL',
                                      'subtexto': 'Añadido manualmente fuera de despensa',
                                    });
                                    _manualItemCtrl.clear();
                                  });
                                }
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            color: accentTech,
                            child: IconButton(
                              icon: const Icon(Icons.add, color: Colors.white),
                              onPressed: () {
                                if (_manualItemCtrl.text.trim().isNotEmpty) {
                                  setState(() {
                                    String texto = _manualItemCtrl.text.trim().toUpperCase();
                                    String idUnico = "manual_${DateTime.now().millisecondsSinceEpoch}";
                                    _articulosManuales.add({
                                      'id': idUnico,
                                      'nombre': texto,
                                      'tipo': 'manual',
                                      'estado_stock': 'MANUAL',
                                      'subtexto': 'Añadido manualmente fuera de despensa',
                                    });
                                    _manualItemCtrl.clear();
                                  });
                                }
                              },
                            ),
                          ),
                        )
                      ],
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Row(
                      children: [
                        Container(
                          width: 4,
                          height: 16,
                          decoration: BoxDecoration(color: accentTech, borderRadius: BorderRadius.circular(2)),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          "ALIMENTOS Y ARTÍCULOS (${listaTotalConsolidada.length})",
                          style: TextStyle(color: primaryDark.withValues(alpha: 0.6), fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: listaTotalConsolidada.isEmpty
                        ? const Center(
                            child: Text(
                              "¡Tu despensa está perfecta! No necesitas agregar nada.",
                              style: TextStyle(color: Colors.grey, fontSize: 13),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            itemCount: listaTotalConsolidada.length,
                            itemBuilder: (context, index) {
                              final item = listaTotalConsolidada[index];
                              final String id = item['id'];
                              final bool esManual = item['tipo'] == 'manual';
                              final bool esAgotado = item['estado_stock'] == "SIN STOCK";

                              String tagTexto = item['estado_stock'];
                              Color tagColor = Colors.amber[700]!;
                              Color tagBg = Colors.amber.withValues(alpha: 0.15);

                              if (esAgotado) {
                                tagColor = Colors.redAccent;
                                tagBg = Colors.redAccent.withValues(alpha: 0.1);
                              } else if (esManual) {
                                tagColor = accentTech;
                                tagBg = accentTech.withValues(alpha: 0.12);
                              }

                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: Colors.grey[200]!),
                                ),
                                child: ListTile(
                                  dense: true,
                                  leading: Checkbox(
                                    value: _isItemChecked(id),
                                    onChanged: (val) => _toggleItem(id, val),
                                    activeColor: accentTech,
                                  ),
                                  title: Text(
                                    item['nombre'],
                                    style: TextStyle(
                                      fontWeight: FontWeight.w500,
                                      fontSize: 13,
                                      color: primaryDark,
                                      decoration: _isItemChecked(id) ? TextDecoration.lineThrough : null,
                                    ),
                                  ),
                                  subtitle: Text(
                                    item['subtexto'],
                                    style: const TextStyle(color: Colors.grey, fontSize: 11),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: tagBg,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          tagTexto,
                                          style: TextStyle(color: tagColor, fontSize: 10, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                                        onPressed: () {
                                          setState(() {
                                            if (esManual) {
                                              _articulosManuales.removeWhere((m) => m['id'] == id);
                                            } else {
                                              _itemsChequeados[id] = true; 
                                            }
                                          });
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          );
        }
      ),
    );
  }
}


