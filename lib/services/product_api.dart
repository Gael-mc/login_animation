import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

//H2.1 Error propio para cuando Spring Boot está apagado o no responde.
//Así la pantalla muestra "Servidor no disponible" en lugar de
//"ClientException: Failed to fetch"
class ServerUnavailableException implements Exception {
  @override
  String toString() => 'Servidor no disponible';
}

//H2.2 Todas las peticiones a Spring Boot en un solo lugar (GET, POST, PUT, DELETE)
class ProductApi {
  // URL base de la API de Spring Boot (puerto 8090)
  // - Emulador Android: 10.0.2.2 apunta a la PC
  // - Web / iOS Simulator / escritorio: localhost
  static String get baseUrl {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8090';
    }
    return 'http://localhost:8090';
  }

  static const _timeout = Duration(seconds: 8);
  static const _jsonHeaders = {'Content-Type': 'application/json'};

  static Uri _uri(String path) => Uri.parse('$baseUrl$path');

  //Ejecuta la petición y convierte los errores de red en ServerUnavailableException
  static Future<http.Response> _send(Future<http.Response> request) async {
    try {
      return await request.timeout(_timeout);
    } on SocketException {
      throw ServerUnavailableException();
    } on http.ClientException {
      throw ServerUnavailableException();
    } on TimeoutException {
      throw ServerUnavailableException();
    }
  }

  //GET /products
  static Future<List<dynamic>> fetchProducts() async {
    final response = await _send(http.get(_uri('/products')));
    if (response.statusCode != 200) {
      throw Exception('Error al cargar productos (${response.statusCode})');
    }
    return jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
  }

  //POST /products
  static Future<void> createProduct(Map<String, dynamic> product) async {
    final response = await _send(http.post(
      _uri('/products'),
      headers: _jsonHeaders,
      body: jsonEncode(product),
    ));
    if (response.statusCode != 201 && response.statusCode != 200) {
      throw Exception('No se pudo crear el producto (${response.statusCode})');
    }
  }

  //PUT /products/{id}
  static Future<void> updateProduct(int id, Map<String, dynamic> product) async {
    final response = await _send(http.put(
      _uri('/products/$id'),
      headers: _jsonHeaders,
      body: jsonEncode(product),
    ));
    if (response.statusCode != 200) {
      throw Exception('No se pudo actualizar el producto (${response.statusCode})');
    }
  }

  //DELETE /products/{id}
  static Future<void> deleteProduct(int id) async {
    final response = await _send(http.delete(_uri('/products/$id')));
    if (response.statusCode != 200 && response.statusCode != 204) {
      throw Exception('No se pudo eliminar el producto (${response.statusCode})');
    }
  }
}

//Formato de precio: 9999.0 -> $9,999.00
String formatPrice(dynamic value) {
  final number = (value is num) ? value.toDouble() : double.tryParse('$value') ?? 0;
  final parts = number.toStringAsFixed(2).split('.');
  final digits = parts[0];
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return '\$${buffer.toString()}.${parts[1]}';
}
