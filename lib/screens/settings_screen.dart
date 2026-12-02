import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/services.dart';

import '../services/product_api.dart';
import 'login_screen.dart';

//H2.11 Pantalla de Configuración que aloja el gafete de perfil
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  //Fecha legible: 01/12/2026 21:40
  String _formatDate(DateTime? date) {
    if (date == null) return 'Sin dato';
    final d = date.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
  }

  Future<void> _logout(BuildContext context) async {
    await FirebaseAuth.instance.signOut();
    //Si entró con Google, también cerrar esa sesión
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
    if (!context.mounted) return;
    //Regresar al Login quitando todas las pantallas anteriores
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    //Usuario autenticado actualmente en Firebase
    final user = FirebaseAuth.instance.currentUser;
    final providers = user?.providerData.map((p) => p.providerId).join(', ') ?? '';

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FB),
      appBar: AppBar(title: const Text('Configuración')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          //Gafete de perfil
          Card(
            elevation: 4,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(colors: [Color(0xFF1565C0), Color(0xFF6A1B9A)]),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'GAFETE · TIENDA DE VIDEOJUEGOS',
                        style: TextStyle(color: Colors.white70, letterSpacing: 1.5, fontSize: 12),
                      ),
                      const SizedBox(height: 12),
                      //Foto de Google o avatar con la inicial del correo
                      CircleAvatar(
                        radius: 42,
                        backgroundColor: Colors.white,
                        backgroundImage: user?.photoURL != null ? NetworkImage(user!.photoURL!) : null,
                        child: user?.photoURL == null
                            ? Text(
                                (user?.email ?? '?').substring(0, 1).toUpperCase(),
                                style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold, color: Color(0xFF1565C0)),
                              )
                            : null,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        user?.displayName ?? 'Usuario',
                        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.email),
                  title: const Text('Correo'),
                  subtitle: Text(user?.email ?? 'Sin correo'),
                ),
                ListTile(
                  leading: const Icon(Icons.fingerprint),
                  title: const Text('UID'),
                  subtitle: Text(user?.uid ?? '-', style: const TextStyle(fontSize: 12)),
                  trailing: IconButton(
                    tooltip: 'Copiar UID',
                    icon: const Icon(Icons.copy),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: user?.uid ?? ''));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('UID copiado')),
                      );
                    },
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.calendar_month),
                  title: const Text('Cuenta creada'),
                  subtitle: Text(_formatDate(user?.metadata.creationTime)),
                ),
                ListTile(
                  leading: const Icon(Icons.login),
                  title: const Text('Último acceso'),
                  subtitle: Text(_formatDate(user?.metadata.lastSignInTime)),
                ),
                ListTile(
                  leading: const Icon(Icons.verified_user),
                  title: const Text('Proveedor de acceso'),
                  subtitle: Text(providers.isEmpty ? '-' : providers),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  child: FilledButton.icon(
                    onPressed: () => _logout(context),
                    icon: const Icon(Icons.logout),
                    label: const Text('Cerrar sesión'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.red,
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          //Preferencias / información de la app
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.dns),
                  title: const Text('Servidor de la tienda'),
                  subtitle: Text(ProductApi.baseUrl),
                ),
                const ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text('Versión de la app'),
                  subtitle: Text('0.1.0 · Proyecto Integrador'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
