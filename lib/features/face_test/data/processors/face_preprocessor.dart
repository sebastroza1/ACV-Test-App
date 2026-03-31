import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

class FacePreprocessor {
  const FacePreprocessor();

  img.Image? decodeImage(List<int> bytes) {
    return img.decodeImage(Uint8List.fromList(bytes));
  }

  img.Image normalizeOrientation(img.Image source) {
    return img.bakeOrientation(source);
  }

  img.Image? cropSquareWithPadding(
    img.Image source, {
    required int x,
    required int y,
    required int width,
    required int height,
    double padRatio = 0.4,
  }) {
    final double centerX = x + width / 2;
    final double centerY = y + height / 2;
    final double side = math.max(width, height) * (1 + padRatio);

    final int x1 = (centerX - side / 2).floor().clamp(0, source.width - 1);
    final int y1 = (centerY - side / 2).floor().clamp(0, source.height - 1);
    final int x2 = (centerX + side / 2).floor().clamp(1, source.width);
    final int y2 = (centerY + side / 2).floor().clamp(1, source.height);

    final int cropWidth = x2 - x1;
    final int cropHeight = y2 - y1;
    if (cropWidth <= 1 || cropHeight <= 1) {
      return null;
    }

    return img.copyCrop(source, x: x1, y: y1, width: cropWidth, height: cropHeight);
  }

  img.Image applyClaheLike(img.Image source, {double clipLimit = 2.0, int gridSize = 8}) {
    final img.Image gray = img.grayscale(source);
    final int tileWidth = (gray.width / gridSize).ceil();
    final int tileHeight = (gray.height / gridSize).ceil();
    final img.Image result = gray.clone();

    for (int gy = 0; gy < gridSize; gy++) {
      for (int gx = 0; gx < gridSize; gx++) {
        final int startX = gx * tileWidth;
        final int startY = gy * tileHeight;
        final int endX = math.min(startX + tileWidth, gray.width);
        final int endY = math.min(startY + tileHeight, gray.height);
        if (startX >= endX || startY >= endY) {
          continue;
        }

        final List<int> histogram = List<int>.filled(256, 0);
        for (int y = startY; y < endY; y++) {
          for (int x = startX; x < endX; x++) {
            final int luma = gray.getPixel(x, y).r.toInt();
            histogram[luma]++;
          }
        }

        final int area = (endX - startX) * (endY - startY);
        final int clipThreshold = math.max(1, (clipLimit * area / 256).round());
        int clipped = 0;
        for (int i = 0; i < 256; i++) {
          if (histogram[i] > clipThreshold) {
            clipped += histogram[i] - clipThreshold;
            histogram[i] = clipThreshold;
          }
        }
        final int redistribute = clipped ~/ 256;
        if (redistribute > 0) {
          for (int i = 0; i < 256; i++) {
            histogram[i] += redistribute;
          }
        }

        final List<int> cdf = List<int>.filled(256, 0);
        int cumulative = 0;
        for (int i = 0; i < 256; i++) {
          cumulative += histogram[i];
          cdf[i] = cumulative;
        }
        final int cdfMin = cdf.firstWhere((int value) => value > 0, orElse: () => 0);
        final int denominator = math.max(1, area - cdfMin);

        for (int y = startY; y < endY; y++) {
          for (int x = startX; x < endX; x++) {
            final int luma = gray.getPixel(x, y).r.toInt();
            final int mapped = (((cdf[luma] - cdfMin) / denominator) * 255).round().clamp(0, 255);
            result.setPixelRgb(x, y, mapped, mapped, mapped);
          }
        }
      }
    }

    return img.copyResize(result, width: source.width, height: source.height, interpolation: img.Interpolation.linear);
  }

  img.Image resize(img.Image source, int size) {
    return img.copyResize(source, width: size, height: size, interpolation: img.Interpolation.average);
  }

  double focusScore(img.Image source) {
    final img.Image gray = img.grayscale(source);
    double sum = 0;
    int count = 0;
    for (int y = 1; y < gray.height - 1; y++) {
      for (int x = 1; x < gray.width - 1; x++) {
        final int c = gray.getPixel(x, y).r.toInt();
        final int l = gray.getPixel(x - 1, y).r.toInt();
        final int r = gray.getPixel(x + 1, y).r.toInt();
        final int u = gray.getPixel(x, y - 1).r.toInt();
        final int d = gray.getPixel(x, y + 1).r.toInt();
        final double lap = (l + r + u + d - (4 * c)).abs().toDouble();
        sum += lap;
        count++;
      }
    }
    return count == 0 ? 0 : sum / count;
  }

  List<int> encodeJpg(img.Image source) => img.encodeJpg(source, quality: 95);
}
