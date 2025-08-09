import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class OcrTextProcessor {
  InputImage fromCameraImage(CameraImage image, int rotation) {
    final WriteBuffer allBytes = WriteBuffer();
    for (final Plane plane in image.planes) {
      allBytes.putUint8List(plane.bytes);
    }
    final bytes = allBytes.done().buffer.asUint8List();

    final Size imageSize = Size(image.width.toDouble(), image.height.toDouble());
    final InputImageRotation imageRotation = InputImageRotationValue.fromRawValue(rotation) ?? InputImageRotation.rotation0deg;
    final InputImageFormat inputImageFormat = InputImageFormatValue.fromRawValue(image.format.raw) ?? InputImageFormat.nv21;
    final planeData = image.planes.map(
      (Plane plane) {
        return InputImagePlaneMetadata(
          bytesPerRow: plane.bytesPerRow,
          height: plane.height,
          width: plane.width,
        );
      },
    ).toList();

    final metadata = InputImageMetadata(
      size: imageSize,
      rotation: imageRotation,
      format: inputImageFormat,
      bytesPerRow: planeData.first.bytesPerRow,
    );

    return InputImage.fromBytes(bytes: bytes, metadata: metadata);
  }

  List<double> extractNumbers(String text) {
    final regex = RegExp(r'(\d+(\.\d+)?)');
    final matches = regex.allMatches(text);
    final nums = <double>[];
    for (final m in matches) {
      final v = double.tryParse(m.group(0)!);
      if (v != null) nums.add(v);
    }
    return nums;
  }
}

class Size {
  final double width;
  final double height;
  const Size(this.width, this.height);
}

class WriteBuffer {
  final BytesBuilder _builder = BytesBuilder(copy: false);
  void putUint8List(Uint8List list) => _builder.add(list);
  ByteData done() => ByteData.view(_builder.toBytes().buffer);
}
