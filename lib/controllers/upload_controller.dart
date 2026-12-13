import 'dart:convert';
import 'dart:io';
import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:invontaire_win/class/crud.dart';
import 'package:invontaire_win/constant/linkapi.dart';
import 'package:invontaire_win/model/productimport.dart';
import 'package:invontaire_win/functions/app_snackbar.dart';
import 'package:invontaire_win/controllers/settings_controller.dart';

class UploadController extends GetxController {
  // Observable state variables
  final Crud crud = Get.find<Crud>();

  final Rx<String?> selectedFilePath = Rx<String?>(null);
  final RxString selectedFileName = ''.obs;
  final RxBool isLoading = RxBool(false);
  final RxString statusMessage = ''.obs;
  final RxList<Reason> reasons = <Reason>[].obs;
  final RxList<Reason> filteredReasons = <Reason>[].obs;

  // --- CSV column mapping -------------------------------------------------
  /// Headers read from the first line of the selected CSV.
  final RxList<String> csvHeaders = <String>[].obs;

  /// First data rows, for the preview table.
  final RxList<List<String>> csvPreview = <List<String>>[].obs;

  /// Header chosen for each target field. Pre-filled from settings.
  final RxString codeColumn = ''.obs;
  final RxString designationColumn = ''.obs;
  final RxString qteColumn = ''.obs;
  final RxString barcodeColumn = ''.obs;

  /// Server warnings of the last import (e.g. barcode column not found).
  final RxList<String> warnings = <String>[].obs;

  SettingsController get _settings => Get.find<SettingsController>();

  /// Reads the CSV header + a few rows and pre-selects the mapping.
  Future<void> _readCsvHeaders(String path) async {
    csvHeaders.clear();
    csvPreview.clear();
    if (!path.toLowerCase().endsWith('.csv')) return;
    try {
      // Read only the beginning of the file so large CSVs don't load into memory.
      final bytes = await File(path).openRead(0, 64 * 1024).expand((c) => c).toList();
      // Drop the last partial line so a cut multi-byte char can't break decoding.
      final lastNl = bytes.lastIndexOf(10);
      final chunk = lastNl > 0 ? bytes.sublist(0, lastNl) : bytes;
      // Excel's plain "CSV" is Windows-1252, not UTF-8: try UTF-8 first, then
      // fall back to Latin-1 so headers like "Désignation" keep their accents
      // (the server converts the file the same way).
      String text;
      try {
        text = utf8.decode(chunk);
      } on FormatException {
        text = latin1.decode(chunk);
      }
      if (text.startsWith('\uFEFF')) text = text.substring(1);
      final lines = const LineSplitter().convert(text).where((l) => l.trim().isNotEmpty).take(6).toList();
      if (lines.isEmpty) return;
      // Detect ; vs , vs tab from the header line.
      final head = lines.first;
      final delimiter = [';', '\t', ','].reduce(
        (a, b) => head.split(a).length >= head.split(b).length ? a : b,
      );
      final rows = CsvToListConverter(fieldDelimiter: delimiter, shouldParseNumbers: false, eol: '\n')
          .convert(lines.join('\n'));
      if (rows.isEmpty) return;
      csvHeaders.assignAll(rows.first.map((e) => e.toString().trim()));
      csvPreview.assignAll(rows.skip(1).map((r) => r.map((e) => e.toString()).toList()));
    } catch (e) {
      debugPrint('CSV header read error: $e');
    }
    applyDefaultMapping();
  }

  String _match(String wanted) {
    final w = wanted.trim().toLowerCase();
    return csvHeaders.firstWhere((h) => h.toLowerCase() == w, orElse: () => '');
  }

  /// Pre-select each field from the saved settings (case-insensitive).
  void applyDefaultMapping() {
    codeColumn.value = _match(_settings.codeColumn.value);
    designationColumn.value = _match(_settings.designationColumn.value);
    qteColumn.value = _match(_settings.qteColumn.value);
    barcodeColumn.value = _settings.barcodeColumn.value.isEmpty ? '' : _match(_settings.barcodeColumn.value);
  }

  bool get mappingComplete =>
      csvHeaders.isEmpty || (codeColumn.value.isNotEmpty && designationColumn.value.isNotEmpty);

  /// Saves the current mapping as the default in Paramètres.
  void saveMappingAsDefault() {
    _settings.setImportColumns(
      code: codeColumn.value.isEmpty ? null : codeColumn.value,
      designation: designationColumn.value.isEmpty ? null : designationColumn.value,
      qte: qteColumn.value.isEmpty ? null : qteColumn.value,
      barcode: barcodeColumn.value,
    );
    showAppSnackbar('Paramètres', 'Correspondance des colonnes enregistrée');
  }

  /// Select an Excel or CSV file using file picker
  Future<void> selectFile() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'csv'],
        dialogTitle: 'Select Excel or CSV file',
      );

      if (result != null && result.files.single.path != null) {
        selectedFilePath.value = result.files.single.path;
        selectedFileName.value = result.files.single.name;
        statusMessage.value = 'File selected: ${result.files.single.name}';
        // Clear previous results
        reasons.clear();
        await _readCsvHeaders(result.files.single.path!);
      }
    } catch (e) {
      _showError('Error selecting file: $e');
    }
  }

  void filterReasons(String status) {
    if (status == 'all') {
      filteredReasons.value = reasons;
    } else {
      filteredReasons.value = reasons.where((e) => e.status == status).toList();
    }
  }

  /// Handle dropped file from drag and drop
  void handleDroppedFile(String filePath) {
    final fileName = filePath.split(RegExp(r'[/\\]')).last;
    final extension = fileName.split('.').last.toLowerCase();

    if (extension == 'csv') {
      selectedFilePath.value = filePath;
      selectedFileName.value = fileName;
      statusMessage.value = 'File dropped: $fileName';

      reasons.clear();
      _readCsvHeaders(filePath);
    } else {
      _showError('Invalid file type. Please select .xlsx or .csv files only.');
    }
  }

  /// Show error message
  void _showError(String message) {
    statusMessage.value = message;
    if (Get.isDialogOpen != true) {
      showAppSnackbar(
        'Error',
        message,
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 4),
      );
    }
  }

  /// Clear all data and reset state
  void clearAll() {
    selectedFilePath.value = null;
    selectedFileName.value = '';
    reasons.clear();
    filteredReasons.clear();
    statusMessage.value = '';
    csvHeaders.clear();
    csvPreview.clear();
    codeColumn.value = '';
    designationColumn.value = '';
    qteColumn.value = '';
    barcodeColumn.value = '';
    warnings.clear();
  }

  /// Import a single product to the API
  /// Returns an ImportResult with success status and message
  Future<void> import() async {
    try {
      reasons.clear();
      warnings.clear();
      statusMessage.value = 'Importing product...';
      isLoading.value = true;
      // Ensure we have a selected file before attempting import
      final path = selectedFilePath.value;
      if (path == null) {
        _showError('No file selected for import');
        return;
      }

      // Column mapping: chosen on the Upload page, else the saved settings.
      String pick(String chosen, String fallback) =>
          (chosen.isNotEmpty ? chosen : fallback).trim().toLowerCase();
      final fields = <String, String>{
        'code_column': pick(codeColumn.value, _settings.codeColumn.value),
        'designation_column': pick(designationColumn.value, _settings.designationColumn.value),
        'qte_column': pick(qteColumn.value, _settings.qteColumn.value),
      };
      // Barcode column: only when one is chosen (empty = none, never guessed).
      final barcode = csvHeaders.isEmpty ? _settings.barcodeColumn.value : barcodeColumn.value;
      if (barcode.trim().isNotEmpty) fields['barcode_column'] = barcode.trim().toLowerCase();

      var response = await crud.import(AppLink.importProducts, File(path), fields: fields);

      final statusCode = response.statusCode;
      if (statusCode == null) {
        _showError('Import failed: No response status code');
        return;
      }

      // Handle redirects (3xx status codes)
      if (statusCode >= 300 && statusCode < 400) {
        _showError(
          'Import request was redirected (HTTP $statusCode). Check your API endpoint.',
        );
        statusMessage.value = 'Import failed: Server redirected the request';
        return;
      }

      if (statusCode == 201) {
        // Check if response body is actually JSON before parsing
        if (response.body is Map && response.body.containsKey('data')) {
          reasons.value = (response.body['data'] as List<dynamic>)
              .map((json) => Reason.fromJson(json))
              .toList();
          filterReasons('all');
          final w = response.body['warnings'];
          if (w is List) warnings.assignAll(w.map((e) => e.toString()));
          statusMessage.value = 'Import successful';
        } else {
          _showError('Import returned invalid response format');
        }
        print("Import successful");
      } else if (statusCode >= 400) {
        _showError('Import failed: HTTP $statusCode');
        statusMessage.value = 'Import failed with status $statusCode';
        print("Import failed with status: $statusCode");
      } else {
        _showError('Import returned unexpected status: $statusCode');
      }
    } catch (e) {
      print("Error: $e");
      final errorMessage = 'Import error: $e';
      statusMessage.value = errorMessage;
      _showError(errorMessage);
    } finally {
      isLoading.value = false;
    }
  }
}
