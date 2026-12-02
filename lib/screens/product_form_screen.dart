import 'package:flutter/material.dart';

import '../services/product_api.dart';

//H2.8 Formulario para crear (POST) o editar (PUT) un producto
class ProductFormScreen extends StatefulWidget {
  //Si viene un producto, la pantalla está en modo edición
  final Map<String, dynamic>? product;
  //Categorías disponibles: id -> nombre
  final Map<int, String> categories;

  const ProductFormScreen({super.key, this.product, required this.categories});

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _stockCtrl;
  late final TextEditingController _imageCtrl;
  int? _categoryId;
  bool _active = true;
  bool _saving = false;

  bool get _isEditing => widget.product != null;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _nameCtrl = TextEditingController(text: p?['name']?.toString() ?? '');
    _priceCtrl = TextEditingController(text: p?['price']?.toString() ?? '');
    _stockCtrl = TextEditingController(text: p?['stock']?.toString() ?? '');
    _imageCtrl = TextEditingController(text: p?['imageUrl']?.toString() ?? '');
    _categoryId = (p?['categoryId'] as num?)?.toInt();
    _active = p?['active'] as bool? ?? true;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    //Cuerpo JSON que espera Spring Boot (clase de dominio Product)
    final body = {
      'name': _nameCtrl.text.trim(),
      'categoryId': _categoryId,
      'price': double.parse(_priceCtrl.text.trim()),
      'stock': int.parse(_stockCtrl.text.trim()),
      'active': _active,
      'imageUrl': _imageCtrl.text.trim().isEmpty ? null : _imageCtrl.text.trim(),
    };

    try {
      if (_isEditing) {
        await ProductApi.updateProduct(widget.product!['productId'] as int, body);
      } else {
        await ProductApi.createProduct(body);
      }
      if (!mounted) return;
      Navigator.pop(context, true); // true = hubo cambios, recargar catálogo
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e'), backgroundColor: Colors.red),
      );
    }
  }

  InputDecoration _decoration(String label, IconData icon) => InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Editar producto' : 'Nuevo producto')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              //Vista previa de la imagen
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  height: 160,
                  child: Image.network(
                    _imageCtrl.text.trim(),
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stack) => Container(
                      color: Colors.blueGrey.shade50,
                      child: const Icon(Icons.image_not_supported, size: 48, color: Colors.blueGrey),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameCtrl,
                decoration: _decoration('Nombre', Icons.videogame_asset),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Escribe el nombre' : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _categoryId,
                decoration: _decoration('Categoría', Icons.category),
                items: widget.categories.entries
                    .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                    .toList(),
                onChanged: (v) => setState(() => _categoryId = v),
                validator: (v) => v == null ? 'Elige una categoría' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _priceCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: _decoration('Precio', Icons.attach_money),
                validator: (v) {
                  final n = double.tryParse(v?.trim() ?? '');
                  return (n == null || n <= 0) ? 'Precio mayor a 0' : null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _stockCtrl,
                keyboardType: TextInputType.number,
                decoration: _decoration('Stock', Icons.inventory_2),
                validator: (v) {
                  final n = int.tryParse(v?.trim() ?? '');
                  return (n == null || n < 0) ? 'Stock entero (0 o más)' : null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _imageCtrl,
                keyboardType: TextInputType.url,
                decoration: _decoration('URL de la imagen (Supabase)', Icons.image),
                onChanged: (_) => setState(() {}), // refresca la vista previa
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Producto activo'),
                value: _active,
                onChanged: (v) => setState(() => _active = v),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.save),
                label: Text(_isEditing ? 'Guardar cambios' : 'Crear producto'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _stockCtrl.dispose();
    _imageCtrl.dispose();
    super.dispose();
  }
}
