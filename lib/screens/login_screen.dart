import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'menu_screen.dart'; 

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _ThemeColors {
  static const Color primaryDark = Color(0xFF0F172A);
  static const Color accentTech = Color(0xFF06B6D4);
  static const Color bgLight = Color(0xFFF8FAFC);
}

class _LoginScreenState extends State<LoginScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final _formKey = GlobalKey<FormState>();
  
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  final TextEditingController _hogarIdCtrl = TextEditingController(); 
  
  // ✨ NUEVOS CONTROLADORES
  final TextEditingController _nombreCtrl = TextEditingController();
  final TextEditingController _apellidoCtrl = TextEditingController();

  bool _isLoading = false;
  bool _isRegistering = false;
  bool _obscurePassword = true;
  bool _unirseHogarExistente = false; 

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _hogarIdCtrl.dispose();
    _nombreCtrl.dispose();
    _apellidoCtrl.dispose();
    super.dispose();
  }

  Future<void> _procesarAutenticacion() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      if (_isRegistering) {
        UserCredential credenciales = await _auth.createUserWithEmailAndPassword(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text.trim(),
        );

        final User? usuarioCreado = credenciales.user;

        if (usuarioCreado != null) {
          // ✨ AHORA TOMAMOS EL NOMBRE Y APELLIDO REAL DEL FORMULARIO
          String nombreReal = _nombreCtrl.text.trim();
          String apellidoReal = _apellidoCtrl.text.trim();

          if (_unirseHogarExistente) {
            String hogarIdDestino = _hogarIdCtrl.text.trim();
            await _db.collection('usuarios').doc(usuarioCreado.uid).set({
              'nombre': nombreReal,
              'apellido': apellidoReal,
              'email': usuarioCreado.email,
              'hogarId': hogarIdDestino,
              'fecha_registro': FieldValue.serverTimestamp(),
              'rol': 'miembro',
              'estado_acceso': 'pendiente' 
            });

            await _db.collection('solicitudes_acceso').add({
              'hogarId': hogarIdDestino,
              'uid_solicitante': usuarioCreado.uid,
              'email_solicitante': usuarioCreado.email,
              'estado': 'pendiente',
              'fecha_solicitud': FieldValue.serverTimestamp()
            });
          } else {
            String nuevoHogarId = "hogar_${usuarioCreado.uid.substring(0, 8)}";
            await _db.collection('usuarios').doc(usuarioCreado.uid).set({
              'nombre': nombreReal,
              'apellido': apellidoReal,
              'email': usuarioCreado.email,
              'hogarId': nuevoHogarId,
              'fecha_registro': FieldValue.serverTimestamp(),
              'rol': 'administrador', 
              'estado_acceso': 'activo' 
            });
          }
        }
      } else {
        await _auth.signInWithEmailAndPassword(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text.trim(),
        );
      }

      if (!mounted) return;
      
      if (_isRegistering && _unirseHogarExistente) {
         ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Solicitud enviada. Esperando aprobación."),
            backgroundColor: Color(0xFF06B6D4),
          ),
        );
      }

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const MenuScreen()),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: ${e.toString()}"), backgroundColor: Colors.redAccent),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _ThemeColors.bgLight,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                const Icon(Icons.blur_on_rounded, size: 72, color: _ThemeColors.accentTech),
                const SizedBox(height: 24),
                
                // ✨ CAMPOS DE NOMBRE Y APELLIDO (Solo visibles en registro)
                if (_isRegistering) ...[
                  TextFormField(
                    controller: _nombreCtrl,
                    decoration: const InputDecoration(labelText: "Nombre", filled: true, fillColor: Colors.white),
                    validator: (val) => _isRegistering && (val == null || val.isEmpty) ? "Ingresa tu nombre" : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _apellidoCtrl,
                    decoration: const InputDecoration(labelText: "Apellido", filled: true, fillColor: Colors.white),
                    validator: (val) => _isRegistering && (val == null || val.isEmpty) ? "Ingresa tu apellido" : null,
                  ),
                  const SizedBox(height: 16),
                ],

                TextFormField(
                  controller: _emailCtrl,
                  decoration: const InputDecoration(labelText: "Correo Electrónico", filled: true, fillColor: Colors.white),
                  validator: (val) => (val == null || !val.contains('@')) ? "Correo inválido" : null,
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _passwordCtrl,
                  obscureText: _obscurePassword,
                  decoration: const InputDecoration(labelText: "Contraseña", filled: true, fillColor: Colors.white),
                  validator: (val) => (val == null || val.length < 6) ? "Mínimo 6 caracteres" : null,
                ),
                
                if (_isRegistering) ...[
                  const SizedBox(height: 16),
                  Container(
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                    child: SwitchListTile(
                      title: const Text("Unirme a hogar existente", style: TextStyle(fontSize: 14)),
                      value: _unirseHogarExistente,
                      thumbColor: WidgetStateProperty.resolveWith<Color>((states) => 
                        states.contains(WidgetState.selected) ? _ThemeColors.accentTech : Colors.grey),
                      trackColor: WidgetStateProperty.resolveWith<Color>((states) => 
                        states.contains(WidgetState.selected) ? _ThemeColors.accentTech.withValues(alpha:  0.5) : Colors.grey.withValues(alpha:0.3)),
                      onChanged: (bool value) => setState(() => _unirseHogarExistente = value),
                    ),
                  ),
                  
                  if (_unirseHogarExistente) ...[
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _hogarIdCtrl,
                      decoration: const InputDecoration(labelText: "ID del Hogar", filled: true, fillColor: Colors.white),
                      validator: (val) => (_unirseHogarExistente && (val == null || val.isEmpty)) ? "Ingresa el ID" : null,
                    ),
                  ]
                ],

                const SizedBox(height: 32),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _ThemeColors.primaryDark,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 12),
                  ),
                  onPressed: _isLoading ? null : _procesarAutenticacion,
                  child: Text(_isRegistering ? "CREAR CUENTA" : "INICIAR SESIÓN", style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => setState(() => _isRegistering = !_isRegistering),
                  child: Text(
                    _isRegistering ? "¿Ya tienes cuenta? Inicia Sesión" : "¿Crear cuenta nueva?",
                    style: const TextStyle(color: _ThemeColors.accentTech),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}



