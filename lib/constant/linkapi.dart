import 'package:invontaire_win/constant/app_config.dart';

class AppLink {
  // ===============================
  // Base server URL
  // ===============================
  // Default: https://inventaire.zakawatt.com/api. Per client: API_BASE_URL in
  // config/env.json (set it with .\set-client.ps1).
  static const String server = AppConfig.apiBaseUrl;

  // ===============================
  // Test Endpoint
  // ===============================
  static const String test = "$server/test";

  // ===============================
  // User Endpoints
  // ===============================
  static const String user = "$server/user"; // GET all users, POST register
  static const String login = "$server/user/login";
  static const String logout = "$server/user/logout";
  static const String admins = "$server/user/admins"; // admin names (login dropdown)

  // ===============================
  // Client settings (client_mode: qr | barcode)
  // ===============================
  static const String settings = "$server/settings"; // GET read, POST (admin) change

  // ===============================
  // Product Endpoints
  // ===============================
  static const String products = "$server/products"; // GET list or POST create
  static const String searchProducts = "$server/products/search"; // GET search products
  static const String importProducts = "$server/products/import"; // POST import Excel

  // ===============================
  // Lemplacement Endpoints
  // ===============================
  static const String lemplacements = "$server/lemplacements"; // GET all, POST create

  // ===============================
  // Pointage Endpoints
  // ===============================
  static const String pointages = "$server/pointages"; // GET all, POST create

  // ===============================
  // Gestqr Endpoints
  // ===============================
  static const String gestqr = "$server/gestqr"; // GET all, POST create

  // ===============================
  // Invontaire Endpoints
  // ===============================
  static const String invontaire = "$server/invontaies"; // GET all, POST create
}
