class FaceFrame {
  const FaceFrame({
    required this.bytes,
    this.path,
    this.width,
    this.height,
    this.rotationDegrees = 0,
  });

  final List<int> bytes;
  final String? path;
  final int? width;
  final int? height;
  final int rotationDegrees;

  bool get hasImageData => bytes.isNotEmpty;
}
