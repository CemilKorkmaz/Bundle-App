import 'package:flutter/material.dart';

class TemplateEntry {
  final String id, title, category, description;
  final IconData icon;
  final void Function() launch;
  const TemplateEntry({required this.id, required this.title, required this.category,
    required this.description, required this.icon, required this.launch});
}
