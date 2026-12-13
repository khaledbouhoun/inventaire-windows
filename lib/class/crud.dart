import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:invontaire_win/class/admin_session.dart';
import 'package:invontaire_win/constant/app_config.dart';

class Crud {
  // Injected at build time: flutter run --dart-define-from-file=config/env.json
  // config/env.json is gitignored; see config/env.example.json.
  static const String _apiKey = AppConfig.apiKey;

  // Cache for internet connectivity check
  bool? _lastInternetCheckResult;
  DateTime? _lastInternetCheckTime;
  static const Duration _internetCheckCacheDuration = Duration(seconds: 10);

  /// Shared key (client filter) + the administrator's personal token.
  static Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    'X-API-KEY': _apiKey,
    if (AdminSession.isLoggedIn) 'Authorization': 'Bearer ${AdminSession.token}',
    // Same token again: some hosts strip "Authorization" before PHP.
    if (AdminSession.isLoggedIn) 'X-Authorization': 'Bearer ${AdminSession.token}',
  };

  static Response _answer(int status, dynamic body) {
    if (AdminSession.isSessionRejected(status, body)) AdminSession.onExpired?.call();
    return Response(statusCode: status, body: body);
  }

  // Request timeout configuration
  static const Duration _requestTimeout = Duration(seconds: 30);

  /// POST request with timeout
  Future<Response> post(String linkurl, Map<String, dynamic> data) async {
    if (await checkInternet()) {
      try {
        var response = await http
            .post(
              Uri.parse(linkurl),
              headers: _headers,
              body: jsonEncode(data),
            )
            .timeout(_requestTimeout);

        print("POST Request URL: $linkurl");
        print("Status Code: ${response.statusCode}");

        return _answer(response.statusCode, jsonDecode(response.body));
      } on TimeoutException {
        print("Request timeout for: $linkurl");
        throw Exception('Request timeout');
      } catch (e) {
        print("Error in POST request: $e");
        throw Exception('Server exception: $e');
      }
    } else {
      print("No internet connection");
      throw Exception('No internet connection');
    }
  }

  /// Identical GETs already in flight (e.g. two pages loading /invontaies at
  /// startup) share one network request.
  final Map<String, Future<Response>> _inFlightGets = {};

  /// GET request with timeout
  Future<Response> get(String linkurl) {
    final pending = _inFlightGets[linkurl];
    if (pending != null) return pending;
    // Block body on purpose: Map.remove returns the removed Future (this very
    // one), and whenComplete waits on a returned Future -> self-deadlock.
    final future = _get(linkurl).whenComplete(() {
      _inFlightGets.remove(linkurl);
    });
    _inFlightGets[linkurl] = future;
    return future;
  }

  Future<Response> _get(String linkurl) async {
    if (await checkInternet()) {
      try {
        var response = await http
            .get(
              Uri.parse(linkurl),
              headers: _headers,
            )
            .timeout(_requestTimeout);

        print("GET Request URL: $linkurl");
        print("Status Code: ${response.statusCode}");

        return _answer(response.statusCode, jsonDecode(response.body));
      } on TimeoutException {
        print("Request timeout for: $linkurl");
        throw Exception('Request timeout');
      } catch (e) {
        print("Error in GET request: $e");
        throw Exception('Server exception: $e');
      }
    } else {
      print("No internet connection");
      throw Exception('No internet connection');
    }
  }

  // /// PUT request with timeout
  // Future<Response> put(String linkurl, Map<String, dynamic> data) async {
  //   if (await checkInternet()) {
  //     try {
  //       var response = await http
  //           .put(
  //             Uri.parse(linkurl),
  //             headers: {
  //               'Content-Type': 'application/json',
  //               'Accept': 'application/json',
  //             },
  //             body: jsonEncode(data),
  //           )
  //           .timeout(_requestTimeout);

  //       print("PUT Request URL: $linkurl");
  //       print("Status Code: ${response.statusCode}");
  //       print("Response Body: ${response.body}");

  //       return Response(
  //         statusCode: response.statusCode,
  //         body: jsonDecode(response.body),
  //       );
  //     } on TimeoutException {
  //       print("Request timeout for: $linkurl");
  //       throw Exception('Request timeout');
  //     } catch (e) {
  //       print("Error in PUT request: $e");
  //       throw Exception('Server exception: $e');
  //     }
  //   } else {
  //     print("No internet connection");
  //     throw Exception('No internet connection');
  //   }
  // }

  /// DELETE request with timeout
  Future<Response> delete(String linkurl) async {
    if (await checkInternet()) {
      try {
        var response = await http
            .delete(
              Uri.parse(linkurl),
              headers: _headers,
            )
            .timeout(_requestTimeout);

        print("DELETE Request URL: $linkurl");
        print("Status Code: ${response.statusCode}");

        return _answer(response.statusCode, jsonDecode(response.body));
      } on TimeoutException {
        print("Request timeout for: $linkurl");
        throw Exception('Request timeout');
      } catch (e) {
        print("Error in DELETE request: $e");
        throw Exception('Server exception: $e');
      }
    } else {
      print("No internet connection");
      throw Exception('No internet connection');
    }
  }

  /// IMPORT request (multipart file upload) with timeout
  Future<Response> import(String linkurl, File file, {Map<String, String> fields = const {}}) async {
    if (await checkInternet()) {
      var uri = Uri.parse(linkurl);
      var request = http.MultipartRequest('POST', uri);
      request.headers['X-API-KEY'] = _apiKey;
      request.headers['Accept'] = 'application/json';
      if (AdminSession.isLoggedIn) {
        request.headers['Authorization'] = 'Bearer ${AdminSession.token}';
        request.headers['X-Authorization'] = 'Bearer ${AdminSession.token}';
      }

      // Extra form fields (e.g. CSV column mapping)
      request.fields.addAll(fields);

      // Attach the file
      request.files.add(
        await http.MultipartFile.fromPath(
          'file',
          file.path,
          filename: file.path.split(RegExp(r'[/\\]')).last,
          // Without this the part is sent as application/octet-stream.
          contentType: file.path.toLowerCase().endsWith('.csv') ? MediaType('text', 'csv') : null,
        ),
      );

      try {
        var streamedResponse = await request.send().timeout(_requestTimeout);
        var response = await http.Response.fromStream(streamedResponse);

        print("IMPORT Request URL: $linkurl");
        print("Status Code: ${response.statusCode}");

        return _answer(response.statusCode, jsonDecode(response.body));
      } on TimeoutException {
        print("Request timeout for: $linkurl");
        throw Exception('Request timeout');
      } catch (e) {
        print("Error in IMPORT request: $e");
        throw Exception('Failed to import products: $e');
      }
    } else {
      print("No internet connection");
      throw Exception('No internet connection');
    }
  }

  /// Check internet connectivity with caching to reduce overhead
  Future<bool> checkInternet() async {
    // Return cached result if still valid
    if (_lastInternetCheckResult != null &&
        _lastInternetCheckTime != null &&
        DateTime.now().difference(_lastInternetCheckTime!) < _internetCheckCacheDuration) {
      return _lastInternetCheckResult!;
    }

    try {
      // Use a faster, more reliable check with timeout
      var result = await InternetAddress.lookup("google.com").timeout(const Duration(seconds: 3));

      _lastInternetCheckResult = result.isNotEmpty && result[0].rawAddress.isNotEmpty;
      _lastInternetCheckTime = DateTime.now();

      return _lastInternetCheckResult!;
    } on SocketException catch (_) {
      print("No internet connection");
      _lastInternetCheckResult = false;
      _lastInternetCheckTime = DateTime.now();
      return false;
    } on TimeoutException catch (_) {
      print("Internet check timeout");
      _lastInternetCheckResult = false;
      _lastInternetCheckTime = DateTime.now();
      return false;
    }
  }

  /// Clear the internet check cache (useful for manual refresh)
  void clearInternetCheckCache() {
    _lastInternetCheckResult = null;
    _lastInternetCheckTime = null;
  }
}
