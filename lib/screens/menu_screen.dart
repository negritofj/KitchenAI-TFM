

//VERSION 6


import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // ✨ INDISPENSABLE PARA EL PORTAPAPELES
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'inventory_screen.dart';
import 'inventory_list_screen.dart';
import 'chat_screen.dart';
import 'shopping_list_screen.dart';
import 'login_screen.dart';

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  final Color primaryDark = const Color(0xFF0F172A);
  final Color accentTech = const Color(0xFF06B6D4);
  
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Resuelve el hogarId del usuario autenticado en la sesión actual
  Future<String> _obtenerHogarId() async {
    final user = _auth.currentUser;
    if (user == null) return "hogar_default";
    final doc = await _db.collection('usuarios').doc(user.uid).get();
    if (!doc.exists || doc.data() == null) return "hogar_default";
    return (doc.data() as Map<String, dynamic>)['hogarId']?.toString() ?? "hogar_default";
  }

  /// Despliega el cuadro de diálogo para registrar una invitación en la nube y copiar el ID
  void _invitarMiembro() {
    final emailCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text("Invitar nuevo miembro", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: emailCtrl, 
          decoration: const InputDecoration(labelText: "Correo electrónico del invitado"),
          keyboardType: TextInputType.emailAddress,
        ),
        actions: [
          TextButton(
            onPressed: () {
              emailCtrl.dispose();
              Navigator.pop(context);
            }, 
            child: const Text("Cancelar", style: TextStyle(color: Colors.grey))
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: accentTech),
            onPressed: () async {
              String emailInput = emailCtrl.text.trim().toLowerCase();
              
              if (emailInput.isEmpty || !emailInput.contains('@')) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("⚠️ Por favor, introduce un correo electrónico válido.")),
                );
                return;
              }

              try {
                // Captura del ID de hogar del Administrador actual
                String hogarIdActual = await _obtenerHogarId();
                debugPrint("Pipeline Cloud: Registrando invitación para $emailInput en el hogar $hogarIdActual");

                // Escritura atómica en la colección
                await _db.collection('invitaciones_pendientes').add({
                  'email_invitado': emailInput,
                  'hogarId': hogarIdActual,
                  'fecha_invitacion': FieldValue.serverTimestamp(),
                });

                if (!mounted) return;
                emailCtrl.dispose();
                Navigator.pop(context); // Cierra el primer modal
                
                // ✨ SEGUNDO MODAL: ÉXITO Y COPIADO AL PORTAPAPELES
                showDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (context) => AlertDialog(
                    backgroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                    title: Row(
                      children: [
                        const Icon(Icons.check_circle, color: Colors.green),
                        const SizedBox(width: 8),
                        const Text("¡Invitación Lista!", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          "El usuario ha sido autorizado en la red. Envíale este código de Hogar para que pueda registrarse:", 
                          style: TextStyle(fontSize: 13)
                        ),
                        const SizedBox(height: 15),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey[300]!)
                          ),
                          child: SelectableText(
                            hogarIdActual, 
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 1, color: Color(0xFF0F172A))
                          ),
                        ),
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: () {
                          // Acción nativa para copiar al portapapeles del dispositivo
                          Clipboard.setData(ClipboardData(text: hogarIdActual));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text("✅ Código copiado al portapapeles. ¡Envíalo por WhatsApp!"), 
                              backgroundColor: Colors.green
                            ),
                          );
                        },
                        child: const Text("COPIAR CÓDIGO", style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: primaryDark),
                        onPressed: () => Navigator.pop(context),
                        child: const Text("CERRAR", style: TextStyle(color: Colors.white)),
                      )
                    ],
                  )
                );

              } catch (e) {
                debugPrint("❌ Error crítico en transacción de invitación: $e");
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text("Error al procesar la invitación en la nube: $e")),
                );
              }
            },
            child: const Text("Generar Código", style: TextStyle(color: Colors.white)),
          )
        ],
      ),
    );
  }

  /// Despliega la cola de solicitudes de membresía transaccionales
  void _mostrarNotificaciones(String hogarId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Solicitudes de Acceso"),
        content: SizedBox(
          width: 300,
          child: StreamBuilder<QuerySnapshot>(
            stream: _db.collection('solicitudes_acceso')
                .where('hogarId', isEqualTo: hogarId)
                .where('estado', isEqualTo: 'pendiente')
                .snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
              if (snapshot.data!.docs.isEmpty) return const Text("No hay solicitudes pendientes.");
              return ListView.builder(
                shrinkWrap: true,
                itemCount: snapshot.data!.docs.length,
                itemBuilder: (context, i) {
                  var doc = snapshot.data!.docs[i];
                  var data = doc.data() as Map<String, dynamic>;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(data['email_solicitante'] ?? 'Desconocido', style: const TextStyle(fontSize: 13)),
                    trailing: IconButton(
                      icon: const Icon(Icons.check_circle, color: Colors.green),
                      onPressed: () async {
                        await _db.collection('usuarios').doc(data['uid_solicitante']).update({'estado_acceso': 'activo'});
                        await _db.collection('solicitudes_acceso').doc(doc.id).delete();
                        if (context.mounted) Navigator.pop(context);
                      },
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final User? user = _auth.currentUser;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text("KITCHEN AI HUB", style: TextStyle(fontWeight: FontWeight.w300, letterSpacing: 3, color: Colors.white, fontSize: 18)),
        backgroundColor: primaryDark,
        elevation: 0,
        centerTitle: true,
        actions: [
          // Renderizado condicional del botón de invitaciones (solo Admin)
          StreamBuilder<DocumentSnapshot>(
            stream: _db.collection('usuarios').doc(user?.uid).snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData || !snapshot.data!.exists) return const SizedBox();
              var userData = snapshot.data!.data() as Map<String, dynamic>;
              if (userData['rol'] != 'administrador') return const SizedBox();
              return IconButton(icon: const Icon(Icons.person_add, color: Colors.white), onPressed: _invitarMiembro);
            },
          ),
          // Indicador de notificaciones (Stack Badge)
          StreamBuilder<DocumentSnapshot>(
            stream: _db.collection('usuarios').doc(user?.uid).snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData || !snapshot.data!.exists) return const SizedBox();
              var userData = snapshot.data!.data() as Map<String, dynamic>;
              if (userData['rol'] != 'administrador') return const SizedBox();
              String hogarId = userData['hogarId'] ?? '';
              
              return StreamBuilder<QuerySnapshot>(
                stream: _db.collection('solicitudes_acceso').where('hogarId', isEqualTo: hogarId).where('estado', isEqualTo: 'pendiente').snapshots(),
                builder: (context, snap) {
                  int count = snap.hasData ? snap.data!.docs.length : 0;
                  return IconButton(
                    onPressed: () => _mostrarNotificaciones(hogarId),
                    icon: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        const Icon(Icons.notifications_none, color: Colors.white),
                        if (count > 0)
                          Positioned(
                            right: -2, top: -2,
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                              child: Text('$count', style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold)),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white70), 
            onPressed: () => _auth.signOut().then((_) => Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const LoginScreen())))
          )
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(30.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 👤 SALUDO PERSONALIZADO
              StreamBuilder<DocumentSnapshot>(
                stream: _db.collection('usuarios').doc(user?.uid).snapshots(),
                builder: (context, snapshot) {
                  String nombre = snapshot.hasData && snapshot.data!.exists ? (snapshot.data!.data() as Map)['nombre'] ?? 'Chef' : 'Chef';
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Hola, $nombre 👋", style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: primaryDark)),
                      const SizedBox(height: 30),
                    ],
                  );
                },
              ),
              Expanded(
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  children: [
                    _buildMenuCard(context, "CENTRAL DE ESCANEO", "Identifica ingredientes", Icons.camera_enhance_outlined, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const InventoryScreen()))),
                    const SizedBox(height: 20),
                    _buildMenuCard(context, "GESTIÓN DE INVENTARIO", "Control de stock", Icons.inventory_2_outlined, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const InventoryListScreen()))),
                    const SizedBox(height: 20),
                    _buildMenuCard(context, "LISTA DE COMPRAS", "Consolidado inteligente", Icons.playlist_add_check_rounded, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const ShoppingListScreen()))),
                    const SizedBox(height: 20),
                    _buildMenuCard(context, "ASISTENTE NEO-KITCHEN", "Chat inteligente", Icons.auto_awesome_outlined, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const ChatScreen())), isHighlight: true),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMenuCard(BuildContext context, String title, String sub, IconData icon, VoidCallback onTap, {bool isHighlight = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        padding: const EdgeInsets.all(25),
        decoration: BoxDecoration(
          color: isHighlight ? primaryDark : Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: isHighlight ? accentTech : Colors.grey[200]!, width: 1),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)],
        ),
        child: Row(
          children: [
            Icon(icon, size: 35, color: isHighlight ? accentTech : primaryDark),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontWeight: FontWeight.bold, color: isHighlight ? Colors.white : primaryDark, letterSpacing: 1)),
                  Text(sub, style: TextStyle(fontSize: 12, color: isHighlight ? Colors.white70 : Colors.grey)),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, size: 14, color: isHighlight ? accentTech : Colors.grey),
          ],
        ),
      ),
    );
  }
}

