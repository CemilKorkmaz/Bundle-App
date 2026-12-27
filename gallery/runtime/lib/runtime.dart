import 'package:flutter/widgets.dart';

/// A real template mounts its original root widget through this shared boundary.
/// The host rejects delayed callbacks from a template that has already closed.
void Function(String id, Widget widget)? onTemplateMounted;
void mountTemplate(String id, Widget widget) {
  onTemplateMounted?.call(id, widget);
}
