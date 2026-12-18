import 'package:flutter/material.dart';
import '../main.dart';

class StatusCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color? valueColor;

  const StatusCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: CorridaCheckApp.secondary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: valueColor ?? CorridaCheckApp.green),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          color: CorridaCheckApp.textSecondary, fontSize: 13)),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: TextStyle(
                      color: valueColor ?? CorridaCheckApp.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
