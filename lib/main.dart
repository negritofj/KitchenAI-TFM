/*import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
// Este import es vital para que main encuentre tu nueva pantalla
import 'package:kitchen_ai/screens/chat_screen.dart'; 

void main() async {
  // 1. Asegura que los servicios de Flutter estén listos antes de iniciar Firebase
  WidgetsFlutterBinding.ensureInitialized();
  
  // 2. Inicializa Firebase con las credenciales automáticas
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const KitchenAI());
}

class KitchenAI extends StatelessWidget {
  const KitchenAI({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kitchen AI',
      debugShowCheckedModeBanner: false, // Quita la banda roja de "Debug"
      theme: ThemeData(
        // Usamos un esquema de colores basado en naranja (color de cocina/comida)
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.orange),
        useMaterial3: true,
      ),
      // Aquí le decimos que la pantalla de inicio es nuestro nuevo Chat
      home: const ChatScreen(), 
    );
  }
}*/

/*import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:kitchen_ai/screens/chat_screen.dart'; 

// Importación del escáner (asegúrate de que el archivo existe en lib/utils/list_models.dart)
import 'package:kitchen_ai/utils/list_models.dart'; 

void main() async {
  // 1. Inicialización de Flutter
  WidgetsFlutterBinding.ensureInitialized();
  
  // 2. Escaneo de modelos (Lo que nos dirá el ID correcto en la consola)
  print("🚀 Escaneando modelos disponibles...");
  try {
    await ModelScanner.listAvailableModels();
  } catch (e) {
    print("⚠️ Nota: El escáner falló pero seguiremos con la app: $e");
  }

  // 3. Inicialización de Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // 4. Arrancar la aplicación
  runApp(const KitchenAI());
}

class KitchenAI extends StatelessWidget {
  const KitchenAI({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kitchen AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.orange),
        useMaterial3: true,
      ),
      home: const ChatScreen(), 
    );
  }
}*/










/*
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

// Importamos las dos pantallas para tenerlas a mano
import 'package:kitchen_ai/screens/chat_screen.dart'; 
import 'package:kitchen_ai/screens/inventory_screen.dart'; // 🟢 NUEVA IMPORTACIÓN

// Importación del escáner
import 'package:kitchen_ai/utils/list_models.dart'; 

void main() async {
  // 1. Inicialización de Flutter
  WidgetsFlutterBinding.ensureInitialized();
  
  // 2. Escaneo de modelos (mantenlo para verificar conexión)
  print("🚀 Escaneando modelos disponibles...");
  try {
    await ModelScanner.listAvailableModels();
  } catch (e) {
    print("⚠️ Nota: El escáner falló pero seguiremos con la app: $e");
  }

  // 3. Inicialización de Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // 4. Arrancar la aplicación
  runApp(const KitchenAI());
}

class KitchenAI extends StatelessWidget {
  const KitchenAI({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kitchen AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.orange),
        useMaterial3: true,
      ),
      // 🟢 CAMBIO AQUÍ: Ahora la app inicia en el Escáner de Inventario
      home: const InventoryScreen(), 
    );
  }
}

*/







// version antes del 12 de julio 2026
/*
  import 'package:flutter/material.dart';
  import 'package:firebase_core/firebase_core.dart';
  import 'firebase_options.dart'; // Este archivo lo genera FlutterFire CLI
  //import 'screens/menu_screen.dart';
  import 'screens/login_screen.dart';
 

  void main() async {
    // Aseguramos que los bindings de Flutter estén listos
    WidgetsFlutterBinding.ensureInitialized();
    
    // Inicializamos Firebase antes de lanzar la App
    // Nota: Si aún no has ejecutado 'flutterfire configure', 
    // puedes usar Firebase.initializeApp() a secas para pruebas locales.
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    } catch (e) {
      debugPrint("Aviso: Firebase ya estaba inicializado o error de config: $e");
    }
    
    runApp(const KitchenAIApp());
  }

  class KitchenAIApp extends StatelessWidget {
    const KitchenAIApp({super.key});

    @override
    Widget build(BuildContext context) {
      // Definimos la paleta Neo-Kitchen de forma global
      final Color primaryDark = const Color(0xFF0F172A);
      final Color accentTech = const Color(0xFF06B6D4);

      return MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Kitchen AI',
        
        // Configuración de Tema Global para mantener el estilo futurista
        theme: ThemeData(
          useMaterial3: true,
          primaryColor: primaryDark,
          colorScheme: ColorScheme.fromSeed(
            seedColor: accentTech,
            primary: primaryDark,
            secondary: accentTech,
          ),
          // Fuente monospace para datos de telemetría e IA
          fontFamily: 'Roboto', 
        ),

        // Definimos el LOGIN SCREEN como la pantalla de inicio
        home: const LoginScreen(),
      );
    }
  }
  */


//version 12 de julio 2026
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart'; // ✨ IMPORTAR DOTENV
import 'firebase_options.dart'; // Este archivo lo genera FlutterFire CLI
import 'screens/login_screen.dart';

void main() async {
  // Aseguramos que los bindings de Flutter estén listos
  WidgetsFlutterBinding.ensureInitialized();

// ✨ MODO DE DEPURACIÓN: Validación forzada
  try {
    await dotenv.load(fileName: ".env");
    debugPrint("✅ .env cargado correctamente");
  } catch (e) {
    debugPrint("❌ ERROR CRÍTICO: No se pudo cargar el archivo .env: $e");
    // Esto nos dirá si es que no encuentra el archivo o tiene otro problema
  }



  
  // ✨ CARGAR VARIABLES DE ENTORNO ANTES DE INICIAR LA APP
  // Esto lee el archivo .env y carga tu API Key en la memoria segura
  await dotenv.load(fileName: ".env"); 

  // Inicializamos Firebase antes de lanzar la App
  // Nota: Si aún no has ejecutado 'flutterfire configure', 
  // puedes usar Firebase.initializeApp() a secas para pruebas locales.
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint("Aviso: Firebase ya estaba inicializado o error de config: $e");
  }
  
  runApp(const KitchenAIApp());
}

class KitchenAIApp extends StatelessWidget {
  const KitchenAIApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Definimos la paleta Neo-Kitchen de forma global
    final Color primaryDark = const Color(0xFF0F172A);
    final Color accentTech = const Color(0xFF06B6D4);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Kitchen AI',
      
      // Configuración de Tema Global para mantener el estilo futurista
      theme: ThemeData(
        useMaterial3: true,
        primaryColor: primaryDark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: accentTech,
          primary: primaryDark,
          secondary: accentTech,
        ),
        // Fuente monospace para datos de telemetría e IA
        fontFamily: 'Roboto', 
      ),

      // Definimos el LOGIN SCREEN como la pantalla de inicio
      home: const LoginScreen(),
    );
  }
}