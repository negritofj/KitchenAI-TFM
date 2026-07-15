import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart'; // ✨ Importante para leer el usuario actual

// Enumerador para controlar el estado de los filtros
enum FiltroInventario { todos, conStock, sinStock }

class InventoryListScreen extends StatefulWidget {
  const InventoryListScreen({super.key});

  @override
  State<InventoryListScreen> createState() => _InventoryListScreenState();
}

class _InventoryListScreenState extends State<InventoryListScreen> {
  final Color primaryDark = const Color(0xFF0F172A);
  final Color accentTech = const Color(0xFF06B6D4);
  final Color bgLight = const Color(0xFFF8FAFC);

  // Estado del filtro inicial: Muestra todos por defecto
  FiltroInventario _filtroSeleccionado = FiltroInventario.todos;
  
  // ✨ Variable para almacenar el ID del hogar de forma asíncrona
  late Future<String> _hogarIdFuture;

  @override
  void initState() {
    super.initState();
    // Inicializamos la búsqueda del hogar al abrir la pantalla
    _hogarIdFuture = _obtenerHogarId();
  }

  // ✨ MÉTODO NUEVO: Resuelve el hogarId del usuario activo
  Future<String> _obtenerHogarId() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return "hogar_default";
    try {
      final doc = await FirebaseFirestore.instance.collection('usuarios').doc(user.uid).get();
      if (doc.exists && doc.data() != null) {
        return (doc.data() as Map<String, dynamic>)['hogarId']?.toString() ?? "hogar_default";
      }
    } catch (e) {
      debugPrint("Error al obtener hogarId: $e");
    }
    return "hogar_default";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgLight,
      appBar: AppBar(
        automaticallyImplyLeading: false, // ✨ Previene que Flutter ponga la flecha izquierda por defecto
        title: const Text(
          "DATOS DE INVENTARIO", 
          style: TextStyle(fontWeight: FontWeight.w300, letterSpacing: 2, color: Colors.white, fontSize: 16)
        ),
        backgroundColor: primaryDark,
        elevation: 0,
        centerTitle: true,
        actions: [
          // ✨ AQUÍ ESTÁ EL BOTÓN DE REGRESAR EN LA ESQUINA SUPERIOR DERECHA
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
      body: Column(
        children: [
          // ================= BOTONERA DE FILTROS REALTIME =================
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
            child: LayoutBuilder(
              builder: (context, constraints) {
                return ToggleButtons(
                  constraints: BoxConstraints(
                    minWidth: (constraints.maxWidth - 4) / 3, 
                    minHeight: 38,
                  ),
                  borderRadius: BorderRadius.circular(10),
                  fillColor: accentTech.withValues(alpha: 0.15),
                  selectedColor: accentTech,
                  color: Colors.grey[600],
                  borderColor: Colors.grey[200],
                  selectedBorderColor: accentTech.withValues(alpha: 0.5),
                  isSelected: [
                    _filtroSeleccionado == FiltroInventario.todos,
                    _filtroSeleccionado == FiltroInventario.conStock,
                    _filtroSeleccionado == FiltroInventario.sinStock,
                  ],
                  onPressed: (int index) {
                    setState(() {
                      if (index == 0) _filtroSeleccionado = FiltroInventario.todos;
                      if (index == 1) _filtroSeleccionado = FiltroInventario.conStock;
                      if (index == 2) _filtroSeleccionado = FiltroInventario.sinStock;
                    });
                  },
                  children: const [
                    Text("TODOS", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                    Text("CON STOCK", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                    Text("AGOTADOS", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                  ],
                );
              },
            ),
          ),

          // ================= LISTADO DE INVENTARIO RECONFIGURADO Y SEGURO =================
          Expanded(
            child: FutureBuilder<String>(
              future: _hogarIdFuture,
              builder: (context, snapshotHogar) {
                // 1. Esperamos a saber a qué hogar pertenece el usuario
                if (snapshotHogar.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator(color: Color(0xFF06B6D4)));
                }
                if (snapshotHogar.hasError || !snapshotHogar.hasData) {
                  return const Center(child: Text("Error al verificar credenciales del hogar."));
                }

                String hogarIdDinamico = snapshotHogar.data!;

                // 2. Ejecutamos la consulta en tiempo real filtrada dinámicamente
                return StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('inventarios')
                      .where('hogarId', isEqualTo: hogarIdDinamico) // ✨ INYECCIÓN DINÁMICA DEL ID
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) return Center(child: Text("ERROR: ${snapshot.error}"));
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator(color: Color(0xFF06B6D4)));
                    }

                    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                      return const Center(child: Text("No hay elementos en el inventario."));
                    }

                    // Filtrado reactivo en memoria local con parse numérico robusto
                    final docsFiltrados = snapshot.data!.docs.where((doc) {
                      final data = doc.data() as Map<String, dynamic>;
                      
                      // Sanitizamos la lectura aislando solo números por si hay texto residual en la BD
                      String cantSustraida = data['cantidad'].toString().replaceAll(RegExp(r'[a-zA-Z\s]'), '');
                      final double cantidad = double.tryParse(cantSustraida) ?? 0.0;

                      switch (_filtroSeleccionado) {
                        case FiltroInventario.conStock:
                          return cantidad > 0;
                        case FiltroInventario.sinStock:
                          return cantidad <= 0;
                        case FiltroInventario.todos:
                          return true;
                      }
                    }).toList();

                    if (docsFiltrados.isEmpty) {
                      return const Center(
                        child: Text(
                          "No hay elementos que coincidan con el filtro", 
                          style: TextStyle(color: Colors.grey, fontSize: 13)
                        )
                      );
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      itemCount: docsFiltrados.length,
                      itemBuilder: (context, index) {
                        var doc = docsFiltrados[index];
                        var data = doc.data() as Map<String, dynamic>;
                        
                        // Extraemos y validamos numéricamente las cantidades
                        String cantSustraida = data['cantidad'].toString().replaceAll(RegExp(r'[a-zA-Z\s]'), '');
                        final double cantidad = double.tryParse(cantSustraida) ?? 0.0;
                        final double cantidadMaxima = double.tryParse(data['cantidad_maxima']?.toString() ?? '1.5') ?? 1.5; 
                        
                        // Lógica del umbral predictivo del 20%
                        final double porcentajeStock = cantidad / cantidadMaxima;
                        final bool estaAgotado = cantidad <= 0;
                        final bool estaBajoStock = cantidad > 0 && porcentajeStock <= 0.20;

                        // Asignación de estilos dinámicos según el stock real
                        Color borderCardColor = Colors.grey[200]!;
                        Color alertColor = accentTech;
                        IconData iconCard = Icons.edit_note;

                        if (estaAgotado) {
                          borderCardColor = Colors.redAccent.withValues(alpha: 0.2);
                          alertColor = Colors.redAccent;
                          iconCard = Icons.warning_amber_rounded;
                        } else if (estaBajoStock) {
                          borderCardColor = Colors.amber.withValues(alpha: 0.3);
                          alertColor = Colors.amber[700]!;
                          iconCard = Icons.error_outline_rounded;
                        }

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: borderCardColor),
                          ),
                          child: ListTile(
                            onTap: () => _mostrarDialogoEdicion(context, doc.id, data),
                            leading: Icon(iconCard, color: alertColor),
                            title: Text(
                              data['nombre'] ?? '', 
                              style: TextStyle(
                                fontWeight: FontWeight.bold, 
                                fontSize: 14,
                                color: estaAgotado ? Colors.grey[400] : primaryDark
                              )
                            ),
                            subtitle: Text(
                              "CANTIDAD: $cantidad ${data['unidad'] ?? ''}",
                              style: TextStyle(
                                fontFamily: 'monospace', 
                                fontSize: 12,
                                fontWeight: (estaAgotado || estaBajoStock) ? FontWeight.bold : FontWeight.normal,
                                color: alertColor
                              )
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                              onPressed: () => _eliminarItem(doc.id),
                            ),
                          ),
                        );
                      },
                    );
                  },
                );
              }
            ),
          ),
        ],
      ),
    );
  }

  // ================= DIÁLOGO DE EDICIÓN SANITIZADO (EVITA TEXTO EN CANTIDAD) =================
  void _mostrarDialogoEdicion(BuildContext context, String docId, Map<String, dynamic> data) {
    // Aislar la parte numérica al abrir el modal por si la BD está sucia
    String cantidadInicial = data['cantidad'].toString().replaceAll(RegExp(r'[a-zA-Z\s]'), '');
    
    final TextEditingController nombreCtrl = TextEditingController(text: data['nombre']);
    final TextEditingController cantidadCtrl = TextEditingController(text: cantidadInicial);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: Text(
          "CORREGIR TELEMETRÍA", 
          style: TextStyle(color: primaryDark, fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 1)
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nombreCtrl, 
              decoration: const InputDecoration(labelText: "Ingrediente")
            ),
            TextField(
              controller: cantidadCtrl, 
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: "Cantidad",
                suffixText: data['unidad'] ?? '', 
                suffixStyle: const TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              nombreCtrl.dispose();
              cantidadCtrl.dispose();
              Navigator.pop(context);
            }, 
            child: const Text("CANCELAR", style: TextStyle(color: Colors.grey))
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: accentTech,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))
            ),
            onPressed: () async {
              // Filtrado estricto: Eliminamos letras o caracteres extraños antes de guardar
              String textoLimpio = cantidadCtrl.text.replaceAll(RegExp(r'[a-zA-Z\s]'), '');
              double? numeroValidado = double.tryParse(textoLimpio);

              await FirebaseFirestore.instance.collection('inventarios').doc(docId).update({
                'nombre': nombreCtrl.text.toUpperCase(),
                'cantidad': numeroValidado ?? 0.0, // Forzamos un valor numérico real
              });

              nombreCtrl.dispose();
              cantidadCtrl.dispose();
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text("GUARDAR", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _eliminarItem(String docId) async {
    await FirebaseFirestore.instance.collection('inventarios').doc(docId).delete();
  }
}


