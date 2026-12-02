import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../services/product_api.dart';
import 'login_screen.dart';
import 'product_form_screen.dart';
import 'settings_screen.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  // Se guarda el Future para no repetir la petición en cada rebuild
  late Future<List<dynamic>> _productsFuture;

  //H2.6 Estado del buscador y del filtro por categoría
  final _searchCtrl = TextEditingController();
  String _query = '';
  String? _selectedCategory; // null = Todas

  //Aplica el texto del buscador y el chip seleccionado
  List<dynamic> _applyFilters(List<dynamic> products) {
    return products.where((p) {
      final name = p['name'].toString().toLowerCase();
      final category = p['category']?['category'];
      final matchesName = name.contains(_query.toLowerCase());
      final matchesCategory =
          _selectedCategory == null || category == _selectedCategory;
      return matchesName && matchesCategory;
    }).toList();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _productsFuture = ProductApi.fetchProducts();
  }

  //Volver a pedir los productos (botón Reintentar y después de cambios)
  void _reload() {
    setState(() {
      _productsFuture = ProductApi.fetchProducts();
    });
  }

  //Categorías conocidas (id -> nombre), se llenan con la última respuesta de la API
  Map<int, String> _categories = {};

  //H2.9 Abrir el formulario para crear (sin producto) o editar (con producto)
  Future<void> _openForm([Map<String, dynamic>? product]) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ProductFormScreen(product: product, categories: _categories),
      ),
    );
    if (changed == true) {
      _reload();
      _showMessage(product == null ? 'Producto creado' : 'Producto actualizado');
    }
  }

  //H2.10 Eliminar con confirmación (DELETE /products/{id})
  Future<void> _confirmDelete(Map<String, dynamic> product) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar producto'),
        content: Text('¿Eliminar "${product['name']}"? Esta acción no se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ProductApi.deleteProduct(product['productId'] as int);
      _reload();
      _showMessage('Producto eliminado');
    } catch (e) {
      _showMessage('$e', error: true);
    }
  }

  void _showMessage(String text, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), backgroundColor: error ? Colors.red : Colors.green),
    );
  }

  // Cerrar sesión en Firebase y regresar al Login
  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    //Si entró con Google, también cerrar esa sesión
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FB),
      appBar: AppBar(
        title: const Text('Tienda de Videojuegos'),
        actions: [
          //H2.12 Acceso a Configuración (gafete de perfil)
          IconButton(
            tooltip: 'Configuración',
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Cerrar sesión',
            icon: const Icon(Icons.logout),
            onPressed: _logout,
          ),
        ],
      ),
      //Botón para dar de alta un producto nuevo (POST)
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Agregar'),
      ),
      body: FutureBuilder<List<dynamic>>(
        future: _productsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          //H2.3 Error de red amigable con botón "Reintentar"
          if (snapshot.hasError) {
            return ServerUnavailableView(
              isServerDown: snapshot.error is ServerUnavailableException,
              onRetry: _reload,
            );
          }
          final products = snapshot.data ?? [];
          if (products.isEmpty) {
            return const Center(child: Text('No hay productos'));
          }
          //Categorías sin repetir para los chips
          final categories = products
              .map((p) => p['category']?['category'])
              .whereType<String>()
              .toSet()
              .toList()
            ..sort();
          final visible = _applyFilters(products);
          //Guardar las categorías para el formulario de productos
          _categories = {
            for (final p in products)
              if (p['categoryId'] != null && p['category']?['category'] != null)
                (p['categoryId'] as num).toInt(): p['category']['category'] as String,
          };

          return Column(
            children: [
              //H2.6 Barra de búsqueda por nombre
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (value) => setState(() => _query = value.trim()),
                  decoration: InputDecoration(
                    hintText: 'Buscar videojuegos, consolas...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                          ),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(30),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              //H2.7 Chips para filtrar por categoría
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (final cat in [null, ...categories])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(cat ?? 'Todas'),
                          selected: _selectedCategory == cat,
                          onSelected: (_) =>
                              setState(() => _selectedCategory = cat),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: visible.isEmpty
                    ? const Center(child: Text('No hay productos que coincidan'))
                    //H2.4 Catálogo en cuadrícula de tarjetas
                    : RefreshIndicator(
                        onRefresh: () async => _reload(),
                        child: GridView.builder(
                          padding: const EdgeInsets.all(12),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            childAspectRatio: 0.62,
                          ),
                          itemCount: visible.length,
                          itemBuilder: (context, index) => ProductCard(
                            product: visible[index],
                            onEdit: () => _openForm(visible[index]),
                            onDelete: () => _confirmDelete(visible[index]),
                          ),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

//H2.5 Tarjeta moderna: imagen (imageUrl), nombre, categoría, precio e indicador de stock
class ProductCard extends StatelessWidget {
  final Map<String, dynamic> product;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const ProductCard({super.key, required this.product, this.onEdit, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final category = product['category']?['category'] ?? 'Sin categoría';
    final stock = (product['stock'] as num?)?.toInt() ?? 0;
    final imageUrl = (product['imageUrl'] ?? '').toString();

    return Card(
      elevation: 3,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onEdit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  //Imagen desde Supabase Storage con errorBuilder
                  Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    loadingBuilder: (context, child, progress) => progress == null
                        ? child
                        : const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                    errorBuilder: (context, error, stack) => Container(
                      color: Colors.blueGrey.shade50,
                      child: const Icon(Icons.image_not_supported, size: 40, color: Colors.blueGrey),
                    ),
                  ),
                  Positioned(top: 8, left: 8, child: StockBadge(stock: stock)),
                  if (onEdit != null || onDelete != null)
                    Positioned(
                      top: 0,
                      right: 0,
                      child: PopupMenuButton<String>(
                        icon: const CircleAvatar(
                          radius: 14,
                          backgroundColor: Colors.white70,
                          child: Icon(Icons.more_vert, size: 18, color: Colors.black87),
                        ),
                        onSelected: (value) =>
                            value == 'edit' ? onEdit?.call() : onDelete?.call(),
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('Editar')),
                          PopupMenuItem(value: 'delete', child: Text('Eliminar')),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product['name'].toString(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 2),
                  Text(category, style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                  const SizedBox(height: 6),
                  Text(
                    formatPrice(product['price']),
                    style: const TextStyle(
                      color: Color(0xFF1565C0),
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

//Indicador de stock: rojo sin stock, naranja "Poco stock" (< 50), verde disponible
class StockBadge extends StatelessWidget {
  final int stock;
  const StockBadge({super.key, required this.stock});

  @override
  Widget build(BuildContext context) {
    final (label, color) = stock == 0
        ? ('Sin stock', Colors.red)
        : stock < 50
            ? ('Poco stock: $stock', Colors.orange)
            : ('Stock: $stock', Colors.green);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
      child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
    );
  }
}

//Vista que se muestra si Spring Boot está apagado
class ServerUnavailableView extends StatelessWidget {
  final bool isServerDown;
  final VoidCallback onRetry;
  const ServerUnavailableView({super.key, required this.isServerDown, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off, size: 72, color: Colors.blueGrey.shade300),
            const SizedBox(height: 16),
            Text(
              isServerDown ? 'Servidor no disponible' : 'No se pudieron cargar los productos',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'No pudimos conectar con la tienda. Revisa que el servidor esté encendido e inténtalo de nuevo.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}
