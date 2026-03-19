// screens/camera_screen.dart
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_object_detection/google_mlkit_object_detection.dart';

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  CameraController? _controller;
  ObjectDetector? _objectDetector;
  String detectedObject = "Scanning...";
  bool _isDetecting = false;
  List<DetectedObject> _objects = [];

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    await _initCamera();
    _initObjectDetector();
  }

  void _initObjectDetector() {
    _objectDetector = ObjectDetector(
      options: ObjectDetectorOptions(
        classifyObjects: true,
        multipleObjects: true, // Set to true to detect multiple objects
        mode: DetectionMode.stream,
      ),
    );
  }

  Future<void> _initCamera() async {
    try {
      // Check camera permissions first
      await _checkCameraPermissions();
      
      final cameras = await availableCameras();
      
      // Make sure we're using the back camera
      final backCamera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      
      _controller = CameraController(
        backCamera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21, // Important for ML Kit
      );
      
      await _controller!.initialize();
      
      if (mounted) {
        setState(() {});
        _startDetection();
      }
    } catch (e) {
      print("Camera initialization error: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Camera error: $e")),
        );
      }
    }
  }

  Future<void> _checkCameraPermissions() async {
    // You should implement proper permission handling
    // This is a simplified version
    final status = await CameraPermission.request();
    if (!status) {
      throw Exception("Camera permission denied");
    }
  }

  Future<void> _startDetection() async {
    if (_controller == null || !_controller!.value.isInitialized) return;

    _controller!.startImageStream((image) async {
      if (_isDetecting) return; // Skip if already processing
      _isDetecting = true;

      try {
        await _detectObjects(image);
      } catch (e) {
        print("Detection error: $e");
      } finally {
        _isDetecting = false;
      }
    });
  }

  Future<void> _detectObjects(CameraImage image) async {
    if (_objectDetector == null) return;

    try {
      // Convert CameraImage to InputImage correctly
      final inputImage = _convertCameraImageToInputImage(image);
      if (inputImage == null) return;

      final objects = await _objectDetector!.processImage(inputImage);

      if (mounted) {
        setState(() {
          _objects = objects;
          
          if (objects.isNotEmpty) {
            // Get the first object's first label
            final firstObject = objects.first;
            if (firstObject.labels.isNotEmpty) {
              final label = firstObject.labels.first;
              detectedObject = "${label.text} (${(label.confidence * 100).toStringAsFixed(1)}%)";
            } else {
              detectedObject = "Object detected (no label)";
            }
          } else {
            detectedObject = "No objects detected";
          }
        });
      }
    } catch (e) {
      print("Error processing image: $e");
    }
  }

  InputImage? _convertCameraImageToInputImage(CameraImage image) {
    // Get the correct bytes and format
    final WriteBuffer allBytes = WriteBuffer();
    for (final Plane plane in image.planes) {
      allBytes.putUint8List(plane.bytes);
    }
    final bytes = allBytes.done().buffer.asUint8List();

    // Calculate metadata
    final size = Size(image.width.toDouble(), image.height.toDouble());
    
    // Determine rotation based on camera orientation
    final rotation = _getImageRotation();
    
    // Determine image format
    InputImageFormat format;
    if (image.format.group == ImageFormatGroup.nv21) {
      format = InputImageFormat.nv21;
    } else if (image.format.group == ImageFormatGroup.yuv420) {
      format = InputImageFormat.yuv420;
    } else if (image.format.group == ImageFormatGroup.bgra8888) {
      format = InputImageFormat.bgra8888;
    } else {
      print("Unsupported image format: ${image.format.group}");
      return null;
    }

    return InputImage.fromBytes(
      bytes: bytes,
      metadata: InputImageMetadata(
        size: size,
        rotation: rotation,
        format: format,
        bytesPerRow: image.planes.first.bytesPerRow,
      ),
    );
  }

  InputImageRotation _getImageRotation() {
    // Get the device orientation and camera sensor orientation
    // This is a simplified version - you might need to calculate this properly
    return InputImageRotation.rotation0deg;
  }

  @override
  void dispose() {
    _stopDetection();
    _controller?.dispose();
    _objectDetector?.close();
    super.dispose(); // IMPORTANT: Call super.dispose()
  }

  void _stopDetection() {
    try {
      _controller?.stopImageStream();
    } catch (e) {
      print("Error stopping detection: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_controller == null || !_controller!.value.isInitialized) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text("Camera Object Detection"),
        backgroundColor: Colors.black87,
      ),
      body: Stack(
        children: [
          CameraPreview(_controller!),
          
          // Draw bounding boxes around detected objects
          if (_objects.isNotEmpty)
            ..._buildObjectBoxes(),
          
          // Detection status
          Positioned(
            top: 20,
            left: 20,
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                detectedObject,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          
          // Scanning indicator
          Positioned(
            top: 20,
            right: 20,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _isDetecting ? Colors.green : Colors.red,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.camera,
                color: Colors.white,
                size: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildObjectBoxes() {
    return _objects.map((object) {
      return Positioned(
        left: object.boundingBox.left,
        top: object.boundingBox.top,
        width: object.boundingBox.width,
        height: object.boundingBox.height,
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(
              color: Colors.green,
              width: 3,
            ),
            borderRadius: BorderRadius.circular(4),
          ),
          child: object.labels.isNotEmpty
              ? Container(
                  color: Colors.green.withOpacity(0.3),
                  alignment: Alignment.topLeft,
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Text(
                      object.labels.first.text,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        backgroundColor: Colors.green,
                      ),
                    ),
                  ),
                )
              : null,
        ),
      );
    }).toList();
  }
}

// Simple permission helper
class CameraPermission {
  static Future<bool> request() async {
    // You should use permission_handler package for proper permission handling
    // For now, we'll assume permission is granted
    // Add permission_handler to pubspec.yaml and implement properly
    return true;
  }
}