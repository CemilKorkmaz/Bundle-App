import 'dart:async';
import 'package:flutter/widgets.dart';

/// A real template mounts its original root widget through this shared boundary.
/// The host rejects delayed callbacks from a template that has already closed.
void Function(String id, Widget widget, int? generation)? onTemplateMounted;
void Function()? onReturnToGallery;

Future<void> returnToGallery({bool? animated}) async {
  onReturnToGallery?.call();
}

/// Some originals call dart:io exit(0), even as an expression typed Never.
/// Preserve that control flow without terminating the entire gallery process.
class TemplateExit implements Exception {
  const TemplateExit();
}
Never exitTemplate() {
  onReturnToGallery?.call();
  throw const TemplateExit();
}
void mountTemplate(String id, Widget widget) {
  onTemplateMounted?.call(id, widget, Zone.current['bundleGalleryGeneration'] as int?);
}
