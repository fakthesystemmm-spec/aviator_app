import 'dart:async';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'ocr_text_processor.dart';
import 'prediction_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final cameras = await availableCameras();
  final back = cameras.firstWhere(
    (c) => c.lensDirection == CameraLensDirection.back,
    orElse: () => cameras.first,
  );
  runApp(AviatorApp(cameraDescription: back));
}

class AviatorApp extends StatelessWidget {
  final CameraDescription cameraDescription;
  const AviatorApp({super.key, required this.cameraDescription});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: CameraScreen(camera: cameraDescription),
    );
  }
}

class CameraScreen extends StatefulWidget {
  final CameraDescription camera;
  const CameraScreen({super.key, required this.camera});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  CameraController? _controller;
  late Future<void> _init;
  final _textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
  final _processor = OcrTextProcessor();
  final _prediction = PredictionService();
  final List<double> _values = [];
  double? _pred;
  bool _streaming = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _init = _initialize();
  }

  Future<void> _initialize() async {
    await Permission.camera.request();
    _controller = CameraController(widget.camera, ResolutionPreset.medium,
        enableAudio: false, imageFormatGroup: ImageFormatGroup.yuv420);
    await _controller!.initialize();
  }

  @override
  void dispose() {
    _controller?.dispose();
    _textRecognizer.close();
    super.dispose();
  }

  Future<void> _toggleStream() async {
    if (_controller == null) return;
    if (_streaming) {
      await _controller!.stopImageStream();
      setState(() => _streaming = false);
      return;
    }
    await _controller!.startImageStream((image) async {
      if (_busy) return;
      _busy = true;
      try {
        final inputImage = _processor.fromCameraImage(image, widget.camera.sensorOrientation);
        final res = await _textRecognizer.processImage(inputImage);
        final nums = _processor.extractNumbers(res.text);
        if (nums.isNotEmpty) {
          setState(() {
            _values.addAll(nums);
            _pred = _prediction.predict(_values);
          });
        }
      } catch (_) {}
      _busy = false;
    });
    setState(() => _streaming = true);
  }

  Future<void> _exportCsv() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/aviator_values.csv');
    final buf = StringBuffer()..writeln('index,value');
    for (int i = 0; i < _values.length; i++) {
      buf.writeln('$i,${_values[i]}');
    }
    await file.writeAsString(buf.toString());
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('CSV kaydedildi: ${file.path}'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Aviator OCR & Tahmin (Lite)')),
      body: FutureBuilder(
        future: _init,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          return Column(
            children: [
              AspectRatio(
                aspectRatio: _controller!.value.aspectRatio,
                child: CameraPreview(_controller!),
              ),
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Toplanan değer sayısı: ${_values.length}'),
                    const SizedBox(height: 8),
                    Text('Tahmin (son N ortalaması): ${_pred?.toStringAsFixed(2) ?? "-"}'),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        ElevatedButton(
                          onPressed: _toggleStream,
                          child: Text(_streaming ? 'Durdur' : 'Başlat'),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton(onPressed: _exportCsv, child: const Text('CSV Dışa Aktar')),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          onPressed: () => setState(() {
                            _values.clear();
                            _pred = null;
                          }),
                          child: const Text('Sıfırla'),
                        ),
                      ],
                    )
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
