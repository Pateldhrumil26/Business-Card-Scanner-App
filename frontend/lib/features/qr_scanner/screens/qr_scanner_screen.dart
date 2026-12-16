import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show WriteBuffer, kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/features/qr_scanner/providers/qr_scanner_provider.dart';
import 'package:frontend/features/qr_scanner/services/barcode_scanner_service.dart';
import 'package:frontend/features/qr_scanner/screens/qr_details_screen.dart';

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final BarcodeScannerService _barcodeService = BarcodeScannerService();
  final ImagePicker _picker = ImagePicker();

  CameraController? _cameraController;
  List<CameraDescription> _cameras = [];
  int _cameraIndex = 0;
  bool _torchOn = false;
  bool _permissionDenied = false;
  bool _isInitializing = true;
  bool _isDetectingFrame = false;
  String? _lastProcessedValue;
  DateTime? _lastProcessedAt;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      _initCamera();
    } else {
      _isInitializing = false;
    }
  }

  Future<void> _initCamera() async {
    final status = await Permission.camera.request();
    if (!status.isGranted) {
      if (mounted) {
        setState(() {
          _permissionDenied = true;
          _isInitializing = false;
        });
      }
      return;
    }

    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        if (mounted) setState(() => _isInitializing = false);
        return;
      }
      await _startCamera(_cameras[_cameraIndex]);
    } catch (_) {
      if (mounted) setState(() => _isInitializing = false);
    }
  }

  Future<void> _startCamera(CameraDescription camera) async {
    await _cameraController?.dispose();
    final controller = CameraController(
      camera,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: Platform.isAndroid
          ? ImageFormatGroup.nv21
          : ImageFormatGroup.bgra8888,
    );
    _cameraController = controller;
    await controller.initialize();
    if (!mounted) return;
    setState(() => _isInitializing = false);

    await controller.startImageStream((CameraImage image) {
      if (_isDetectingFrame || !mounted) return;
      _processCameraFrame(image, camera);
    });
  }

  Future<void> _processCameraFrame(
    CameraImage image,
    CameraDescription camera,
  ) async {
    _isDetectingFrame = true;
    try {
      final rotation = InputImageRotationValue.fromRawValue(camera.sensorOrientation) ??
          InputImageRotation.rotation0deg;
      final format = InputImageFormatValue.fromRawValue(image.format.raw);
      if (format == null || image.planes.isEmpty) return;

      final allBytes = WriteBuffer();
      for (final plane in image.planes) {
        allBytes.putUint8List(plane.bytes);
      }
      final bytes = allBytes.done().buffer.asUint8List();
      final inputImage = InputImage.fromBytes(
        bytes: bytes,
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: format,
          bytesPerRow: image.planes.first.bytesPerRow,
        ),
      );

      final results = await _barcodeService.scanInputImage(inputImage);
      if (results.isEmpty || !mounted) return;

      // Debounce identical scans within 3 seconds
      final first = results.first;
      final now = DateTime.now();
      if (_lastProcessedValue == first.rawValue &&
          _lastProcessedAt != null &&
          now.difference(_lastProcessedAt!).inSeconds < 3) {
        return;
      }
      _lastProcessedValue = first.rawValue;
      _lastProcessedAt = now;

      await _cameraController?.stopImageStream();
      await _handleDetectedResults(results);
    } catch (_) {
      // Ignore frame-level decode errors
    } finally {
      _isDetectingFrame = false;
    }
  }

  Future<void> _handleDetectedResults(List<DetectedBarcodeResult> results) async {
    if (!mounted || results.isEmpty) return;

    DetectedBarcodeResult chosen = results.first;
    if (results.length > 1) {
      final picked = await showModalBottomSheet<DetectedBarcodeResult>(
        context: context,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Multiple Codes Detected — Choose One',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              ...results.map(
                (r) => ListTile(
                  leading: const Icon(Icons.qr_code_2_rounded),
                  title: Text(
                    r.rawValue,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(r.format),
                  onTap: () => Navigator.of(ctx).pop(r),
                ),
              ),
            ],
          ),
        ),
      );
      if (picked == null) {
        await _resumeStreamIfNeeded();
        return;
      }
      chosen = picked;
    }

    if (!mounted) return;
    final provider = Provider.of<QrScannerProvider>(context, listen: false);
    final extraction = await provider.processScannedCode(
      rawValue: chosen.rawValue,
      barcodeFormat: chosen.format,
    );

    if (!mounted) return;
    if (extraction != null) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => QrDetailsScreen(
            rawValue: chosen.rawValue,
            barcodeFormat: chosen.format,
            extraction: extraction,
          ),
        ),
      );
    } else {
      Helpers.showSnackBar(
        context,
        provider.errorMessage ?? 'Could not process scanned code.',
        isError: true,
      );
    }
    await _resumeStreamIfNeeded();
  }

  Future<void> _resumeStreamIfNeeded() async {
    if (!kIsWeb &&
        _cameraController != null &&
        _cameraController!.value.isInitialized &&
        !_cameraController!.value.isStreamingImages) {
      await _cameraController!.startImageStream((image) {
        if (_isDetectingFrame || !mounted) return;
        _processCameraFrame(image, _cameras[_cameraIndex]);
      });
    }
  }

  Future<void> _scanFromGallery() async {
    if (kIsWeb) {
      Helpers.showSnackBar(
        context,
        'ML Kit image scanning is available on Android/iOS. Use Paste/Manual entry below on Web.',
        isError: true,
      );
      return;
    }
    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery);
      if (picked == null) return;
      final results = await _barcodeService.scanImagePath(picked.path);
      if (results.isEmpty) {
        if (mounted) {
          Helpers.showSnackBar(
            context,
            'No QR code or barcode found in selected image.',
            isError: true,
          );
        }
        return;
      }
      await _handleDetectedResults(results);
    } catch (e) {
      if (mounted) {
        Helpers.showSnackBar(context, 'Gallery scan failed: $e', isError: true);
      }
    }
  }

  Future<void> _toggleTorch() async {
    if (_cameraController == null) return;
    final nextTorch = !_torchOn;
    try {
      await _cameraController!.setFlashMode(
        nextTorch ? FlashMode.torch : FlashMode.off,
      );
      _torchOn = nextTorch;
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) {
        Helpers.showSnackBar(
          context,
          'Flashlight is not available on this camera.',
          isWarning: true,
        );
      }
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2) return;
    _cameraIndex = (_cameraIndex + 1) % _cameras.length;
    await _startCamera(_cameras[_cameraIndex]);
  }

  Future<void> _openManualPasteDialog() async {
    final controller = TextEditingController();
    final raw = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Paste QR / Barcode Content'),
        content: TextField(
          controller: controller,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'Paste URL, vCard, Wi-Fi, UPI, or text...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Extract'),
          ),
        ],
      ),
    );
    if (raw != null && raw.isNotEmpty) {
      await _handleDetectedResults([
        DetectedBarcodeResult(rawValue: raw, format: 'QR_CODE'),
      ]);
    }
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    _barcodeService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isProcessing = context.watch<QrScannerProvider>().isProcessing;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        title: const Text('Scan QR / Barcode'),
        actions: [
          if (!kIsWeb && _cameraController != null) ...[
            IconButton(
              icon: Icon(_torchOn ? Icons.flash_on : Icons.flash_off),
              onPressed: _toggleTorch,
            ),
            if (_cameras.length > 1)
              IconButton(
                icon: const Icon(Icons.cameraswitch_outlined),
                onPressed: _switchCamera,
              ),
          ],
          IconButton(
            icon: const Icon(Icons.photo_library_outlined),
            onPressed: _scanFromGallery,
          ),
        ],
      ),
      body: Stack(
        children: [
          if (kIsWeb)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.qr_code_scanner, color: Colors.white70, size: 64),
                    const SizedBox(height: 16),
                    const Text(
                      'Live ML Kit camera scanning runs on Android & iOS.\nOn Web, you can paste QR/barcode content to parse & extract.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: _openManualPasteDialog,
                      icon: const Icon(Icons.paste_rounded),
                      label: const Text('Paste QR Content'),
                    ),
                  ],
                ),
              ),
            )
          else if (_permissionDenied)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.no_photography_outlined, color: Colors.white70, size: 56),
                    const SizedBox(height: 12),
                    const Text(
                      'Camera permission is required to scan QR & barcodes.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: openAppSettings,
                      child: const Text('Open App Settings'),
                    ),
                  ],
                ),
              ),
            )
          else if (_isInitializing || _cameraController == null || !_cameraController!.value.isInitialized)
            const Center(child: CircularProgressIndicator(color: Colors.white))
          else
            SizedBox.expand(child: CameraPreview(_cameraController!)),

          if (!kIsWeb && !_permissionDenied && !_isInitializing)
            Center(
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.brandBlue, width: 2.5),
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),

          if (isProcessing)
            Container(
              color: Colors.black54,
              child: const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }
}
