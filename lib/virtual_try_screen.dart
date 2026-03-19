import 'package:flutter/material.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

class VirtualTryScreen extends StatelessWidget {
  const VirtualTryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Virtual Try")),
      body: Column(
        children: [
          const SizedBox(height: 20),
          const Text("Try Glasses in 3D"),
          Expanded(
            child: ModelViewer(
              src: 'https://modelviewer.dev/shared-assets/models/Astronaut.glb',
              alt: "3D Model",
              autoRotate: true,
              cameraControls: true,
              // Add these for older Android stability
              backgroundColor: Colors.white,
              relatedCss: "model-viewer { width: 100%; height: 100%; }",
            ),
          ),
        ],
      ),
    );
  }
}